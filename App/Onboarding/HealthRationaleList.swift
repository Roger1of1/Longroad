import SwiftUI

/// 健康授权页之前的读取理由（阶段 6 第 3.2 节第三步）：用平常话列出读什么，不列 HealthKit 类型名。与授权页申请的集合
///（`HealthReadItem`）一一对得上：心率类（含血压读数与 Apple Watch 的血压提示，2026-10-08，只进身体年龄）、活动类、锻炼与心肺适能、睡眠、
/// 档案（含轮椅与经期）；夜间来源是 Apple Watch 时另读夜间的心率变异性、
/// 呼吸、血氧、腕温与活动能量（`includesAppleWatchNights`）。授权页上每一项的用途句在 `App/InfoPlist.xcstrings`。
struct HealthRationaleList: View {
    let includesAppleWatchNights: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text("onboarding.health.reasons.title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            reason("onboarding.health.reason.heart", systemImage: "heart")
            reason("onboarding.health.reason.movement", systemImage: "figure.walk")
            reason("onboarding.health.reason.workouts", systemImage: "figure.run")
            reason("onboarding.health.reason.sleep", systemImage: "bed.double")
            reason("onboarding.health.reason.profile", systemImage: "person.text.rectangle")
            if includesAppleWatchNights {
                reason("onboarding.health.reason.appleWatchNights", systemImage: "applewatch")
            }
        }
    }

    /// 一条理由：符号只作点缀（读屏只读字）。
    private func reason(_ key: LocalizedStringKey, systemImage: String) -> some View {
        Label {
            Text(key)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(ChromeColors.secondaryText)
                .accessibilityHidden(true)
        }
    }
}
