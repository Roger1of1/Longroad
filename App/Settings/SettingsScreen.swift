import AppCore
import AppPresentation
import Ingestion
import SwiftUI

/// 设置根（阶段 6 第 3.4 节；从场景左上进入，`NavigationStack` 分页）：购买、连接（夜间数据、跨源提示、WHOOP ▸、Apple 健康）、
/// 档案 ▸、画面与专注、通知、数据 ▸、关于。节的集合与顺序不看权益（`SettingsSection.sections(for:)`；裁定 R-P6-9：锁定时整个设置照常可用）。
///
/// 阶段 6 Task 6 重建根与连接、档案两块；画面与专注、通知、关于由 Task 7 重建，数据由 Task 8 重建——在那之前这里照旧挂着旧节
///（`SceneFocusSection`、`NotificationSection`、`DataSection`、`DataRightsSection`），能编能用。
///
/// 无参：从环境取组合根（弹出它的场景屏继承 `AppRootView` 的注入）；子页的模型由这里构造、子页用 `@State(initialValue:)` 持有。
/// DEBUG 的 `-DVScreen hardwareChanges` 等直达子页（`SettingsRoute.initialPath`）。
struct SettingsScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var path = SettingsRoute.initialPath(for: DebugLaunchScreen.current)
    @State private var crossSource: CrossSourceRHRStatus?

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
            // Task 7 重建（`SceneFocusSection` 重建、个人实验开关、节奏表经模型）。
            SceneFocusSection(environment: environment)
        case .notifications:
            // Task 7 重建（`NotificationSettingsSection`：负荷提醒、Alert Layers (Advanced)）。
            NotificationSection(environment: environment)
        case .data:
            Section {
                NavigationLink(value: SettingsRoute.data) {
                    Label("settings.data.title", systemImage: "externaldrive")
                }
                .accessibilityIdentifier(AccessibilityID.Settings.dataPage)
            }
        case .about:
            about
        }
    }

    /// 连接：夜间数据（R-P6-35）、跨源不一致提示（只在 `isInconsistent` 时，R-P6-14）、WHOOP ▸。Apple 健康是紧跟的一节。
    private var connections: some View {
        Section {
            NightSourceRow(model: NightSourceChoiceModel(whoop: environment, settings: environment))
            if CrossSourceNotice.shows(crossSource) {
                CrossSourceNoticeRow { path.append(.methods) }
            }
            NavigationLink(value: SettingsRoute.whoop) {
                LabeledContent("settings.whoop.title") {
                    Text(WhoopSettingsPage.statusKey(environment.whoopState))
                }
            }
            .accessibilityIdentifier(AccessibilityID.Settings.whoopPage)
        } header: {
            Text("settings.connections.header")
        } footer: {
            Text("settings.nightData.footer")
        }
    }

    /// 关于：方法与免责 ▸（Task 7 加语言、隐私政策、版本号，换成 `AboutSection`）；DEBUG 构建多一个调试页。
    private var about: some View {
        Section {
            NavigationLink(value: SettingsRoute.methods) {
                Text("settings.about.methods")
            }
            .accessibilityIdentifier(AccessibilityID.Settings.methodsLink)
            #if DEBUG
            NavigationLink(value: SettingsRoute.debug) {
                Text(verbatim: "Debug (Development Builds)")
            }
            #endif
        } header: {
            Text("settings.about.header")
        }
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
        case .data:
            // Task 8 换成 `DataPage`（导出、导入、journal、诊断、删除全部）。
            Form {
                DataSection(environment: environment)
                DataRightsSection(environment: environment)
            }
            .navigationTitle("settings.data.title")
            .navigationBarTitleDisplayMode(.inline)
        case .methods:
            MethodsScreen()
        #if DEBUG
        case .debug:
            DebugScreen(environment: environment)
        #endif
        }
    }
}
