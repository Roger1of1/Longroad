import SwiftUI

/// 设置页（规格 10.6「设置页」，静态）：WHOOP 凭据与连接、Apple 健康、档案、画面与专注、通知、数据、方法与免责；DEBUG 构建多一个调试页。
///
/// 阶段 6 Task 1：无参，从环境取组合根（弹出它的场景屏继承 `AppRootView` 的注入）；内部照旧把组合根传给各节。Task 6 重建。
struct SettingsScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                WhoopConnectionSection(environment: environment)
                HealthSection(environment: environment)
                ProfileSection(environment: environment)
                SceneFocusSection(environment: environment)
                NotificationSection(environment: environment)
                DataSection(environment: environment)
                DataRightsSection(environment: environment)
                Section {
                    NavigationLink("方法与免责") {
                        MethodsScreen()
                    }
                    #if DEBUG
                    NavigationLink("调试（仅开发构建）") {
                        DebugScreen(environment: environment)
                    }
                    #endif
                }
            }
            .navigationTitle("common.settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                }
            }
            .task {
                await environment.refreshWhoopState()
            }
        }
    }
}
