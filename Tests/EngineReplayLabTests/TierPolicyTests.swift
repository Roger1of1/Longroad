import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 16 的 Z 表（裁定 R-P7-26、R-P7-27、R-P7-H3…H5）：取档规则变体的离线重算、C5 两个变体、爬坡痕迹、预注册选取。
/// 手搭轨迹，不跑引擎（离线重算与引擎逐夜相同由 `UserReplayTests` 在真实轨迹上钉住）。
@Suite("TierPolicy：滞回网格、C5 变体与预注册选取（Z 表）")
struct TierPolicyTests {

    private static let layers = ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: true)

    /// 一天：带中心 4、半宽 0.25；`rolling` = nil 时不可评估（逐日带位置 `.unavailable`）。逐日带位置按 m = 0 的沿自己算，
    /// 持续带默认等于逐日带（生产 = (0, 1) 的样子），要别的就传。
    private func day(
        _ row: Int, rolling: Double?, sustained: BandPosition? = nil, labels: Set<ContextLabel> = [], rhr: Double? = nil,
        yellow: Bool = false, reset: Bool = false, swc: Bool = true
    ) -> DayTrace {
        let band: BandPosition = rolling.map { $0 > 4.25 ? .above : ($0 < 3.75 ? .below : .within) } ?? .unavailable
        return DayTrace(
            row: row, night: row, isScored: true, daytimeSpan: 1,
            layers: swc ? Self.layers : ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: false),
            labels: labels, acute: .none, isYellow: yellow, cusumStatistic: 0, cusumIsRed: false, cusumResidual: 0,
            rhr: rhr, rhrMedian: nil, rhrMAD: nil, respiratoryZ: nil, skinTempZ: nil, threshold: 4, hasContextLabel: false,
            resetBeforeStep: false, kiviniemiTrigger: false, band: swc ? band : .unavailable, longTermFindings: [], behaviorFindings: [],
            calibration: nil, activePhi: 0.4,
            sustainedBand: swc ? (sustained ?? band) : .unavailable, swcCenter: rolling == nil ? nil : 4, swcHalfWidth: rolling == nil ? nil : 0.25,
            swcRolling7Mean: rolling, swcStateReset: reset
        )
    }

    private static let m02n2 = SustainedBandSettings(marginHalfWidths: 0.2, requiredEvaluableDays: 2)

    // MARK: - 离线重算

    @Test("网格点按 SustainedBandState 离线重算：不可评估日不推进也不清零、重置日清回带内；(0, 1) 等于逐日带")
    func offlineSustainedBands() {
        let days = [
            day(0, rolling: 3.65),               // 越下外沿（3.7）0.2 个半宽：候选 1 日
            day(1, rolling: nil),                // 不可评估：不动
            day(2, rolling: 3.65),               // 候选 2 日 → 带下
            day(3, rolling: 3.85),               // 进到下内沿（3.8）以内：回带内候选 1 日
            day(4, rolling: 3.65, reset: true),  // 重置日：先清回带内，再按今天推进（候选带下 1 日）
            day(5, rolling: 3.65),               // 候选 2 日 → 带下
        ]
        let hysteresis = TierPolicyVariant.sustainedBands(days: days, settings: Self.m02n2)
        #expect(hysteresis == [.within, .unavailable, .below, .below, .within, .below])
        #expect(TierPolicyVariant.sustainedBands(days: days, settings: .noHysteresis) == days.map(\.band))
        #expect(TierPolicyVariant.hysteresis(Self.m02n2).tiers(days: days) == [.steady, nil, .care, .care, .steady, .care])
        // SWC 层未激活的天：不可评估。
        #expect(TierPolicyVariant.sustainedBands(days: [day(0, rolling: 3.0, swc: false)], settings: .noHysteresis) == [.unavailable])
    }

    // MARK: - C5

    /// 30 行睡眠 RHR 交替 54 / 50（中位 52、0.5 × SD ≈ 1.02 → 范围约 50.98–53.02；第 29 行是 50，单个 54 夜不会连成 3 夜），
    /// 之后按 `tail` 给逐日的持续带、RHR 与标签。
    private func jointDays(_ tail: [(band: BandPosition, rhr: Double, labels: Set<ContextLabel>)]) -> [DayTrace] {
        var days = (0..<30).map { day($0, rolling: 4.0, rhr: $0 % 2 == 0 ? 54 : 50) }
        for (offset, entry) in tail.enumerated() {
            let rolling: Double = entry.band == .above ? 4.4 : (entry.band == .below ? 3.6 : 4.0)
            days.append(day(30 + offset, rolling: rolling, labels: entry.labels, rhr: entry.rhr))
        }
        return days
    }

    @Test("睡眠 RHR 的个人范围：最近 28 行不含当夜、剔除 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 夜，≥ 14 个值才有")
    func sleepRHRRanges() throws {
        var days = (0..<30).map { day($0, rolling: 4.0, rhr: $0 % 2 == 0 ? 50 : 54) }
        let ranges = TierPolicyVariant.sleepRHRRanges(days: days)
        #expect(ranges[13] == nil && ranges[14] != nil)
        let range = try #require(ranges[29])
        #expect(abs((range.lowerBound + range.upperBound) / 2 - 52) < 1e-12)
        // 一个 100 bpm 的出行夜不进范围。
        days[28] = day(28, rolling: 4.0, labels: [.travel], rhr: 100)
        #expect(TierPolicyVariant.sleepRHRRanges(days: days)[29] == TierPolicyVariant.sleepRHRRanges(days: days.map {
            $0.row == 28 ? day(28, rolling: 4.0, labels: [.travel], rhr: nil) : $0
        })[29])
    }

    @Test("J1：近 7 天 ≥ 3 个 TRAINING 夜、带上、当夜 RHR 低于范围 → Go 改 Steady；训练夜 2 个或 RHR 在范围内不改；生产档不动")
    func jointTrainingVariant() {
        let training: Set<ContextLabel> = [.training]
        let heavy = jointDays([
            (.within, 52, training), (.within, 52, training), (.within, 52, []), (.above, 49, training),
        ])
        #expect(TierPolicyVariant.jointTraining.tiers(days: heavy).last == .steady)
        #expect(heavy.last?.productionTier == .go)
        let light = jointDays([(.within, 52, []), (.within, 52, training), (.above, 49, training)])
        #expect(TierPolicyVariant.jointTraining.tiers(days: light).last == .go)
        let normalRHR = jointDays([(.within, 52, training), (.within, 52, training), (.above, 52, training)])
        #expect(TierPolicyVariant.jointTraining.tiers(days: normalRHR).last == .go)
        // 只改那一种情形：其余的天与生产档逐日相同。
        let tiers = TierPolicyVariant.jointTraining.tiers(days: heavy)
        #expect(Array(tiers.dropLast()) == heavy.dropLast().map(\.productionTier))
    }

    @Test("J2：带内、当夜与前两行 RHR 都高于各自范围 → Steady 改 Care；只有两夜不改；带上不改")
    func jointRestingHeartRateVariant() {
        let three = jointDays([(.within, 56, []), (.within, 56, []), (.within, 56, [])])
        let tiers = TierPolicyVariant.jointRestingHeartRate.tiers(days: three)
        #expect(tiers.suffix(3) == [.steady, .steady, .care])
        #expect(three.last?.productionTier == .steady)
        let two = jointDays([(.within, 52, []), (.within, 56, []), (.within, 56, [])])
        #expect(TierPolicyVariant.jointRestingHeartRate.tiers(days: two).last == .steady)
        let above = jointDays([(.within, 56, []), (.within, 56, []), (.above, 56, [])])
        #expect(TierPolicyVariant.jointRestingHeartRate.tiers(days: above).last == .go)
    }

    // MARK: - 计数与爬坡

    @Test("P 表与 Z 表一致：SlopeTierTally(trace:)（生产档）= 生产那一点的变体在同一轨迹上的计数；翻档与段长按 R-P7-H3")
    func slopeTallyMatchesProductionPolicy() {
        let days = [
            day(0, rolling: 4.0), day(1, rolling: 3.6), day(2, rolling: 3.6), day(3, rolling: nil), day(4, rolling: 4.4),
            day(5, rolling: 4.0, yellow: true), day(6, rolling: 4.0), day(7, rolling: 3.6, swc: false),
        ]
        let trace = TraceFixtures.trace(days)
        let production = SlopeTierTally(trace: trace)
        let variant = SlopeTierTally(days: days, tiers: TierPolicyVariant.hysteresis(.noHysteresis).tiers(days: days))
        #expect(production == variant)
        // Steady、Care、Care、（缺）、Go、Recover、Steady：翻档 4 次（缺档日跳过），看到的 Care→Go 1 次，相邻的 0 次。
        #expect(production.flips == 4)
        #expect(production.segmentLengths == [1, 2, 1, 1, 1] && production.careSegmentLengths == [2])
        #expect(production.careToGoSeen == 1 && production.careToGo == 0)
        #expect(production.swcDays == 7)
    }

    @Test("爬坡痕迹：目标档占比只数爬坡窗里 SWC 激活的天；首次进入延迟从开始夜算，窗内没进为 nil；回升的目标是 Go")
    func rampOutcomes() {
        let change = SlowChange(kind: .hrvDecline, startNight: 2, rampDays: 4, total: -0.12)
        let rise = SlowChange(kind: .hrvRise, startNight: 2, rampDays: 4, total: 0.12)
        let days = [
            day(0, rolling: 3.6), day(1, rolling: 3.6),                                    // 窗外
            day(2, rolling: 4.0), day(3, rolling: 4.0), day(4, rolling: 3.6), day(5, rolling: 3.6, swc: false),
            day(6, rolling: 3.6),                                                          // 窗外
        ]
        let tiers = days.map(\.productionTier)
        let null = TraceFixtures.trace((0..<7).map { day($0, rolling: 4.0) })
        let trace = UserRunTrace(scenario: .hrvDecline, effects: [.slow(change), .slow(rise)], rows: [], days: days, finalRelabels: [:])
        let outcomes = TierRampOutcome.outcomes(trace: trace, tiers: tiers, nullTrace: null, nullTiers: null.days.map(\.productionTier))
        #expect(outcomes.count == 2)
        let decline = outcomes[0]
        #expect(decline.kind == .hrvDecline && decline.entryDelay == 2)
        #expect(decline.ramp == TierRampOutcome.Share(swcDays: 3, targetDays: 1))
        #expect(decline.nullRamp == TierRampOutcome.Share(swcDays: 4, targetDays: 0))
        #expect(outcomes[1].kind == .hrvRise && outcomes[1].entryDelay == nil)
        #expect(TierRampOutcome.target(of: .hrvRise) == .go && TierRampOutcome.target(of: .restingHeartRateRise) == .care)
    }

    // MARK: - 预注册

    @Test("右删失的中位：nil 当 +∞；中位落在 +∞ 上即 +∞；偶数个取中间两个的均值")
    func censoredMedian() {
        #expect(TierPolicyPreregistration.censoredMedian([3, 1, nil]) == 3)
        #expect(TierPolicyPreregistration.censoredMedian([4, 2, 6, 8]) == 5)
        #expect(TierPolicyPreregistration.censoredMedian([4, nil, 2, nil]) == .infinity)
        #expect(TierPolicyPreregistration.censoredMedian([nil]) == .infinity)
        #expect(TierPolicyPreregistration.censoredMedian([]) == nil)
    }

    private func row(
        _ m: Double, _ n: Int, flips: Double, feasible: Bool = true
    ) -> TierPolicyPreregistration.Row {
        TierPolicyPreregistration.Row(
            settings: SustainedBandSettings(marginHalfWidths: m, requiredEvaluableDays: n), flipsPerYear: flips, careToGoSeen: 0,
            rampCareDifference: 0.05, entryDelayMedian: 10, meetsRampShare: feasible, meetsDelay: true, meetsCareToGo: true
        )
    }

    @Test("选取：不可行的点不选；翻档最少者胜；相差 < 0.05 / 人年并列时取离 (0, 1) 步数少的、再 n 小、再 m 小")
    func selection() {
        // 最少的是不可行的 (0.3, 3)；可行里 (0.2, 3) 8.00 最少，(0.1, 2) 8.04 与它并列且步数少（2 < 4）→ (0.1, 2)。
        let rows = [
            row(0, 1, flips: 12), row(0.3, 3, flips: 6, feasible: false), row(0.2, 3, flips: 8.0), row(0.1, 2, flips: 8.04),
            row(0.3, 1, flips: 8.01),
        ]
        #expect(TierPolicyPreregistration.select(rows) == SustainedBandSettings(marginHalfWidths: 0.1, requiredEvaluableDays: 2))
        // (0.2, 1) 与 (0, 3) 步数都是 2：n 小的先。
        let equalSteps = [row(0, 1, flips: 12), row(0, 3, flips: 9), row(0.2, 1, flips: 9.02)]
        #expect(TierPolicyPreregistration.select(equalSteps) == SustainedBandSettings(marginHalfWidths: 0.2, requiredEvaluableDays: 1))
        // 超出平局容差：翻档更少的赢，哪怕步数多。
        let clear = [row(0, 1, flips: 12), row(0.1, 1, flips: 9), row(0.3, 3, flips: 8.9)]
        #expect(TierPolicyPreregistration.select(clear) == SustainedBandSettings(marginHalfWidths: 0.3, requiredEvaluableDays: 3))
    }

    @Test("变体目录：网格 12 个 + C5 两个，(0, 1) 是现行，排序先网格后 C5")
    func catalog() {
        #expect(TierPolicyVariant.catalog.count == 14)
        #expect(TierPolicyVariant.catalog == TierPolicyVariant.catalog.sorted())
        #expect(TierPolicyVariant.current == .hysteresis(.noHysteresis))
        #expect(TierPolicyVariant.grid.contains(.production))
    }
}
