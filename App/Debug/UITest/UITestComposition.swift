#if DEBUG
import AppCore
import Foundation
import HealthKitSource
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

    static func uiTest(_ scenario: UITestScenario, now: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current)
        throws -> AppEnvironment {
        let run = UUID().uuidString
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
        if scenario.onboardingCompleted {
            AppPreferences(onboardingCompleted: true, notificationChoice: .requested).save(to: defaults)
        }
        let credentials = scenario.whoopConnected
            ? InMemoryCredentialStore(clientID: "uitest-client", tokens: StubWhoopAuthorizer.tokens(at: at))
            : InMemoryCredentialStore()
        Logger(subsystem: "com.longroad.app", category: "app-environment")
            .notice("UI 测试组合：\(scenario.rawValue, privacy: .public)")
        return AppEnvironment(
            store: VitalsStore(modelContainer: modelContainer),
            health: HealthKitSource(querying: StubHealthQuerying(), calendar: calendar),
            healthStore: nil,
            whoop: StubWhoopReader(),
            whoopSession: WhoopSession(credentials: credentials, now: now),
            credentials: credentials,
            profileReader: StubHealthProfileReader(),
            defaults: defaults,
            reloader: NoopWidgetReloader(),
            activityPresenter: NoopLiveActivityPresenter(),
            notifications: RecordingNotificationScheduler(permission: scenario.onboardingCompleted ? .allowed : .notDetermined),
            backgroundScheduler: NoopBackgroundScheduler(),
            purchases: ScriptedPurchaseStore(
                transactions: UITestFixtures.transactions(for: scenario, at: at), restoreUnlocks: scenario == .lockedExpired, now: now
            ),
            systemCleaner: NoopSystemCleaner(),
            privateDefaults: privateDefaults,
            whoopAuthorizer: StubWhoopAuthorizer(now: now),
            healthAuthorizer: StubHealthAuthorizer(requested: scenario.onboardingCompleted),
            revokeTransport: StubRevokeTransport(),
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
