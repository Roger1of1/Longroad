import AppPresentation
import SwiftUI
import VitalsCore

/// Apple 健康授权视图（阶段 6 第 3.2 节第三步、Task 5）：读取理由（平常话，`HealthRationaleList`）+ 「数据只在这台 iPhone 上计算」+
/// 请求状态与「Allow Access」。引导的健康一步与设置的 Apple 健康一节嵌同一个。
///
/// HealthKit 不告诉 app 读权限被准还是被拒，只能知道「请求过没有」：请求过之后只显示「已请求」，不显示一个假的「已授权」（设置一节另有去
/// 健康 app 检查的入口）。设备不支持健康数据时如实说。读取理由跟着组合根生效的夜间来源：Apple Watch 时多一行夜间读项（组合根按生效
/// 来源申请，R-P6-34）。出现时读一次请求状态；读到之前不画按钮。
///
/// 一个竖排的块：放进引导是一块，放进设置的 `Form` 是一行（按钮给了显式样式，不会被整行点按触发）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 5 只改 body 与私有成员。
struct HealthAccessView: View {
    let model: HealthAccessModel
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            HealthRationaleList(includesAppleWatchNights: environment.nightSource == .appleWatch)
            FootnoteText("onboarding.health.onDevice")
            status
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.healthAccess)
        .task {
            await model.load()
        }
    }

    @ViewBuilder
    private var status: some View {
        if !model.hasLoaded {
            ProgressView()
        } else if !model.isSupported {
            Label("onboarding.health.unsupported", systemImage: "exclamationmark.triangle")
        } else if model.offersRequest {
            Button {
                Task { await model.request() }
            } label: {
                HStack(spacing: ChromeMetrics.itemSpacing / 2) {
                    if model.isRequesting {
                        ProgressView()
                    }
                    Text("onboarding.health.allow")
                }
                .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            }
            .buttonStyle(.glassProminent)
            .disabled(model.isRequesting)
            .accessibilityIdentifier(AccessibilityID.Onboarding.healthAllowButton)
        } else {
            Label("onboarding.health.requested", systemImage: "checkmark.circle")
        }
    }
}
