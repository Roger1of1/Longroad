import AppCore
import Foundation
import Testing
@testable import AppPresentation

/// 引导的页码（`OnboardingPageNumber`；A8：只写「page N」，不带总数）：since 23 October 2026 the tour is page 1, night data page 2
/// and Apple Health with 「About you」 page 3, 之后按实际会走的步骤数下去；条件步出现时后面的页码挪一位，沿着流程一页一页往上数、不跳不重。
@Suite("引导：页码 OnboardingPageNumber")
struct OnboardingPageNumberTests {

    /// 完整的七页（WHOOP 写步数、要试用）。
    static let allSeven = OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true)

    @Test("完整流程：价值说明 1、夜间数据 2、健康与档案 3、步数写入 4、通知 5、试用 6、收尾 7")
    func fullFlow() {
        let expected: [OnboardingStep: Int] = [
            .tour: 1, .whoop: 2, .health: 3, .whoopWrites: 4, .notifications: 5, .trial: 6, .finale: 7,
        ]
        for (step, page) in expected {
            #expect(OnboardingPageNumber.number(step: step, steps: Self.allSeven) == page, "\(step)")
        }
    }

    @Test("profile 在健康那一页：页码同 health")
    func profileCountsAsTheHealthPage() {
        #expect(OnboardingPageNumber.number(step: .profile, steps: Self.allSeven) == 3)
        let shortest = OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false)
        #expect(OnboardingPageNumber.number(step: .profile, steps: shortest) == 3)
    }

    @Test("没有条件步（不写步数、已放行）：通知 4、收尾 5；只少步数写入（the usual public flow）：通知 4、试用 5、收尾 6")
    func conditionalStepsShiftLaterPages() {
        let shortest = OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false)
        #expect(OnboardingPageNumber.number(step: .notifications, steps: shortest) == 4)
        #expect(OnboardingPageNumber.number(step: .finale, steps: shortest) == 5)
        let withTrial = OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: true)
        #expect(OnboardingPageNumber.number(step: .notifications, steps: withTrial) == 4)
        #expect(OnboardingPageNumber.number(step: .trial, steps: withTrial) == 5)
        #expect(OnboardingPageNumber.number(step: .finale, steps: withTrial) == 6)
    }

    @Test("沿着任一种流程一页一页往上数：每一步多一页，不跳不重")
    func pagesCountUpOneByOne() {
        for writes in [false, true] {
            for trial in [false, true] {
                let steps = OnboardingFlow.steps(hasWhoopStepWrites: writes, showsTrial: trial)
                let pages: [Int] = steps.map { OnboardingPageNumber.number(step: $0, steps: steps) }
                #expect(pages == Array(1...pages.count), "writes \(writes) trial \(trial)：\(pages)")
            }
        }
    }

    @Test("当前一步不在 steps 里时按完整流程的位置数（不崩）")
    func missingStepFallsBackToFlowOrder() {
        #expect(OnboardingPageNumber.number(step: .whoop, steps: []) == 2)
        #expect(OnboardingPageNumber.number(step: .finale, steps: [.tour]) == 7)
        #expect(OnboardingPageNumber.number(step: .profile, steps: []) == 3)
    }
}
