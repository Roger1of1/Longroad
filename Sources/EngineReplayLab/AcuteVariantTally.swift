import Foundation
import ModelEngine
import VitalsCore

/// AE 表一格在一个用户上的计数（阶段 7 Task 10；可跨用户相加）。两次回放都是引擎按该变体整段重跑的轨迹（同一用户、同一变体）：
/// 生产口径空跑给误报、推送、长期层与行为层、诊断；急性注入给感染与疫苗检出（背景 = 同一变体的空跑同窗）。
public struct AcuteVariantTally: Sendable, Equatable {
    /// 空跑的全部计数（红色事件、长期层、行为层、含误报的周报——结论表同一口径）。
    public var null = NullTally()
    public var infections = DetectionTally()
    public var vaccines = DetectionTally()
    /// 每个用户的红色事件率（每激活人年）。
    public var perUserRedRates: [Double] = []
    /// 空跑干净夜（有效标签与 `calibrationExcludedLabels` 不相交）各通道 z 的矩（AB 表同一口径）。
    public var zMoments: [AcuteChannel: ZMoments] = [:]
    /// 每个用户：该变体空跑里各次校准 φ 的中位 − 真 φ（特质）。没有校准的用户不收。
    public var phiBiases: [Double] = []
    /// 实际 ARL0 的计数（`AcuteDiagnostics.arl` 同一口径：校准日次日起到第一次越阈的暴露行数，截尾到下一次校准）。
    public var calibrations = 0
    public var atRiskRows = 0
    public var crossings = 0
    /// 每个用户的实际 ARL0（有越阈的用户）。
    public var perUserARL0: [Double] = []
    /// 空跑或急性注入里某特征的 DLM 至少一天没有输出的用户数（O 表口径；0 或 1，可相加）。
    public var numericallyBrokenUsers = 0
    /// V 表口径的记录状态 × 真实相位分格（亚组）。
    public var cyclePhases = CyclePhaseTally()

    public init() {}

    public init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?) {
        null = NullTally(trace: nullTrace, user: user)
        if let rate = NullTally.rate(null.redEvents, perDays: null.cusumDays) {
            perUserRedRates = [rate]
        }
        zMoments = AcuteDiagnostics.channelMoments(days: nullTrace.days)
        let phis = nullTrace.days.compactMap(\.calibration).map(\.phi).sorted()
        if let median = ReplayReport.quantile(phis, 0.5) {
            phiBiases = [median - user.traits.physiology.rhrPhi]
        }
        (calibrations, atRiskRows, crossings) = AcuteDiagnostics.arl(days: nullTrace.days)
        if crossings > 0 {
            perUserARL0 = [Double(atRiskRows) / Double(crossings)]
        }
        let broken = FeatureOutage(trace: nullTrace).users.values.contains { $0 > 0 }
            || (acuteTrace.map { FeatureOutage(trace: $0).users.values.contains { $0 > 0 } } ?? false)
        numericallyBrokenUsers = broken ? 1 : 0
        cyclePhases = CyclePhaseTally(
            status: user.traits.recordStatus, phase: user.cyclePhase(night:), nullTrace: nullTrace, acuteTrace: acuteTrace
        )
        guard let acuteTrace else { return }
        let redNights = acuteTrace.days.filter(\.cusumIsRed).map(\.night)
        let nullRedNights = nullTrace.days.filter(\.cusumIsRed).map(\.night)
        for effect in acuteTrace.effects {
            guard let kind = EffectEvaluator.kind(of: effect), kind == .infection || kind == .vaccine else { continue }
            let window = EffectEvaluator.window(of: effect)
            let delay = EffectEvaluator.delay(eventNights: redNights, window: window)
            let background = EffectEvaluator.delay(eventNights: nullRedNights, window: window) != nil
            if kind == .infection {
                infections.record(delay: delay, backgroundHit: background)
            } else {
                vaccines.record(delay: delay, backgroundHit: background)
            }
        }
    }

    public static func + (lhs: AcuteVariantTally, rhs: AcuteVariantTally) -> AcuteVariantTally {
        var sum = lhs
        sum.null = lhs.null + rhs.null
        sum.infections = lhs.infections + rhs.infections
        sum.vaccines = lhs.vaccines + rhs.vaccines
        sum.perUserRedRates += rhs.perUserRedRates
        sum.zMoments.merge(rhs.zMoments, uniquingKeysWith: +)
        sum.phiBiases += rhs.phiBiases
        sum.calibrations += rhs.calibrations
        sum.atRiskRows += rhs.atRiskRows
        sum.crossings += rhs.crossings
        sum.perUserARL0 += rhs.perUserARL0
        sum.numericallyBrokenUsers += rhs.numericallyBrokenUsers
        sum.cyclePhases = lhs.cyclePhases + rhs.cyclePhases
        return sum
    }

    // MARK: - 选择用的量

    /// 红色事件 / 激活人年。
    public var redEventRate: Double? {
        NullTally.rate(null.redEvents, perDays: null.cusumDays)
    }

    /// 含误报的周报 / 人年（按行为层激活人年，结论表口径）。
    public var findingWeekRate: Double? {
        NullTally.rate(null.findingWeeks, perDays: null.behaviorDays)
    }

    /// 无意义推送 / 人年（本格自己的红色事件 + 本格自己的误报周报）。
    public var pushRate: Double? {
        guard let red = redEventRate, let weeks = findingWeekRate else { return nil }
        return red + weeks
    }

    public var longTermRate: Double? {
        NullTally.rate(null.longTermTotal, perDays: null.longTermDays)
    }

    public var behaviorRate: Double? {
        NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays)
    }

    /// 实际 ARL0（合并：总暴露 ÷ 越阈次数）。
    public var pooledARL0: Double? {
        crossings > 0 ? Double(atRiskRows) / Double(crossings) : nil
    }
}
