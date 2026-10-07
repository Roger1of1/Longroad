import AppPresentation
import SwiftUI
import VitalsCore

/// 引导的「夜间数据从哪来」一步（阶段 6 附录 C 裁定 R-P6-34；R-P7-I2）：两条路必选一条，没有「以后再说」，设置里随时可换。
///
/// - WHOOP 路（缺省）：连接视图（`WhoopConnectView`，按 `WhoopConnectMethod` 两种画法，按钮在视图里）；连上后底部操作栏是 Continue。
/// - Apple Watch 路（操作栏的「Use Apple Watch Instead」）：同一步里的说明——夜里戴着 Apple Watch 睡觉、建议睡前开「睡眠」专注以读到腕温、
///   没戴的夜按缺失（与任何设备同口径）——加 Continue；Continue 由模型写 `ProfileSettings.nightSource = .appleWatch`。
///
/// 来源中立（R-P6-36）：标题与说明不假定用户有 WHOOP。
struct NightDataStep: View {
    let model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            OnboardingHeader(title: "onboarding.night.title", lead: "onboarding.night.lead")
            switch model.nightPath {
            case .whoop:
                WhoopConnectView(model: model.connection)
            case .appleWatch:
                appleWatchExplainer
            }
        }
    }

    private var appleWatchExplainer: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text("onboarding.night.appleWatch.title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            point("onboarding.night.appleWatch.wear", systemImage: "applewatch")
            point("onboarding.night.appleWatch.sleepFocus", systemImage: "bed.double")
            point("onboarding.night.appleWatch.missing", systemImage: "moon.zzz")
            FootnoteText("onboarding.night.appleWatch.footer")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.appleWatchExplainer)
    }

    /// 说明里的一条：符号只作点缀（读屏只读字）。
    private func point(_ key: LocalizedStringKey, systemImage: String) -> some View {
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
