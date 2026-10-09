import AppCore
import AppPresentation
import Ingestion
import SwiftUI

/// 设置根（阶段 6 第 3.4 节；从场景左上进入，`NavigationStack` 分页）：购买、连接（夜间数据、跨源提示、WHOOP ▸、Apple 健康）、
/// 档案 ▸、画面与专注、通知、数据 ▸、关于。节的集合与顺序不看权益（`SettingsSection.sections(for:)`；裁定 R-P6-9：锁定时整个设置照常可用）。
///
/// 阶段 6 Task 6 重建根与连接、档案两块；Task 7 重建画面与专注（`SceneFocusSection`、节奏表 ▸）、通知（`NotificationSettingsSection`、
/// Alert Layers ▸）、关于（`AboutSection`：方法 ▸、语言、隐私政策 ▸、版本）；Task 8 重建数据页（`DataPage`：加密导出与导入、
/// WHOOP journal、运行报告先预览后分享、删除全部数据）。断开并删除 WHOOP 数据只在 WHOOP 页（`WhoopDisconnectDialog`），数据页不重复。
///
/// 无参：从环境取组合根（弹出它的场景屏继承 `AppRootView` 的注入）；子页的模型由这里构造、子页用 `@State(initialValue:)` 持有。
/// DEBUG 的 `-DVScreen hardwareChanges` / `alertLayers` / `diagnostics` 等直达子页（`SettingsRoute.initialPath`）。
struct SettingsScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var path: [SettingsRoute]
    @State private var crossSource: CrossSourceRHRStatus?

    /// `route`：打开就推到这一页（场景屏「需要本人处理」的胶囊：连接 / 重连 WHOOP → WHOOP 页，档案 → 档案页）；nil = 设置首页
    ///（DEBUG 的 `-DVScreen` 直达照旧）。缺省 nil，无参的 `SettingsScreen()` 不变。
    init(route: SettingsRoute? = nil) {
        _path = State(initialValue: route.map { [$0] } ?? SettingsRoute.initialPath(for: DebugLaunchScreen.current))
    }

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                ForEach(SettingsSection.sections(for: environment.entitlement), id: \.self) { section in
                    content(for: section)
                }
            }
            .accessibilityIdentifier(AccessibilityID.Settings.screen)
            .navigationTitle("common.settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                        .accessibilityIdentifier(AccessibilityID.Settings.doneButton)
                }
            }
            .navigationDestination(for: SettingsRoute.self) { route in
                destination(for: route)
            }
            .task {
                await environment.refreshWhoopState()
                crossSource = await environment.crossSourceStatus()
            }
        }
    }

    // MARK: - 节

    @ViewBuilder
    private func content(for section: SettingsSection) -> some View {
        switch section {
        case .purchase:
            PurchaseSection()
        case .connections:
            connections
            HealthSettingsSection(access: HealthAccessModel(port: environment))
        case .you:
            Section {
                NavigationLink(value: SettingsRoute.profile) {
                    Label("settings.you.title", systemImage: "person.crop.circle")
                }
                .accessibilityIdentifier(AccessibilityID.Settings.profilePage)
            }
        case .sceneFocus:
            SceneFocusSection(model: SceneFocusSettingsModel(settings: environment)) { path.append(.methodsTopic(.experimentPower)) }
        case .notifications:
            NotificationSettingsSection(model: notificationModel)
        case .data:
            Section {
                NavigationLink(value: SettingsRoute.data) {
                    Label("settings.data.title", systemImage: "externaldrive")
                }
                .accessibilityIdentifier(AccessibilityID.Settings.dataPage)
            }
        case .about:
            AboutSection()
        }
    }

    /// 连接：夜间数据（R-P6-35）、跨源不一致提示（只在 `isInconsistent` 时，R-P6-14）、WHOOP ▸。Apple 健康是紧跟的一节。
    private var connections: some View {
        Section {
            NightSourceRow(model: NightSourceChoiceModel(whoop: environment, settings: environment))
            if CrossSourceNotice.shows(crossSource) {
                CrossSourceNoticeRow { path.append(.methodsTopic(.dataSources)) }
            }
            NavigationLink(value: SettingsRoute.whoop) {
                LabeledContent("settings.whoop.title") {
                    Text(WhoopSettingsPage.statusKey(environment.whoopState))
                }
            }
            .accessibilityIdentifier(AccessibilityID.Settings.whoopPage)
        } header: {
            Text("settings.connections.header").sectionCaption()
        } footer: {
            Text("settings.nightData.footer").sectionCaption()
        }
    }

    /// 通知一节与 Alert Layers 页的模型（两处各构造一个：权限与 readiness 都在构造或进页时从端口读）。
    private var notificationModel: NotificationSettingsModel {
        NotificationSettingsModel(settings: environment, permission: environment, whoop: environment)
    }

    // MARK: - 子页

    @ViewBuilder
    private func destination(for route: SettingsRoute) -> some View {
        switch route {
        case .whoop:
            WhoopSettingsPage(connection: WhoopConnectionModel(port: environment), disconnect: WhoopDisconnectModel(port: environment))
        case .profile:
            ProfileSettingsPage(model: ProfileSettingsModel(settings: environment, health: environment))
        case .hardwareChanges:
            HardwareChangesPage(model: ProfileSettingsModel(settings: environment, health: environment))
        case .rhythm:
            RhythmSettingsScreen(model: RhythmTableModel(settings: environment))
        case .alertLayers:
            AlertLayersPage(model: notificationModel)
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
