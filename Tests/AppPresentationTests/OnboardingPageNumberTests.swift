import AppCore
import Foundation
import Testing
@testable import AppPresentation

/// 引导的页码（`OnboardingPageNumber`；A8：只写「page N」，不带总数）：价值说明三页是 1–3，夜间数据是 4，之后按实际会走的步骤数下去；
/// 条件步出现时后面的页码挪一位，沿着流程一页一页往上数、不跳不重。
@Suite("引导：页码 OnboardingPageNumber")
struct OnboardingPageNumberTests {

    /// 完整的十页（WHOOP 写步数、要试用）：样稿 first-launch 的 1…10。
    static let allTen = OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true)

    @Test("价值说明三页是第 1、2、3 页（与 steps 无关）")
    func tourPages() {
        #expect(OnboardingPageNumber.number(step: .tour, tourPage: .slope, steps: Self.allTen) == 1)
        #expect(OnboardingPageNumber.number(step: .tour, tourPage: .weather, steps: Self.allTen) == 2)
        #expect(OnboardingPageNumber.number(step: .tour, tourPage: .focus, steps: []) == 3)
    }

    @Test("完整流程：夜间数据 4、健康 5、档案 6、步数写入 7、通知 8、试用 9、收尾 10")
    func fullFlow() {
        let expected: [OnboardingStep: Int] = [
            .whoop: 4, .health: 5, .profile: 6, .whoopWrites: 7, .notifications: 8, .trial: 9, .finale: 10,
        ]
        for (step, page) in expected {
            #expect(OnboardingPageNumber.number(step: step, tourPage: .slope, steps: Self.allTen) == page, "\(step)")
        }
    }

    @Test("没有条件步（不写步数、已放行）：通知 7、收尾 8；只少步数写入：试用 8、收尾 9")
    func conditionalStepsShiftLaterPages() {
        let shortest = OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false)
        #expect(OnboardingPageNumber.number(step: .notifications, tourPage: .slope, steps: shortest) == 7)
        #expect(OnboardingPageNumber.number(step: .finale, tourPage: .slope, steps: shortest) == 8)
        let withTrial = OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: true)
        #expect(OnboardingPageNumber.number(step: .trial, tourPage: .slope, steps: withTrial) == 8)
        #expect(OnboardingPageNumber.number(step: .finale, tourPage: .slope, steps: withTrial) == 9)
    }

    @Test("沿着任一种流程一页一页往上数：价值说明三页之后每一步多一页，不跳不重")
    func pagesCountUpOneByOne() {
        for writes in [false, true] {
            for trial in [false, true] {
                let steps = OnboardingFlow.steps(hasWhoopStepWrites: writes, showsTrial: trial)
                var pages: [Int] = TourPage.allCases.map { OnboardingPageNumber.number(step: .tour, tourPage: $0, steps: steps) }
                for step in steps where step != .tour {
                    pages.append(OnboardingPageNumber.number(step: step, tourPage: .slope, steps: steps))
                }
                #expect(pages == Array(1...pages.count), "writes \(writes) trial \(trial)：\(pages)")
            }
        }
    }

    @Test("当前一步不在 steps 里时按完整流程的位置数（不崩）")
    func missingStepFallsBackToFlowOrder() {
        #expect(OnboardingPageNumber.number(step: .whoop, tourPage: .slope, steps: []) == 4)
        #expect(OnboardingPageNumber.number(step: .finale, tourPage: .slope, steps: [.tour]) == 3 + 7)
    }
}
