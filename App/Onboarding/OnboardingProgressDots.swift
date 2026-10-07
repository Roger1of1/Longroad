import AppCore
import SwiftUI

/// 引导顶部的进度点：每一步一个点，当前一步拉长成短条。步数随事实变（WHOOP 步数写入、试用），由 `OnboardingModel.steps` 给。
/// 读屏读成一句「第几步，共几步」（静态文字；`onboarding.*` 不在无数字区域里；画面上的点本身不带数字）。
struct OnboardingProgressDots: View {
    let steps: [OnboardingStep]
    let current: OnboardingStep

    /// 点的直径与当前一步那根短条的长度（pt）。
    private static let dotSize: CGFloat = 6
    private static let currentLength: CGFloat = 18

    var body: some View {
        HStack(spacing: Self.dotSize) {
            ForEach(steps, id: \.self) { step in
                (step == current ? Color.primary : Color.secondary.opacity(0.35))
                    .frame(width: step == current ? Self.currentLength : Self.dotSize, height: Self.dotSize)
                    .clipShape(.capsule)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("onboarding.progress \(position) \(steps.count)"))
        // 读屏当一句状态文字读（点只有 6 pt 高，当可交互元素时点击区不够，无障碍审计）。
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(AccessibilityID.Onboarding.progressDots)
    }

    /// 当前一步是第几步（从 1 起）。
    private var position: Int {
        (steps.firstIndex(of: current) ?? 0) + 1
    }
}
