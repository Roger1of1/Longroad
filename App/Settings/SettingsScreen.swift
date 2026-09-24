import SwiftUI

/// 设置页（规格 10.6「设置页」，静态）：WHOOP 凭据与连接、Apple 健康、档案、画面与专注、通知、数据、方法与免责；DEBUG 构建多一个调试页。
struct SettingsScreen: View {
    let environment: AppEnvironment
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
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .task {
                await environment.refreshWhoopState()
            }
        }
    }
}
