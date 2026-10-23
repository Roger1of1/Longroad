import AppCore
import Foundation

/// 引导的页码（Field Notebook 样稿 first-launch 的页眉；A8：只写「page N」，不带总数；页眉的刻痕只画走过的页，也就是 N 道）。
///
/// One page per step of `steps` (实际会走的步骤，`OnboardingModel.steps`), counted from 1: the tour is page 1 and night data page 2
/// (since 23 October 2026, when the three tour pages became one and the profile moved onto the Health page, which is page 3).
/// 条件步（WHOOP 步数写入、试用）出现与否会让后面的页码挪一位——不带总数，挪了也不矛盾。也因为会挪（试用放行后收尾接过试用的页码），
/// 翻页的方向不按页码比，视图按页在完整流程里的序号比（`OnboardingContent`）。
///
/// 纯函数，只 import AppCore 的步骤枚举与 Foundation（云端探测包编、跑它的测试）。
public enum OnboardingPageNumber {

    /// `step` 是页所属的那一步（`.profile` 数成健康一页，`OnboardingFlow.page(of:)`）。不在 `steps` 里时（不该发生：模型的 `steps`
    /// 总含当前一步）按完整流程里的位置数，不崩。
    public static func number(step: OnboardingStep, steps: [OnboardingStep]) -> Int {
        let page: OnboardingStep = OnboardingFlow.page(of: step)
        if let index = steps.firstIndex(of: page) {
            return index + 1
        }
        let full: [OnboardingStep] = OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true)
        return (full.firstIndex(of: page) ?? 0) + 1
    }
}
