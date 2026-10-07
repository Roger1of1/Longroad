import Testing
@testable import AppCore

/// 首启引导的走法（规格 10.7；阶段 6 第 3.2 节八步、裁定 R-P6-20）：价值说明在最前、试用在连接之后收尾之前；WHOOP 步数写入一步
/// 只在检测到时出现；已放行时没有试用一步（「未判定按未放行」由调用方 `OnboardingModel` 定，见 `OnboardingModelTests`）。
@Suite("首启引导的走法")
struct OnboardingFlowTests {

    @Test("流程：tour → whoop → health → profile → notifications → trial → finale（无步数写入）")
    func orderWithoutStepWrites() {
        #expect(OnboardingFlow.first == .tour)
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: true)
                == [.tour, .whoop, .health, .profile, .notifications, .trial, .finale]
        )
        #expect(OnboardingFlow.next(after: .finale, hasWhoopStepWrites: false, showsTrial: true) == nil)
    }

    @Test("流程：检测到 WHOOP 步数写入时 profile 之后插 whoopWrites")
    func stepWritesInsertedAfterProfile() {
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true)
                == [.tour, .whoop, .health, .profile, .whoopWrites, .notifications, .trial, .finale]
        )
        #expect(OnboardingFlow.next(after: .profile, hasWhoopStepWrites: true, showsTrial: true) == .whoopWrites)
        #expect(OnboardingFlow.next(after: .profile, hasWhoopStepWrites: false, showsTrial: true) == .notifications)
    }

    @Test("流程：已放行（不给试用）时 notifications 之后直接到 finale，没有 trial 步")
    func trialSkippedWhenAdmitted() {
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false)
                == [.tour, .whoop, .health, .profile, .notifications, .finale]
        )
        #expect(OnboardingFlow.next(after: .notifications, hasWhoopStepWrites: false, showsTrial: false) == .finale)
        #expect(OnboardingFlow.next(after: .notifications, hasWhoopStepWrites: false, showsTrial: true) == .trial)
        #expect(OnboardingFlow.next(after: .trial, hasWhoopStepWrites: false, showsTrial: false) == .finale)
    }

    @Test("流程：每一步都在序列里恰好一次（全开时八步齐全，与 OnboardingStep.allCases 同序）")
    func allStepsInDeclaredOrder() {
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true) == OnboardingStep.allCases)
    }
}
