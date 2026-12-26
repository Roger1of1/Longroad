import AppCore
import AppPresentation
import Ingestion
import SceneEngine
import SwiftUI
import VitalsCore

/// 设置（阶段 6 第 3.4 节；Field Notebook 样稿 `p-set`：设置是笔记本的索引，D-UI-9）：仍是从首页弹出的弹层（D-UI-10 第 13 条；from the
/// scene Home over its Details, D-UI-30），里面是一个导航栈；首页是一张索引页——页眉「Home」（收起弹层）、大标题「Settings」，然后按 `SettingsSection` 的顺序七节：
/// Longroad Unlock、Connections、You、Scene & focus、Notifications、Data、About。每一节一个页边记号、横线行、点线引导到值、开关是印出来的
/// 小方框；节的集合与顺序不看权益（`SettingsSection.sections(for:purchasesAvailable:)`；裁定 R-P6-9：锁定时整个设置照常可用）。
///
/// 子页（`SettingsRoute`）也都是索引页：WHOOP、Apple Health、You（含 VO2 max 校准、睡眠 RHR 参照点、WHOOP 换设备日期）、走动节奏表、
/// 提醒分层、数据（导出、导入、journal、运行报告、删除全部数据）、方法与免责、隐私政策。断开并删除 WHOOP 数据只在 WHOOP 页。
///
/// 无参：从环境取组合根（弹出它的首页继承 `AppRootView` 的注入）；子页的模型由这里构造、子页用 `@State(initialValue:)` 持有。
/// DEBUG 的 `-DVScreen hardwareChanges` / `alertLayers` / `diagnostics` / `walkRhythm` / `dataPage` 等直达子页（`SettingsRoute.initialPath`）。
///
/// Public build (`environment.whoopAvailable == false`; docs/plans/2026-10-22-public-release-apple-watch-only.md): no WHOOP page, no
/// night-source switch, no cross-source row, no WHOOP device changes (the rows are not drawn, see `ConnectionsSection` and
/// `ProfileSettingsPage`). The two WHOOP routes cannot be reached there; if one is pushed anyway (a DEBUG `-DVScreen` combination),
/// it lands on the page that holds the public counterpart (Apple Health, You) instead of a WHOOP page.
///
/// Purchase-free build (`environment.purchasesAvailable == false`: Beta and Internal, decision of 27 October 2026): no "Longroad
/// Unlock" section, so no purchase status, paywall link or Restore purchases; the other six sections as usual.
struct SettingsScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var path: [SettingsRoute]
    @State private var crossSource: CrossSourceRHRStatus?
    /// 今天画面的坡对应的档（走动节奏表的「Today」，`WalkRhythmToday`）；没有就不标。
    @State private var todayTier: StatusTier?
    /// What the index page closes to, as its head says it: Home, or Details, over which the scene Home's Settings stand (D-UI-30).
    private let closesTo: Text

    /// `route`：打开就推到这一页（首页「需要本人处理」的提示：连接 / 重连 WHOOP → WHOOP 页，档案 → 「You」页）；nil = 设置首页
    ///（DEBUG 的 `-DVScreen` 直达照旧）。缺省 nil。
    init(route: SettingsRoute? = nil, closesTo: Text = Text("settings.home")) {
        self.closesTo = closesTo
        _path = State(initialValue: route.map { [$0] } ?? SettingsRoute.initialPath(for: DebugLaunchScreen.current))
    }

    var body: some View {
        NavigationStack(path: $path) {
            SettingsRootPage(closesTo: closesTo, crossSource: crossSource, todayTier: todayTier) { route in
                path.append(route)
            }
            .navigationDestination(for: SettingsRoute.self) { route in
                destination(for: route)
            }
        }
        .task {
            await environment.refreshWhoopState()
            // The cross-source row compares Apple Watch with WHOOP: nothing to read in the public build.
            crossSource = environment.whoopAvailable ? await environment.crossSourceStatus() : nil
            todayTier = await loadTodayTier()
        }
    }

    /// 走动节奏表的「Today」：库里最新的画是今天的、坡面不是虚线、没锁定时，它的坡对应的档。
    private func loadTodayTier() async -> StatusTier? {
        let snapshot: SceneSnapshot? = try? await environment.latestSceneSnapshot()
        return WalkRhythmToday.tier(
            slope: snapshot?.base.slopeTier,
            isDashed: snapshot?.base.sketch.contains(.dashedGround) ?? false,
            generatedAt: snapshot?.generatedAt,
            isLocked: environment.entitlement?.isLocked ?? true,
            now: AppClock.now(),
            calendar: .autoupdatingCurrent
        )
    }

    // MARK: - 子页

    private func push(_ route: SettingsRoute) {
        path.append(route)
    }

    @ViewBuilder
    private func destination(for route: SettingsRoute) -> some View {
        switch route {
        case .whoop where !environment.whoopAvailable:
            AppleHealthPage(access: HealthAccessModel(port: environment))
        case .hardwareChanges where !environment.whoopAvailable:
            ProfileSettingsPage(model: ProfileSettingsModel(settings: environment, health: environment)) { route in
                push(route)
            }
        case .whoop:
            WhoopSettingsPage(connection: WhoopConnectionModel(port: environment), disconnect: WhoopDisconnectModel(port: environment))
        case .appleHealth:
            AppleHealthPage(access: HealthAccessModel(port: environment))
        case .profile:
            ProfileSettingsPage(model: ProfileSettingsModel(settings: environment, health: environment)) { route in
                push(route)
            }
        case .vo2Calibration:
            VO2CalibrationPage(model: ProfileSettingsModel(settings: environment, health: environment))
        case .sleepRHRReference:
            SleepRHRReferencePage(model: ProfileSettingsModel(settings: environment, health: environment))
        case .hardwareChanges:
            HardwareChangesPage(model: ProfileSettingsModel(settings: environment, health: environment))
        case .rhythm:
            RhythmSettingsScreen(model: environment.rhythmTable, todayTier: todayTier)
        case .alertLayers:
            AlertLayersPage(model: NotificationSettingsModel(settings: environment, permission: environment, whoop: environment))
        case .data:
            DataPage(
                backup: BackupModel(port: environment),
                journal: JournalImportModel(port: environment),
                diagnostics: DiagnosticsModel(port: environment),
                deleteAll: DeleteAllModel(port: environment)
            )
        case .methods:
            MethodsScreen()
        case .methodsTopic(let topic):
            MethodsScreen(jumpTo: topic.rawValue)
        case .privacyPolicy:
            PrivacyPolicyPage()
        #if DEBUG
        case .debug:
            DebugScreen(environment: environment)
        #endif
        }
    }
}

/// 设置的首页（索引）：七节（the purchase-free build six），顺序与集合不看权益。`open` 把一个子页推进导航栈。
/// Each section is one card on the pad (D-UI-15 carried to settings, 28 October 2026; `IndexSection` `.card`, seeds in
/// `SettingsCardSeed`), 12 pt apart, under the page's title.
private struct SettingsRootPage: View {
    let closesTo: Text
    let crossSource: CrossSourceRHRStatus?
    let todayTier: StatusTier?
    let open: (SettingsRoute) -> Void

    @State private var showsHowItWorks = false
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        IndexPage(
            backLabel: closesTo,
            backIdentifier: AccessibilityID.Settings.doneButton,
            title: Text("common.settings"),
            identifier: AccessibilityID.Settings.screen
        ) {
            if SceneHome.isChosen {
                howItWorks
            }
            ForEach(
                SettingsSection.sections(for: environment.entitlement, purchasesAvailable: environment.purchasesAvailable), id: \.self
            ) { section in
                content(for: section)
            }
        }
        .fullScreenCover(isPresented: $showsHowItWorks) {
            HowItWorksScreen { showsHowItWorks = false }
        }
        #if DEBUG
        .onAppear {
            if DebugLaunchScreen.current == .howItWorks { showsHowItWorks = true }
        }
        #endif
    }

    /// "How it works" (D-UI-25, the plan's 3.9), before everything else: the sample day with its three choices, full screen. On a card of
    /// its own, without a head: it is one row. The public build draws the classic Home, which the page does not explain.
    private var howItWorks: some View {
        NotebookCard(seed: SettingsCardSeed.howItWorks, top: 4, bottom: 4, endsWithRuledRow: true) {
            RuledRow(mark: .slope, title: Text("settings.howItWorks"), showsChevron: true) {
                showsHowItWorks = true
            }
            .accessibilityIdentifier(AccessibilityID.Settings.howItWorks)
        }
        .padding(.top, NotebookMetrics.pieceSpacing)
    }

    @ViewBuilder
    private func content(for section: SettingsSection) -> some View {
        switch section {
        case .purchase:
            UnlockSection(port: environment)
        case .connections:
            ConnectionsSection(crossSource: crossSource, open: open)
        case .you:
            YouSection(open: open)
        case .sceneFocus:
            SceneFocusSection(
                model: SceneFocusSettingsModel(settings: environment), rhythm: environment.rhythmTable, todayTier: todayTier,
                open: open
            )
        case .notifications:
            NotificationSettingsSection(
                model: NotificationSettingsModel(settings: environment, permission: environment, whoop: environment), open: open
            )
        case .data:
            DataSection(open: open)
        case .about:
            AboutSection(open: open)
        }
    }
}

/// You（样稿把档案铺在首页上；D-UI-10 第 13 条「You」仍是一页——巡览与测试的锚点 `settings.profilePage` → `settings.profileScreen`）：
/// 一行「Your details」+ 说明那一页里有什么，点进「You」页。
private struct YouSection: View {
    let open: (SettingsRoute) -> Void

    var body: some View {
        IndexSection(mark: .person, title: Text("settings.you.title"), style: .card(seed: SettingsCardSeed.you)) {
            RuledRow(
                title: Text("settings.you.row"),
                subtitle: Text("settings.you.row.detail"),
                showsChevron: true,
                action: { open(.profile) }
            )
            .accessibilityIdentifier(AccessibilityID.Settings.profilePage)
        }
    }
}

/// Data（样稿 `.ix` archive）：一行「Your data · on this iPhone」+ 说明，点进数据页。The public build's subtitle has no WHOOP Journal.
private struct DataSection: View {
    let open: (SettingsRoute) -> Void

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        IndexSection(mark: .archive, title: Text("settings.data.title"), style: .card(seed: SettingsCardSeed.data)) {
            RuledRow(
                title: Text("settings.data.row"),
                subtitle: environment.whoopAvailable ? Text("settings.data.row.detail") : Text("settings.data.row.detail.public"),
                showsChevron: true,
                action: { open(.data) }
            ) {
                Text("settings.data.row.value")
                    .notebookText(.secondary)
            }
            .accessibilityIdentifier(AccessibilityID.Settings.dataPage)
        }
    }
}
