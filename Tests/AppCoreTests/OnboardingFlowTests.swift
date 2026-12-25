import Testing
@testable import AppCore

/// 首启引导的走法（规格 10.7；阶段 6 第 3.2 节八步、裁定 R-P6-20）：价值说明在最前、试用在连接之后收尾之前；WHOOP 步数写入一步
/// 只在检测到时出现；已放行时没有试用一步（「未判定按未放行」由调用方 `OnboardingModel` 定，见 `OnboardingModelTests`）。
/// Since 23 October 2026 the profile is a section of the Health page: `.profile` keeps its raw value but is never a step of the flow.
@Suite("首启引导的走法")
struct OnboardingFlowTests {

    @Test("流程：tour → whoop → health → notifications → trial → finale（无步数写入；profile is on the health page）")
    func orderWithoutStepWrites() {
        #expect(OnboardingFlow.first == .tour)
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: true)
                == [.tour, .whoop, .health, .notifications, .trial, .finale]
        )
        #expect(OnboardingFlow.next(after: .finale, hasWhoopStepWrites: false, showsTrial: true) == nil)
    }

    @Test("流程：检测到 WHOOP 步数写入时 health 之后插 whoopWrites")
    func stepWritesInsertedAfterHealth() {
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true)
                == [.tour, .whoop, .health, .whoopWrites, .notifications, .trial, .finale]
        )
        #expect(OnboardingFlow.next(after: .health, hasWhoopStepWrites: true, showsTrial: true) == .whoopWrites)
        #expect(OnboardingFlow.next(after: .health, hasWhoopStepWrites: false, showsTrial: true) == .notifications)
    }

    @Test("流程：已放行（不给试用）时 notifications 之后直接到 finale，没有 trial 步——五页")
    func trialSkippedWhenAdmitted() {
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false)
                == [.tour, .whoop, .health, .notifications, .finale]
        )
        #expect(OnboardingFlow.next(after: .notifications, hasWhoopStepWrites: false, showsTrial: false) == .finale)
        #expect(OnboardingFlow.next(after: .notifications, hasWhoopStepWrites: false, showsTrial: true) == .trial)
        #expect(OnboardingFlow.next(after: .trial, hasWhoopStepWrites: false, showsTrial: false) == .finale)
    }

    @Test("流程：每一步都在序列里恰好一次（全开时七步，与 OnboardingStep.allCases 同序，只少 profile）")
    func allStepsInDeclaredOrder() {
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true) == OnboardingStep.allCases.filter { $0 != .profile })
    }

    @Test("Pages: five to seven, six in the usual public flow (Apple Watch, no WHOOP step writes, trial not started)")
    func pageCount() {
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: true).count == 6)
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false).count == 5)
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true).count == 7)
    }

    // MARK: - From the sample day (D-UI-25, 25 December 2026)

    @Test("From the sample: two pages, the sample and Apple Health; nothing about night data, notifications or the first weeks")
    func fromTheSample() {
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: false, startsOnSample: true) == [.tour, .health])
        #expect(OnboardingFlow.next(after: .health, hasWhoopStepWrites: false, showsTrial: false, startsOnSample: true) == nil)
    }

    @Test("From the sample: the duplicate steps and the trial keep their page after Health, only where they apply")
    func fromTheSampleWithItsConditions() {
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: false, startsOnSample: true) == [.tour, .health, .whoopWrites])
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: false, showsTrial: true, startsOnSample: true) == [.tour, .health, .trial])
        #expect(
            OnboardingFlow.steps(hasWhoopStepWrites: true, showsTrial: true, startsOnSample: true) == [.tour, .health, .whoopWrites, .trial]
        )
    }

    @Test("From the sample: a step that is no page of that flow leads back into it, so a DEBUG start on it never gets stuck")
    func strayStepsLeadOn() {
        for step in OnboardingStep.allCases {
            var visited: [OnboardingStep] = [step]
            while let last = visited.last, visited.count <= OnboardingStep.allCases.count,
                  let next = OnboardingFlow.next(after: last, hasWhoopStepWrites: true, showsTrial: true, startsOnSample: true) {
                #expect(!visited.contains(next), "\(step) comes round to \(next)")
                visited.append(next)
            }
            let stray: Set<OnboardingStep> = [.whoop, .profile, .notifications, .finale]
            #expect(visited.dropFirst().allSatisfy { !stray.contains($0) }, "\(step) leads to \(visited)")
        }
    }

    @Test("profile 没有自己的一页：page(of:) 是 health，之后照 health 往下走；其余每一步就是自己的一页")
    func profileLivesOnTheHealthPage() {
        #expect(OnboardingFlow.page(of: .profile) == .health)
        for step in OnboardingStep.allCases where step != .profile {
            #expect(OnboardingFlow.page(of: step) == step, "\(step)")
        }
        for writes in [false, true] {
            #expect(
                OnboardingFlow.next(after: .profile, hasWhoopStepWrites: writes, showsTrial: true)
                    == OnboardingFlow.next(after: .health, hasWhoopStepWrites: writes, showsTrial: true)
            )
        }
    }
}
