import AgeEngine
import Foundation
import Insights
import Testing
@testable import AppPresentation

/// 身体年龄的数：点与区间同 `AgeLineFormatter`（去掉当日状态项）、标题按呈现类别（R-P7-33）、哪一种（正式 / 早期估计 / 校准中）、
/// What moves it 只写影响（D-UI-10 第 3、4、7 条，A10）。
@Suite("Readouts：身体年龄 BodyAgeFigures / EarlyBodyAgeEstimate")
struct BodyAgeFiguresTests {

    @Test("点 = 实际年龄 + Δ；区间两端四舍五入（half away from zero）并框住点——与 AgeLineFormatter 不加状态项时逐一相同")
    func matchesAgeLineFormatterWithoutStatusTerm() {
        let intervals: [(Double, Double)] = [(-5.5, -0.5), (-4.49, 1.5), (-2.5, 2.5), (0.5, 4.5), (-12.5, -7.25), (-1, -1)]
        for age in [25, 40, 61] {
            for (lower, upper) in intervals {
                for displayed in [-10, -3, 0, 2, 6] {
                    let estimate = ReadoutFixtures.estimate(delta: Double(displayed), lower: lower, upper: upper, displayed: displayed)
                    let figures = BodyAgeFigures(
                        actualAge: age, delta: displayed, interval: lower...upper,
                        presentation: BodyAgePresentation.classify(displayDelta: displayed), weekIndex: 1
                    )
                    let line = AgeLineFormatter.ageLine(actualAgeYears: age, estimate: estimate, statusAdjustment: 0)
                    guard case .estimate(let delta, let lineLower, let lineUpper) = line else {
                        Issue.record("已解除的估计应给出年龄行")
                        continue
                    }
                    #expect(figures.point == age + delta)
                    #expect(figures.likelyRange == lineLower...lineUpper, "\(age) \(lower)…\(upper) Δ\(displayed)")
                }
            }
        }
    }

    @Test("报告里的身体年龄：类别照报告（Δ −3 是持平，不说年轻）；不知道生日时只有 Δ 与 Δ 区间")
    func reportSummaryAndUnknownBirthday() {
        let summary = BodyAgeSummary(displayDelta: -3, interval: -5.4...(-0.6), presentation: .onParWithPeers, weekIndex: 352, lowConfidenceItems: [])
        let figures = BodyAgeFigures.make(summary: summary, actualAge: 40)
        #expect(figures.point == 37 && figures.likelyRange == 35...39 && figures.presentation == .onParWithPeers)
        #expect(figures.weekIndex == 352)
        let unknown = BodyAgeFigures.make(summary: summary, actualAge: nil)
        #expect(unknown.point == nil && unknown.likelyRange == nil)
        #expect(unknown.delta == -3 && unknown.deltaRange == -5...(-1))
    }

    @Test("哪一种：报告有 → 正式；报告没有、周更已解除 → 正式（同一周的数）；校准中 → 早期估计；没有周更或全部灰项 → 校准中")
    func stateSelection() throws {
        let summary = BodyAgeSummary(displayDelta: 6, interval: 3...9, presentation: .olderThanPeers, weekIndex: 352, lowConfidenceItems: [])
        guard case .released(let fromReport) = BodyAgeFigures.state(summary: summary, latestEstimate: nil, actualAge: 50) else {
            Issue.record("报告有身体年龄应为正式值")
            return
        }
        #expect(fromReport.point == 56)

        let released = ReadoutFixtures.estimate(delta: -6.2, lower: -8.4, upper: -4.1, displayed: -6)
        guard case .released(let fromWeekly) = BodyAgeFigures.state(summary: nil, latestEstimate: released, actualAge: 50) else {
            Issue.record("周更已解除应为正式值")
            return
        }
        #expect(fromWeekly.delta == -6 && fromWeekly.presentation == .youngerThanPeers && fromWeekly.likelyRange == 42...46)

        let calibrating = ReadoutFixtures.estimate(delta: -2.6, lower: -6.1, upper: 0.4, displayed: nil)
        guard case .early(let early) = BodyAgeFigures.state(summary: nil, latestEstimate: calibrating, actualAge: 40) else {
            Issue.record("校准中应给早期估计")
            return
        }
        #expect(early.figures.delta == -3 && early.figures.point == 37 && early.figures.likelyRange == 34...40)
        #expect(early.figures.presentation == .onParWithPeers, "Δ −3 是持平（R-P7-33）")
        #expect(early.centreDelta == -2.6 && early.confidenceMarks == 1)

        #expect(BodyAgeFigures.state(summary: nil, latestEstimate: nil, actualAge: 40) == .calibrating)
        let allGreyed = ReadoutFixtures.estimate(
            delta: 0, lower: 0, upper: 0, displayed: nil, contributions: AgeMetric.allCases.map { ReadoutFixtures.contribution($0, years: 0, greyed: true) }
        )
        #expect(BodyAgeFigures.state(summary: nil, latestEstimate: allGreyed, actualAge: 40) == .calibrating, "全部灰项不是估计")
    }

    @Test("早期估计：中心 Δ 四舍五入 half away from zero（−2.5 → −3、2.5 → 3）；已解除的不是早期估计")
    func earlyEstimateRounding() throws {
        let negative = try #require(EarlyBodyAgeEstimate.make(
            estimate: ReadoutFixtures.estimate(delta: -2.5, lower: -4, upper: -1, displayed: nil), actualAge: 30
        ))
        #expect(negative.figures.delta == -3)
        let positive = try #require(EarlyBodyAgeEstimate.make(
            estimate: ReadoutFixtures.estimate(delta: 5.5, lower: 2, upper: 9, displayed: nil), actualAge: 30
        ))
        #expect(positive.figures.delta == 6 && positive.figures.presentation == .olderThanPeers)
        #expect(EarlyBodyAgeEstimate.make(estimate: ReadoutFixtures.estimate(delta: 1, lower: 0, upper: 2, displayed: 1), actualAge: 30) == nil)
    }

    @Test("What moves it：年数 < 0 helps、> 0 adds years、恰为 0 不写词、灰项或权重 0 not counted；收缩压只在有读数时列出")
    func factorsWriteEffectsOnly() {
        let contributions = [
            ReadoutFixtures.contribution(.vo2Max, years: -1.2),
            ReadoutFixtures.contribution(.sleepRHR, years: 0.8),
            ReadoutFixtures.contribution(.sleepRegularity, years: 0),
            ReadoutFixtures.contribution(.walkingSpeed, years: 0, weight: 0),
            ReadoutFixtures.contribution(.systolicBP, years: 0, greyed: true),
        ]
        #expect(BodyAgeFigures.factors(contributions) == [
            BodyAgeFigures.Factor(metric: .vo2Max, effect: .helps),
            BodyAgeFigures.Factor(metric: .sleepRHR, effect: .addsYears),
            BodyAgeFigures.Factor(metric: .sleepRegularity, effect: .noEffect),
            BodyAgeFigures.Factor(metric: .walkingSpeed, effect: .notCounted),
        ])
        var withBP = contributions
        withBP[4] = ReadoutFixtures.contribution(.systolicBP, years: 0.4)
        withBP[0] = ReadoutFixtures.contribution(.vo2Max, years: 0, greyed: true)
        #expect(BodyAgeFigures.factors(withBP).map(\.effect) == [.notCounted, .addsYears, .noEffect, .notCounted, .addsYears])
        #expect(BodyAgeFigures.factors(withBP).last?.metric == .systolicBP)
    }
}
