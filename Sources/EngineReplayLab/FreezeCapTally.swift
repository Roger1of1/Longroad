import Foundation
import ModelEngine

/// 一个冻结上限变体（`LevelFreezeCapVariant`）在一个用户上的计数（可跨用户相加）：空跑的误报、急性注入的检出与基线保护、
/// 缓慢 RHR 上升的检出。三种回放都是引擎按该 L 整段重跑的轨迹（同一用户、同一 L）。
public struct FreezeCapTally: Sendable, Equatable {
    /// 该 L 下空跑的全部计数（红色、长期层、行为层、含误报的周报）——结论表的同一口径。
    public var null = NullTally()
    /// 该 L 下急性注入跑的计数：长期层在感染簇之后是否多报睡眠 RHR 恶化（急性期读数进了基线的后果）。
    public var acute = NullTally()
    /// 空跑里确认层激活且统计量 > 0 的天数，与其中水平冻结的天数（该 L 下）。
    public var positiveDays = 0
    public var frozenDays = 0
    /// 急性注入里感染簇的夜（簇首夜至簇末，确认层激活）、其中统计量 > 0 的、其中因上限而解冻的（统计量 > 0 但本段已超过 L 天）。
    public var infectionNights = 0
    public var infectionPositiveNights = 0
    public var infectionReleasedNights = 0
    /// 空跑里统计量连续 > 0 的各段长度（天）。与 L 无关，各变体应逐个相同（常驻测试钉住）。
    public var streakLengths: [Int] = []
    /// 感染簇的睡眠 RHR 水平抬高（bpm，同一 L 下急性注入跑减成对空跑，按生活计划夜配对）：簇首夜至簇末 + 14 夜里的最大值。
    /// 只收两次回放的睡眠 RHR 都数值完好的用户（见下文「数值失效」）。
    public var infectionLevelPeaks: [Double] = []
    /// 同上，簇末后第 2 周（簇末 + 8…+ 14 夜）的平均值：恢复之后基线里还留着多少。
    public var infectionLevelResiduals: [Double] = []
    /// 检出：感染簇（急性注入，确认层红色，窗与 `EffectEvaluator` 相同）、缓慢 RHR 上升（长期层睡眠 RHR 恶化，窗 112 夜）。
    /// 背景 = 同一 L 的空跑同窗同判据。
    public var detections: [EffectGroup: DetectionTally] = [:]

    // 睡眠 RHR 的 DLM 数值失效：`.regressionOnly` 部分更新不维护跨块协方差，协方差会失去正定性，某天一步算出非有限值，R-2-2 回退到
    // 步前状态——坏掉的状态此后天天重演，特征从那天起多半一直缺席（2.6.0 就有，与上限无关的部分见报告）。失效用户的水平与长期层
    // 数字不可信，所以另给「数值完好」子集的计数。子集对各 L 取同一批用户（在所有评估的 L 下该场景的睡眠 RHR 都一天不缺，
    // `ReplayLab.freezeCapVariants` 判定），变体之间才是成对比较。

    /// 空跑 / 缓慢上升跑里睡眠 RHR 的 DLM 出现过非有限（某天没有该特征输出）的用户数（该 L 自己的轨迹；0 或 1，可相加）。
    public var nullNonFiniteUsers = 0
    public var riseNonFiniteUsers = 0
    /// 空跑的计数，只收数值完好子集的用户。
    public var nullIntact = NullTally()
    /// 缓慢 RHR 上升的检出，只收数值完好子集的用户（背景同上）。
    public var intactRiseDetections = DetectionTally()
    /// 缓慢 RHR 上升与 L = ∞ 逐个效应成对比较：这个 L 检出而 ∞ 没检出的效应数、反过来的效应数（McNemar 的两个不一致格）。
    /// 配置里没有 ∞ 时都为 0。
    public var riseGainedVersusUnbounded = 0
    public var riseLostVersusUnbounded = 0

    /// 污染的观察窗：簇末之后多少夜。
    static let contaminationTailNights = 14
    /// 残留取簇末后第几夜起的平均（第 2 周）。
    static let residualFromNight = 8

    public init() {}

    /// 一个用户、一个 L 的三种回放（缺的场景跳过）。`intact`：这个用户在所有评估的 L 下睡眠 RHR 都数值完好的场景（数值完好子集）；
    /// 缺省按本 L 自己的轨迹判。
    public init(
        variant: LevelFreezeCapVariant, traces: [ReplayScenario: UserRunTrace], user: SyntheticUser,
        intact: Set<ReplayScenario>? = nil
    ) {
        guard let null = traces[.null] else { return }
        let intact = intact ?? Set(traces.filter { Self.isRHRIntact($0.value) }.keys)
        self.null = NullTally(trace: null, user: user)
        nullNonFiniteUsers = Self.isRHRIntact(null) ? 0 : 1
        if intact.contains(.null) {
            nullIntact = self.null
        }
        let frozen = variant.frozenDays(in: null.days)
        positiveDays = null.days.filter { $0.layers.acuteCUSUM && $0.cusumStatistic > 0 }.count
        frozenDays = frozen.filter { $0 }.count
        streakLengths = LevelFreezeCapVariant.streakLengths(in: null.days)
        let nullReds = null.days.filter(\.cusumIsRed).map(\.night)

        if let acute = traces[.acute] {
            self.acute = NullTally(trace: acute, user: user)
            recordInfections(
                variant: variant, acute: acute, null: null, nullReds: nullReds,
                levelsComparable: intact.contains(.null) && intact.contains(.acute)
            )
        }
        if let rise = traces[.restingHeartRateRise] {
            let riseIntact = intact.contains(.restingHeartRateRise)
            riseNonFiniteUsers = Self.isRHRIntact(rise) ? 0 : 1
            let kind = EffectOutcome.Kind.restingHeartRateRise
            let events = EffectEvaluator.eventNights(for: kind, in: rise.days)
            let background = EffectEvaluator.eventNights(for: kind, in: null.days)
            for effect in rise.effects where EffectEvaluator.kind(of: effect) == kind {
                let window = EffectEvaluator.window(of: effect)
                let delay = EffectEvaluator.delay(eventNights: events, window: window)
                let backgroundHit = EffectEvaluator.delay(eventNights: background, window: window) != nil
                detections[EffectGroup(kind: kind, scenario: .restingHeartRateRise), default: DetectionTally()].record(
                    delay: delay, backgroundHit: backgroundHit
                )
                if riseIntact {
                    intactRiseDetections.record(delay: delay, backgroundHit: backgroundHit)
                }
            }
        }
    }

    /// 缓慢 RHR 上升跑里每个上升效应（按注入顺序）是否在窗内检出。
    static func riseDetected(_ trace: UserRunTrace) -> [Bool] {
        let kind = EffectOutcome.Kind.restingHeartRateRise
        let events = EffectEvaluator.eventNights(for: kind, in: trace.days)
        return trace.effects.filter { EffectEvaluator.kind(of: $0) == kind }.map { effect in
            EffectEvaluator.delay(eventNights: events, window: EffectEvaluator.window(of: effect)) != nil
        }
    }

    /// 轨迹里睡眠 RHR 每天都有 DLM 输出（没有一天因非有限被拒）。
    static func isRHRIntact(_ trace: UserRunTrace) -> Bool {
        trace.days.allSatisfy { $0.rhrLevel != nil }
    }

    /// `levelsComparable`：急性注入跑与空跑的睡眠 RHR 都数值完好。否则不记水平抬高——失效前的协方差已不正定，水平的差是数值问题，
    /// 不是急性期读数进了基线。
    private mutating func recordInfections(
        variant: LevelFreezeCapVariant, acute: UserRunTrace, null: UserRunTrace, nullReds: [Int], levelsComparable: Bool
    ) {
        let streaks = LevelFreezeCapVariant.positiveStreaks(in: acute.days)
        let reds = acute.days.filter(\.cusumIsRed).map(\.night)
        var nullLevel: [Int: Double] = [:]
        for day in null.days {
            if let level = day.rhrLevel {
                nullLevel[day.night] = level
            }
        }
        for effect in acute.effects {
            guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
            let window = EffectEvaluator.window(of: effect)
            detections[EffectGroup(kind: .infection, scenario: .acute), default: DetectionTally()].record(
                delay: EffectEvaluator.delay(eventNights: reds, window: window),
                backgroundHit: EffectEvaluator.delay(eventNights: nullReds, window: window) != nil
            )
            let clusterNights = cluster.startNight...cluster.lastNight
            let observed = cluster.startNight...(cluster.lastNight + Self.contaminationTailNights)
            let residualNights = (cluster.lastNight + Self.residualFromNight)...(cluster.lastNight + Self.contaminationTailNights)
            var peak: Double?
            var residual: [Double] = []
            for (index, day) in acute.days.enumerated() {
                if clusterNights.contains(day.night), day.layers.acuteCUSUM {
                    infectionNights += 1
                    if day.cusumStatistic > 0 {
                        infectionPositiveNights += 1
                        if let cap = variant.capDays, streaks[index] > cap {
                            infectionReleasedNights += 1
                        }
                    }
                }
                guard levelsComparable, observed.contains(day.night), let level = day.rhrLevel,
                      let reference = nullLevel[day.night] else {
                    continue
                }
                let shift = level - reference
                peak = max(peak ?? shift, shift)
                if residualNights.contains(day.night) {
                    residual.append(shift)
                }
            }
            if let peak {
                infectionLevelPeaks.append(peak)
            }
            if !residual.isEmpty {
                infectionLevelResiduals.append(residual.reduce(0, +) / Double(residual.count))
            }
        }
    }

    public static func + (lhs: FreezeCapTally, rhs: FreezeCapTally) -> FreezeCapTally {
        var sum = lhs
        sum.null = lhs.null + rhs.null
        sum.acute = lhs.acute + rhs.acute
        sum.positiveDays += rhs.positiveDays
        sum.frozenDays += rhs.frozenDays
        sum.infectionNights += rhs.infectionNights
        sum.infectionPositiveNights += rhs.infectionPositiveNights
        sum.infectionReleasedNights += rhs.infectionReleasedNights
        sum.streakLengths += rhs.streakLengths
        sum.infectionLevelPeaks += rhs.infectionLevelPeaks
        sum.infectionLevelResiduals += rhs.infectionLevelResiduals
        sum.detections.merge(rhs.detections, uniquingKeysWith: +)
        sum.nullNonFiniteUsers += rhs.nullNonFiniteUsers
        sum.riseNonFiniteUsers += rhs.riseNonFiniteUsers
        sum.nullIntact = lhs.nullIntact + rhs.nullIntact
        sum.intactRiseDetections = lhs.intactRiseDetections + rhs.intactRiseDetections
        sum.riseGainedVersusUnbounded += rhs.riseGainedVersusUnbounded
        sum.riseLostVersusUnbounded += rhs.riseLostVersusUnbounded
        return sum
    }
}
