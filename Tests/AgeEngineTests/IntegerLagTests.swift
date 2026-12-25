import Foundation
import Testing
@testable import AgeEngine

/// 规格 6.4 整数滞后：带内不跳、出带连续两次才跳、累计变化超 MDC95 立即跳、首次不等。
@Suite("IntegerLag")
struct IntegerLagTests {

    private let steady: [AgeMetric: Double] = [.vo2Max: 45, .sleepRHR: 58, .sleepRegularity: 80]

    @Test("整数滞后：首次显示不需要等待")
    func firstDisplayIsImmediate() {
        var state = DisplayLagState()
        #expect(state.displayedDelta == nil)
        let shown = IntegerLag.update(&state, delta: -3.4, levels: steady, weekIndex: 10)
        #expect(shown == -3)
        #expect(state.displayedDelta == -3)
        #expect(state.lastRounded == -3)
        #expect(state.weekIndex == 10)
        #expect(state.levelsAtLastChange == steady)
    }

    @Test("整数滞后：在带内不跳——Δ 在 (D − 0.5, D + 0.5) 内来回，显示与 levelsAtLastChange 都不动")
    func withinBandDoesNotChange() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 1)
        let drifted: [AgeMetric: Double] = [.vo2Max: 46, .sleepRHR: 60, .sleepRegularity: 82]
        #expect(IntegerLag.update(&state, delta: 3.4, levels: drifted, weekIndex: 2) == 3)
        #expect(IntegerLag.update(&state, delta: 2.6, levels: drifted, weekIndex: 3) == 3)
        #expect(IntegerLag.update(&state, delta: 2.51, levels: drifted, weekIndex: 4) == 3)
        #expect(IntegerLag.update(&state, delta: 3.49, levels: drifted, weekIndex: 5) == 3)
        #expect(state.displayedDelta == 3)
        #expect(state.levelsAtLastChange == steady, "带内不重置累计变化的基准")
        #expect(state.weekIndex == 5)
        // 带 = round(Δ) == D 的 Δ 区间
        #expect(IntegerLag.roundedCandidate(2.6) == 3)
        #expect(IntegerLag.roundedCandidate(3.5) != 3)
        #expect(IntegerLag.roundedCandidate(-2.6) == -3)
        #expect(IntegerLag.roundedCandidate(-2.5) == -3, "−2.5 half away from zero → −3，仍在 −3 的带内")
        #expect(IntegerLag.roundedCandidate(-2.49) != -3)
    }

    @Test("整数滞后：单次越过 x.5 不改显示")
    func singleCrossingDoesNotChange() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 2) == 3)
        #expect(state.displayedDelta == 3)
        #expect(state.lastRounded == 4, "候选记下来，等下次同侧")
    }

    @Test("整数滞后：越过 x.5 后回带再越过，仍不改（连续性要求相邻两次周更）")
    func flickerAcrossBoundaryNeverChanges() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 2) == 3)
        #expect(IntegerLag.update(&state, delta: 3.4, levels: steady, weekIndex: 3) == 3)
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 4) == 3)
        #expect(IntegerLag.update(&state, delta: 3.4, levels: steady, weekIndex: 5) == 3)
        #expect(state.displayedDelta == 3)
    }

    @Test("整数滞后：连续两次同侧改显示")
    func twoConsecutiveWeeksSameSideChanges() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 2) == 3)
        let shifted: [AgeMetric: Double] = [.vo2Max: 45.5, .sleepRHR: 58, .sleepRegularity: 80]
        #expect(IntegerLag.update(&state, delta: 3.7, levels: shifted, weekIndex: 3) == 4)
        #expect(state.displayedDelta == 4)
        #expect(state.levelsAtLastChange == shifted, "改显示后记下当时的水平")
        #expect(state.weekIndex == 3)
        // 负方向同样：−3 → −3.6（不改）→ −3.6（改成 −4）
        var negative = DisplayLagState()
        IntegerLag.update(&negative, delta: -3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&negative, delta: -3.6, levels: steady, weekIndex: 2) == -3)
        #expect(IntegerLag.update(&negative, delta: -3.6, levels: steady, weekIndex: 3) == -4)
    }

    @Test("整数滞后：跳两格也要连续两次（候选 5 两次才从 3 到 5）")
    func jumpOfTwoAlsoWaits() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.0, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&state, delta: 5.2, levels: steady, weekIndex: 2) == 3)
        #expect(IntegerLag.update(&state, delta: 4.8, levels: steady, weekIndex: 3) == 5)
    }

    @Test("整数滞后：连续两次同侧不要求同一个整数——显示 3 时候选先 4 后 5，第二次就改成 5（规格 6.4「同侧」）")
    func sameSideDifferentIntegersChanges() {
        // 逐周攀升：3 → 候选 4（不改）→ 候选 5（与上周同在 3 的上侧 → 改成本次的 5）。
        var climbing = DisplayLagState()
        IntegerLag.update(&climbing, delta: 3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&climbing, delta: 3.7, levels: steady, weekIndex: 2) == 3)
        #expect(IntegerLag.update(&climbing, delta: 4.6, levels: steady, weekIndex: 3) == 5)
        #expect(climbing.displayedDelta == 5)
        #expect(climbing.levelsAtLastChange == steady)
        // 在新整数的 x.5 附近抖（候选 4、5、4、5）：第二周就改，此后按新的显示整数重新计。
        var dithering = DisplayLagState()
        IntegerLag.update(&dithering, delta: 3.0, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&dithering, delta: 4.4, levels: steady, weekIndex: 2) == 3)
        #expect(IntegerLag.update(&dithering, delta: 4.6, levels: steady, weekIndex: 3) == 5)
        #expect(IntegerLag.update(&dithering, delta: 4.4, levels: steady, weekIndex: 4) == 5, "回到 4 只出带一次，不改")
        #expect(IntegerLag.update(&dithering, delta: 4.6, levels: steady, weekIndex: 5) == 5, "带内")
        // 负方向：−3 → 候选 −4 → 候选 −5 → 改成 −5。
        var negative = DisplayLagState()
        IntegerLag.update(&negative, delta: -3.0, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&negative, delta: -3.8, levels: steady, weekIndex: 2) == -3)
        #expect(IntegerLag.update(&negative, delta: -4.7, levels: steady, weekIndex: 3) == -5)
    }

    @Test("整数滞后：上周在一侧、本周在另一侧不算同侧（3 → 候选 4 → 候选 2 不改）")
    func oppositeSidesDoNotChange() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.0, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 2) == 3)
        #expect(IntegerLag.update(&state, delta: 2.4, levels: steady, weekIndex: 3) == 3)
        #expect(state.lastRounded == 2)
        // 下一周仍在下侧 → 与上周同侧，改成 2。
        #expect(IntegerLag.update(&state, delta: 2.3, levels: steady, weekIndex: 4) == 2)
    }

    @Test("整数滞后：某指标累计变化超 MDC95 立即改")
    func exceedingMDC95ChangesImmediately() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 1)
        // VO2 max 45 → 48.4（+3.4 > MDC95 3.3）：单次越过 x.5 也立即改。
        let jumped: [AgeMetric: Double] = [.vo2Max: 48.4, .sleepRHR: 58, .sleepRegularity: 80]
        #expect(IntegerLag.update(&state, delta: 3.6, levels: jumped, weekIndex: 2) == 4)
        #expect(state.levelsAtLastChange == jumped)
        // 恰等于 MDC95 不算超过（> 而非 ≥）：SRI 80 → 85（+5，整数差精确）；86 才超
        var edge = DisplayLagState()
        IntegerLag.update(&edge, delta: 3.2, levels: steady, weekIndex: 1)
        let atEdge: [AgeMetric: Double] = [.vo2Max: 45, .sleepRHR: 58, .sleepRegularity: 85]
        #expect(IntegerLag.update(&edge, delta: 3.6, levels: atEdge, weekIndex: 2) == 3)
        let pastEdge: [AgeMetric: Double] = [.vo2Max: 45, .sleepRHR: 58, .sleepRegularity: 86]
        #expect(IntegerLag.update(&edge, delta: 3.4, levels: pastEdge, weekIndex: 3) == 3, "带内不改，即使超 MDC95")
        #expect(IntegerLag.update(&edge, delta: 3.6, levels: pastEdge, weekIndex: 4) == 4, "出带且累计超 MDC95 → 立即改")
        // 累计：两周各 +2 bpm（每周 < 4.7，累计 4 < 4.7 不改）；第三周累计 +6 > 4.7 → 改。
        var cumulative = DisplayLagState()
        IntegerLag.update(&cumulative, delta: 3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&cumulative, delta: 3.4, levels: [.vo2Max: 45, .sleepRHR: 60, .sleepRegularity: 80], weekIndex: 2) == 3)
        #expect(IntegerLag.update(&cumulative, delta: 3.4, levels: [.vo2Max: 45, .sleepRHR: 62, .sleepRegularity: 80], weekIndex: 3) == 3)
        #expect(IntegerLag.update(&cumulative, delta: 3.6, levels: [.vo2Max: 45, .sleepRHR: 64, .sleepRegularity: 80], weekIndex: 4) == 4,
                "累计 +6 bpm 超 MDC95，候选 4 单次即改")
    }

    @Test("同一周（或更早的周）重复调用不算又一次周更：显示与状态都不动，连续两周仍要两个不同的周")
    func repeatedWeekDoesNotCountAsConsecutive() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 1)
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 2) == 3)
        let afterWeek2 = state
        // 同周重算（例如 AgeEngine.version 升级让 `_ageWeekly` 过期）：候选仍是 4，但这不是第二个周，不能改显示。
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 2) == 3)
        #expect(state == afterWeek2)
        // 同周重算即使累计超 MDC95 也不动（(c) 等下一个周更再判）。
        let jumped: [AgeMetric: Double] = [.vo2Max: 48.4, .sleepRHR: 58, .sleepRegularity: 80]
        #expect(IntegerLag.update(&state, delta: 3.6, levels: jumped, weekIndex: 2) == 3)
        // 更早的周同样忽略。
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 1) == 3)
        #expect(state == afterWeek2)
        // 真正的下一周：与第 2 周同侧 → 改。
        #expect(IntegerLag.update(&state, delta: 3.6, levels: steady, weekIndex: 3) == 4)
        #expect(state.weekIndex == 3)
    }

    // MARK: - commitAtOnce (AgeEngine 3.8.0)

    @Test("commitAtOnce shows the rounded number whatever the state holds, in the week the state has already seen; the lag goes on from there")
    func commitAtOnceSkipsTheLag() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: steady, weekIndex: 7)
        let levels: [AgeMetric: Double] = [.vo2Max: 46, .sleepRHR: 57, .sleepRegularity: 81]
        #expect(IntegerLag.commitAtOnce(&state, delta: -1.6, levels: levels, weekIndex: 7) == -2)
        #expect(state == makeLagState(displayed: -2, lastRounded: -2, levels: levels, weekIndex: 7))
        // As after a first showing: one crossing waits, the second changes.
        #expect(IntegerLag.update(&state, delta: -2.6, levels: levels, weekIndex: 7) == -2, "the same week")
        #expect(IntegerLag.update(&state, delta: -2.6, levels: levels, weekIndex: 8) == -2)
        #expect(IntegerLag.update(&state, delta: -2.6, levels: levels, weekIndex: 9) == -3)
    }

    @Test("commitAtOnce on an empty state is a first showing; an older week's settlement shows its number and does not move the week back")
    func commitAtOnceKeepsTheLaterWeek() {
        var empty = DisplayLagState()
        #expect(IntegerLag.commitAtOnce(&empty, delta: 2.5, levels: steady, weekIndex: 4) == 3)
        #expect(empty == makeLagState(displayed: 3, lastRounded: 3, levels: steady, weekIndex: 4))

        var ahead = makeLagState(displayed: 1, lastRounded: 1, levels: steady, weekIndex: 9)
        #expect(IntegerLag.commitAtOnce(&ahead, delta: 4.4, levels: steady, weekIndex: 8) == 4)
        #expect(ahead.weekIndex == 9)
        // Week 9 has been counted, so asking for it again changes nothing.
        #expect(IntegerLag.update(&ahead, delta: 5.2, levels: steady, weekIndex: 9) == 4)
        #expect(ahead.lastRounded == 4)
    }

    @Test("MDC95 比较只看两边都有的指标；新出现的指标不触发")
    func mdcIgnoresMetricsMissingOnEitherSide() {
        var state = DisplayLagState()
        IntegerLag.update(&state, delta: 3.2, levels: [.sleepRHR: 58], weekIndex: 1)
        let withNew: [AgeMetric: Double] = [.sleepRHR: 58, .vo2Max: 30]
        #expect(IntegerLag.update(&state, delta: 3.6, levels: withNew, weekIndex: 2) == 3)
        #expect(!IntegerLag.exceedsAnyMDC95([.vo2Max: 10], since: [.sleepRHR: 58]))
        #expect(IntegerLag.exceedsAnyMDC95([.walkingSpeed: 1.53], since: [.walkingSpeed: 1.3]))
        #expect(!IntegerLag.exceedsAnyMDC95([.walkingSpeed: 1.52], since: [.walkingSpeed: 1.3]))
    }

    @Test("候选取整 half away from zero：2.5 → 3、−2.5 → −3、0.4 → 0、−0.4 → 0")
    func roundingRule() {
        #expect(IntegerLag.roundedCandidate(2.5) == 3)
        #expect(IntegerLag.roundedCandidate(-2.5) == -3)
        #expect(IntegerLag.roundedCandidate(0.4) == 0)
        #expect(IntegerLag.roundedCandidate(-0.4) == 0)
        #expect(IntegerLag.roundedCandidate(-0.5) == -1)
    }

    @Test("lagConsecutiveWeeks == 2：状态机只存上一次候选，正好编码两次")
    func consecutiveWeeksConstant() {
        #expect(AgeParameters.Display.lagConsecutiveWeeks == 2)
    }
}
