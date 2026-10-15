import AppCore
import AppPresentation
import SwiftUI

/// 设置的 Apple Health 页（阶段 6 第 3.4 节；规格 10.6「设置页」、4.4 WHOOP 步数写入提示；样稿 Connections 里带箭头的那一行，页本身没画，
/// 按本系统）：读什么、在这台 iPhone 上算、请求状态与「Allow access」（`HealthAccessPanel`，与引导的健康一步同一个组件）；
/// 「Check access in Health ›」钢笔链接（`settings.healthSection`）；检测到 WHOOP 往健康写步数时一条页边注；页尾说明健康 app 不告诉 app
/// 读权限被关——所以给去健康 app 检查的入口，而不是一个假的「已授权」。
struct AppleHealthPage: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.openURL) private var openURL
    @State private var access: HealthAccessModel

    init(access: HealthAccessModel) {
        _access = State(initialValue: access)
    }

    var body: some View {
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.health.header"),
            lead: Text("onboarding.health.lead"),
            identifier: AccessibilityID.Settings.healthScreen
        ) {
            HealthAccessPanel(model: access, includesAppleWatchNights: environment.nightSource == .appleWatch)
                .padding(.top, 22)
            if let health = URL(string: AppCoreConstants.Links.health) {
                Button {
                    openURL(health)
                } label: {
                    Text("settings.health.checkInHealth")
                }
                .buttonStyle(.notebookLink(.regular, showsChevron: true))
                .padding(.leading, NotebookMetrics.textLeading - 6)
                .padding(.top, 8)
                .accessibilityIdentifier(AccessibilityID.Settings.healthSection)
            }
            if environment.hasWhoopStepWrites {
                MarginNote(mark: .band, text: Text("settings.health.whoopStepWrites"))
            }
            MarginNote(mark: .info, text: Text("settings.health.footer"))
        }
    }
}
