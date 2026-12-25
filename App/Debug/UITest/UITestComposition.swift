#if DEBUG
import AppCore
import AppPresentation
import Foundation
import HealthKitSource
import Ingestion
import os
import Storage
import WhoopClient

/// DEBUG 专用组合（阶段 6 Task 3，裁定 R-P6-17）：XCUITest 在没有 WHOOP、HealthKit 授权页、App Store 确认页、真钥匙串的前提下确定地
/// 跑关键流程。隔离：库在 `temporaryDirectory/uitest-<UUID>/`；App Group 那一份 defaults 与私有 defaults（墓碑）都是这次运行独有的
/// `com.longroad.app.uitest.<UUID>` 域（删除全部数据清的也是它）；凭据在内存；不打开 App Group 容器、不碰 `KeychainCredentialStore`、不订阅 MetricKit。
/// Release 编译不进（整个文件在 `#if DEBUG` 里；`tools/check-release-harness.sh` 核对）。
extension AppEnvironment {

    /// 这次运行已经写过夹具（同一进程只写一次）。
    private static var uiTestFixturesSeeded = false

    /// Removes the stores earlier launches left in `temporaryDirectory/uitest-*`. Every launch composes a store of its own and
    /// none reads another's, but nothing removed them: a full UI round left about 2.6 GB of them in the simulator's container
    /// and filled the Mac's disk (Mac round on 63921028, 24 November 2026). The UI tests launch one app at a time, so only
    /// finished runs' stores are removed.
    private static func removeEarlierUITestStores() {
        let files = FileManager.default
        let temporary: URL = files.temporaryDirectory
        let names: [String] = (try? files.contentsOfDirectory(atPath: temporary.path)) ?? []
        for name in names where name.hasPrefix("uitest-") {
            try? files.removeItem(at: temporary.appendingPathComponent(name, isDirectory: true))
        }
    }

    /// 首页场景的样例来源（D-UI-10 第 22 条，`UITestReadouts` 按场景挑的 `ExampleDay`）：`uiTest(_:)` 装上，Insights / Scene / Experiment
    /// 三个端口适配器在 DEBUG 里先问它；其余场景与生产为 nil（适配器照常转给服务）。
    static var uiTestReadouts: ExampleDay?

    /// `calendar`：设备日历；同 `production`，组合用它的公历版本（`CivilCalendar`）。
    /// `whoopAvailable`: as in `production`. False (the Debug launch argument `-DVPublicBuild`, `BuildVariant`) composes the public
    /// build: the same `WhoopUnavailable` placeholders as `production(whoopAvailable: false)`, so no scenario is WHOOP-connected.
    /// `purchasesAvailable`: as in `production`. False (the Debug launch argument `-DVFreeBuild`) composes the purchase-free build: no
    /// scripted App Store, so every scenario is unlocked, `lockedExpired` and `fresh` included.
    static func uiTest(
        _ scenario: UITestScenario, whoopAvailable: Bool, purchasesAvailable: Bool, now: @escaping @Sendable () -> Date = { Date() },
        calendar device: Calendar = .current
    ) async throws -> AppEnvironment {
        let calendar = CivilCalendar.gregorian(from: device)
        let run = UUID().uuidString
        removeEarlierUITestStores()
        let container = FileManager.default.temporaryDirectory.appendingPathComponent("uitest-" + run, isDirectory: true)
        let storeURL = try VitalsStoreLocation.prepareStoreDirectory(inContainer: container)
        let modelContainer = try VitalsSchema.container(at: storeURL)
        let suiteName = "com.longroad.app.uitest." + run
        guard let groupDefaults = UserDefaults(suiteName: suiteName),
              let privateDefaults = UserDefaults(suiteName: suiteName + ".private") else {
            throw AppEnvironmentError.appGroupDefaultsUnavailable(identifier: suiteName)
        }
        let defaults = SharedDefaults(groupDefaults)
        let at = now()
        if scenario.looksAround {
            AppPreferences(onboardingCompleted: true, notificationChoice: .deferred, healthChoice: .deferred).save(to: defaults)
        } else if scenario.onboardingCompleted {
            AppPreferences(onboardingCompleted: true, notificationChoice: .requested).save(to: defaults)
        }
        // What the system was asked for before this launch.
        let hasAsked: Bool = scenario.onboardingCompleted && !scenario.looksAround
        // 只戴 Apple Watch 的首页场景（D-UI-10 第 22 条）：档案设置里选好夜间来源，组合根一建好就是 Apple Watch（不靠推断）。
        // 其余场景不写，与改前一样（按 WHOOP 连没连推断）。
        if let nightSource = scenario.chosenNightSource {
            ProfileSettings(nightSource: nightSource).save(to: groupDefaults)
        }
        if DebugLaunchScreen.current == .firstFocus {
            var preferences = AppPreferences.load(from: defaults)
            preferences.notificationChoice = .deferred
            preferences.save(to: defaults)
        }
        uiTestReadouts = UITestReadouts.make(scenario, at: at, calendar: calendar, language: AppLanguage.current)
        let credentials: any WhoopCredentialStore & WhoopClientCredentialWriting
        if !whoopAvailable {
            credentials = WhoopUnavailable.Credentials()
        } else if scenario.whoopConnected {
            credentials = InMemoryCredentialStore(clientID: "uitest-client", tokens: StubWhoopAuthorizer.tokens(at: at))
        } else {
            credentials = InMemoryCredentialStore()
        }
        let whoopReader: any WhoopReading & WhoopBackfillReading = whoopAvailable ? StubWhoopReader() : WhoopUnavailable.Reader()
        let whoopAuthorizer: any WhoopAuthorizing = whoopAvailable ? StubWhoopAuthorizer(now: now) : WhoopUnavailable.Authorizer()
        let revokeTransport: any APIDeleteTransport = whoopAvailable ? StubRevokeTransport() : WhoopUnavailable.RevokeTransport()
        let purchases: (any PurchaseStoreProviding)? = purchasesAvailable
            ? ScriptedPurchaseStore(
                transactions: UITestFixtures.transactions(for: scenario, at: at), restoreUnlocks: scenario == .lockedExpired, now: now
            )
            : nil
        Logger(subsystem: "com.longroad.app", category: "app-environment").notice(
            "UI 测试组合：\(scenario.rawValue, privacy: .public), WHOOP \(whoopAvailable, privacy: .public), purchases \(purchasesAvailable, privacy: .public)"
        )
        // D4: off the main actor, as in `production`.
        let store = await VitalsStore.makeOffMainActor(modelContainer: modelContainer)
        reportStoreThread(store)
        return AppEnvironment(
            whoopAvailable: whoopAvailable,
            store: store,
            health: HealthKitSource(querying: StubHealthQuerying(), calendar: calendar),
            healthStore: nil,
            whoop: whoopReader,
            whoopSession: WhoopSession(credentials: credentials, now: now),
            credentials: credentials,
            profileReader: StubHealthProfileReader(),
            defaults: defaults,
            reloader: NoopWidgetReloader(),
            activityPresenter: NoopLiveActivityPresenter(),
            notifications: RecordingNotificationScheduler(permission: hasAsked ? .allowed : .notDetermined),
            backgroundScheduler: NoopBackgroundScheduler(),
            dataJobBackground: NoopDataJobBackground(),
            // D9's assertions: none in UI tests (as the data jobs' background time).
            pipelineAssertions: nil,
            purchases: purchases,
            systemCleaner: NoopSystemCleaner(),
            privateDefaults: privateDefaults,
            whoopAuthorizer: whoopAuthorizer,
            healthAuthorizer: StubHealthAuthorizer(requested: hasAsked, dismissesFirstSheet: DebugLaunchScreen.dismissesHealthSheet),
            revokeTransport: revokeTransport,
            entitlementOverride: nil,
            appGroupSuiteName: suiteName,
            exportDirectory: container,
            diagnosticsDirectory: container.appendingPathComponent(AppCoreConstants.Diagnostics.directoryName, isDirectory: true),
            metricKitArchive: nil,
            now: now,
            calendar: calendar
        )
    }

    /// 按 `-DVUITest` 的场景往临时库里写夹具（根视图在第一次画场景之前调；不是 UI 测试或已经写过就什么也不做）。
    func seedUITestFixturesIfNeeded() async {
        guard let scenario = UITestScenario.current, !Self.uiTestFixturesSeeded else { return }
        Self.uiTestFixturesSeeded = true
        do {
            try await UITestFixtures.seed(scenario, store: store, at: now())
        } catch {
            logger.error("UI 测试夹具写入失败：\(String(describing: error), privacy: .public)")
        }
    }
}
#endif
