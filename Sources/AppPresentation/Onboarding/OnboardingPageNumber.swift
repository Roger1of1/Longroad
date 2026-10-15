import AppCore
import Foundation

/// 引导的页码（Field Notebook 样稿 first-launch 的页眉；A8：只写「page N」，不带总数；页眉的刻痕只画走过的页，也就是 N 道）。
///
/// 价值说明的三页是第 1–3 页，之后每一步一页：夜间数据是第 4 页，其余按 `steps`（实际会走的步骤，`OnboardingModel.steps`）里的位置往后数。
/// 条件步（WHOOP 步数写入、试用）出现与否会让后面的页码挪一位——不带总数，挪了也不矛盾。也因为会挪（试用放行后收尾接过试用的页码），
/// 翻页的方向不按页码比，视图按页在完整流程里的序号比（`OnboardingContent`）。
///
/// 纯函数，只 import AppCore 的步骤枚举与 Foundation（云端探测包编、跑它的测试）。
public enum OnboardingPageNumber {

    /// `step` 不在 `steps` 里时（不该发生：模型的 `steps` 总含当前一步）按完整流程里的位置数，不崩。
    public static func number(step: OnboardingStep, tourPage: TourPage, steps: [OnboardingStep]) -> Int {
        if step == .tour {
            return tourPage.rawValue + 1
        }
        let index: Int = steps.firstIndex(of: step) ?? OnboardingStep.allCases.firstIndex(of: step) ?? 0
        return TourPage.allCases.count + index
    }
}
