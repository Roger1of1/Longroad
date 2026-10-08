import AppCore
import AppPresentation
import SwiftUI

/// 设置 Connections 里的 Apple 健康一节（阶段 6 第 3.4 节；规格 10.6「设置页」、4.4 WHOOP 步数写入提示）：请求状态与申请
///（嵌引导同一个 `HealthAccessView`）、去健康 app 检查、检测到 WHOOP 往健康写步数时的提示。
///
/// HealthKit 不告诉 app 读权限被准还是被拒（隐私设计），只能知道「请求过没有」；被拒的类型读出来就是空的。所以这里给去健康 app
/// 检查的入口，而不是一个假的「已授权」。
struct HealthSettingsSection: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var access: HealthAccessModel

    init(access: HealthAccessModel) {
        _access = State(initialValue: access)
    }

    var body: some View {
        Section {
            HealthAccessView(model: access)
            if let health = URL(string: AppCoreConstants.Links.health) {
                Link("settings.health.checkInHealth", destination: health)
                    .accessibilityIdentifier(AccessibilityID.Settings.healthSection)
            }
            if environment.hasWhoopStepWrites {
                Label {
                    Text("settings.health.whoopStepWrites")
                        .font(.footnote)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
        } header: {
            Text("settings.health.header").sectionCaption()
        } footer: {
            Text("settings.health.footer").sectionCaption()
        }
    }
}
