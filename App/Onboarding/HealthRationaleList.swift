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
            PointLabel("onboarding.health.reason.heart", systemImage: "heart")
            PointLabel("onboarding.health.reason.movement", systemImage: "figure.walk")
            PointLabel("onboarding.health.reason.workouts", systemImage: "figure.run")
            PointLabel("onboarding.health.reason.sleep", systemImage: "bed.double")
            PointLabel("onboarding.health.reason.profile", systemImage: "person.text.rectangle")
            if includesAppleWatchNights {
                PointLabel("onboarding.health.reason.appleWatchNights", systemImage: "applewatch")
            }
        }
    }
}
