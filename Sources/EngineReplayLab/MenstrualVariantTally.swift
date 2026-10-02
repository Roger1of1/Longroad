import Foundation
import ModelEngine
import VitalsCore

/// V 表网格一格在一个用户上的计数（阶段 7 Task 12；可跨用户相加）。两次回放都是引擎按该格整段重跑（同一用户）：
/// 生产口径空跑给误报、推送、长期层、行为层与 V 表的分格；急性注入给感染检出（背景 = 同一格的空跑同窗）。
public struct MenstrualVariantTally: Sendable, Equatable {
    public var null = NullTally()
    public var infections = DetectionTally()
    /// V 表口径：记录状态 × 真实相位（含 LUTEAL 标签的精确率与召回率）。
    public var cyclePhases = CyclePhaseTally()
    /// 空跑或急性注入里某特征的 DLM 至少一天没有输出的用户数（O 表口径）。
    public var numericallyBrokenUsers = 0
    /// 回放里周期模型（或旧锚点）换了几次（空跑）。
    public var anchorChanges = 0
    /// 第二次预注册（R-P7-M13）：激素避孕者按「在健康 app 记没记避孕方式」分开的 V 表计数（键 = 记了）。只在带记录比例的网格里填，
    /// 同一个人在不同记录比例下可能落在不同的键里，所以按比例分开记（见 `MenstrualRecordsGrid`）。
    public var hormonalByLogging: [Bool: CyclePhaseTally] = [:]

    public init() {}

    /// `contraceptionLogged`：这个人在本格的记录比例下记没记避孕方式（`MenstrualVariant.loggedContraception`）；nil = 不分（第一次预注册的网格）。
    /// 只对激素避孕者分进 `hormonalByLogging`。
    public init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?, contraceptionLogged: Bool? = nil) {
        null = NullTally(trace: nullTrace, user: user)
        cyclePhases = CyclePhaseTally(
            status: user.traits.recordStatus, phase: user.cyclePhase(night:), nullTrace: nullTrace, acuteTrace: acuteTrace
        )
        if let contraceptionLogged, user.traits.recordStatus == .femaleHormonal {
            hormonalByLogging[contraceptionLogged] = cyclePhases
        }
        let broken = FeatureOutage(trace: nullTrace).users.values.contains { $0 > 0 }
            || (acuteTrace.map { FeatureOutage(trace: $0).users.values.contains { $0 > 0 } } ?? false)
        numericallyBrokenUsers = broken ? 1 : 0
        anchorChanges = nullTrace.anchorChanges
        guard let acuteTrace else { return }
        let redNights = acuteTrace.days.filter(\.cusumIsRed).map(\.night)
        let nullRedNights = nullTrace.days.filter(\.cusumIsRed).map(\.night)
        for effect in acuteTrace.effects {
            guard let kind = EffectEvaluator.kind(of: effect), kind == .infection else { continue }
            let window = EffectEvaluator.window(of: effect)
            infections.record(
                delay: EffectEvaluator.delay(eventNights: redNights, window: window),
                backgroundHit: EffectEvaluator.delay(eventNights: nullRedNights, window: window) != nil
            )
        }
    }

    public static func + (lhs: MenstrualVariantTally, rhs: MenstrualVariantTally) -> MenstrualVariantTally {
        var sum = lhs
        sum.null = lhs.null + rhs.null
        sum.infections = lhs.infections + rhs.infections
        sum.cyclePhases = lhs.cyclePhases + rhs.cyclePhases
        sum.numericallyBrokenUsers += rhs.numericallyBrokenUsers
        sum.anchorChanges += rhs.anchorChanges
        sum.hormonalByLogging.merge(rhs.hormonalByLogging, uniquingKeysWith: +)
        return sum
    }

    // MARK: - 选择与预算用的量（未取整的点估计，R-P7-C5 的口径）

    /// 红色事件 / 确认层激活人年（全人群）。
    public var redEventRate: Double? { NullTally.rate(null.redEvents, perDays: null.cusumDays) }
    /// 无意义推送 / 人年（红色事件率 + 含误报周报 / 行为层激活人年，结论表口径）。
    public var pushRate: Double? {
        guard let red = redEventRate, let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays) else { return nil }
        return red + weeks
    }
    public var longTermRate: Double? { NullTally.rate(null.longTermTotal, perDays: null.longTermDays) }
    public var behaviorRate: Double? { NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays) }
    public var detection: Double? { infections.total > 0 ? Double(infections.detected) / Double(infections.total) : nil }

    /// 某个记录状态（全部相位合计）的计数。
    public func counts(_ status: CycleRecordStatus) -> CyclePhaseCounts {
        cyclePhases.cells.filter { $0.key.status == status }.values.reduce(CyclePhaseCounts(), +)
    }

    /// 某个记录状态的红色事件 / 确认层激活人年。
    public func redEventRate(_ status: CycleRecordStatus) -> Double? {
        let counts = counts(status)
        return NullTally.rate(counts.redEvents, perDays: counts.cusumDays)
    }

    /// 某个记录状态的感染检出（次数、总数）。
    public func detection(_ status: CycleRecordStatus) -> (detected: Int, total: Int) {
        let counts = counts(status)
        return (counts.infectionsDetected, counts.infections)
    }

    /// 某个记录状态的 LUTEAL 标签准确度。
    public func lutealLabels(_ status: CycleRecordStatus) -> LutealLabelAccuracy {
        cyclePhases.lutealLabels[status] ?? LutealLabelAccuracy()
    }

    /// 激素避孕者里记了（`true`）或没记（`false`）避孕方式的人的 LUTEAL 标签准确度（R-P7-M13）。
    public func hormonalLutealLabels(logged: Bool) -> LutealLabelAccuracy {
        hormonalByLogging[logged]?.lutealLabels[.femaleHormonal] ?? LutealLabelAccuracy()
    }

    /// 激素避孕者里记了或没记避孕方式的人的红色事件 / 确认层激活人年（R-P7-M13，只报告）。
    public func hormonalRedEventRate(logged: Bool) -> Double? {
        guard let tally = hormonalByLogging[logged] else { return nil }
        let counts = tally.cells.values.reduce(CyclePhaseCounts(), +)
        return NullTally.rate(counts.redEvents, perDays: counts.cusumDays)
    }
}
