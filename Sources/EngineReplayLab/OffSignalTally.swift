import Foundation
import Insights
import ModelEngine
import VitalsCore

/// Y 表的一组计数（计划 Task 21，裁定 R-P7-E45）：一种「有点不对劲」设置下，空跑的 possible / likely 与急性注入跑的感染簇命中。
/// 一个用户或一群人合计。
public struct OffSignalCounts: Sendable, Equatable {
    /// 空跑：确认层激活的天（分母，与红色事件率同一个）、possible 与 likely 的天。
    public var cusumDays = 0
    public var possibleDays = 0
    public var likelyDays = 0
    /// 空跑：likely 与「红事件期」（[t − 6, t] 内有未撤销的红）不一致的天——应为 0。
    public var likelyMismatchDays = 0
    /// 空跑：有生产档位的天、其中显示档因「有点不对劲」改变的天（possible 把 Go 收成 Steady、likely 改成 Recover）。
    public var tierDays = 0
    public var displayChangedDays = 0
    /// 空跑：possible 的来源。
    public var causes: [OffSignalGrader.Cause: Int] = [:]
    /// 急性注入跑：感染簇、首夜与次夜里有一夜 ≥ possible 的簇（早期命中）、簇窗内有一夜 ≥ possible 的簇；疫苗簇同理（只报告）。
    public var infectionClusters = 0
    public var infectionEarlyHits = 0
    public var infectionHits = 0
    public var vaccineClusters = 0
    public var vaccineHits = 0

    public init() {}

    public static func + (lhs: OffSignalCounts, rhs: OffSignalCounts) -> OffSignalCounts {
        var sum = lhs
        sum.cusumDays += rhs.cusumDays
        sum.possibleDays += rhs.possibleDays
        sum.likelyDays += rhs.likelyDays
        sum.likelyMismatchDays += rhs.likelyMismatchDays
        sum.tierDays += rhs.tierDays
        sum.displayChangedDays += rhs.displayChangedDays
        sum.causes.merge(rhs.causes, uniquingKeysWith: +)
        sum.infectionClusters += rhs.infectionClusters
        sum.infectionEarlyHits += rhs.infectionEarlyHits
        sum.infectionHits += rhs.infectionHits
        sum.vaccineClusters += rhs.vaccineClusters
        sum.vaccineHits += rhs.vaccineHits
        return sum
    }

    /// 每激活人年（确认层激活的天 ÷ 365.25）。
    public func perActiveYear(_ count: Int) -> Double? {
        cusumDays > 0 ? Double(count) / (Double(cusumDays) / 365.25) : nil
    }

    public var possiblePerYear: Double? { perActiveYear(possibleDays) }
    public var likelyPerYear: Double? { perActiveYear(likelyDays) }
    public var earlyHitRate: Double? { infectionClusters > 0 ? Double(infectionEarlyHits) / Double(infectionClusters) : nil }
    public var hitRate: Double? { infectionClusters > 0 ? Double(infectionHits) / Double(infectionClusters) : nil }
    public var vaccineHitRate: Double? { vaccineClusters > 0 ? Double(vaccineHits) / Double(vaccineClusters) : nil }
    public var displayChangedShare: Double? { tierDays > 0 ? Double(displayChangedDays) / Double(tierDays) : nil }
}

/// Y 表（一个用户）：只给 likely（`likelyOnly`，Insights 1.0.0 的生产）、预注册六格与第二次口径的二十格（Y3，裁定 R-P7-E46）各一份。需要 WHOOP 口径的空跑与急性注入跑；
/// 阶段 6 人群或缺场景时为空。
public struct OffSignalTally: Sendable, Equatable {
    public var points: [OffSignalSettings: OffSignalCounts] = [:]

    public init() {}

    /// Y 表的行：只给 likely 在前，其后是预注册六格。
    public static let settings: [OffSignalSettings] = [.likelyOnly] + OffSignalSettings.grid

    /// 全部要数的设置：Y 表的行 + 第二次口径的二十格（Y3 的行，只给 likely 在前；生产 = 其中 θ 2.75 · 任意通道 · 门不算那一格）。
    public static let allSettings: [OffSignalSettings] = settings + OffSignalSettings.secondGrid

    /// `data` 选数据口径（缺省生产口径 = WHOOP；`.appleWatch` 是车道 I T37 第二部分 (c) 的 Apple 空跑与急性注入，裁定 R-P7-I23），
    /// `settings` 选要数的格（缺省全部）。
    public init(
        traces: [ReplayScenario: UserRunTrace], data: ReplayScenario.DataVariant = .production,
        settings: [OffSignalSettings] = OffSignalTally.allSettings
    ) {
        guard let null = traces[ReplayScenario(effects: .none, data: data)],
              let acute = traces[ReplayScenario(effects: .acute, data: data)] else { return }
        // 每天的中立输入只建一次，各格共用（判定只随设置变）。
        let nullInputs = Self.inputs(trace: null)
        let acuteInputs = Self.inputs(trace: acute)
        let redPeriod = Self.redPeriod(trace: null)
        for settings in settings {
            var counts = OffSignalCounts()
            let nullGrades = Self.grades(nullInputs, settings: settings)
            for (index, day) in null.days.enumerated() {
                let grade = nullGrades[index].grade
                if day.layers.acuteCUSUM {
                    counts.cusumDays += 1
                    if grade == .possible { counts.possibleDays += 1 }
                    if grade == .likely { counts.likelyDays += 1 }
                }
                if (grade == .likely) != redPeriod[index] { counts.likelyMismatchDays += 1 }
                if let cause = nullGrades[index].cause { counts.causes[cause, default: 0] += 1 }
                if let sustained = day.productionTier {
                    counts.tierDays += 1
                    let shown = ReadinessPolicy.displayTier(sustained: sustained, confidence: nil, offSignal: grade).tier
                    if shown != ReadinessPolicy.displayTier(sustained: sustained, confidence: nil, offSignal: .none).tier {
                        counts.displayChangedDays += 1
                    }
                }
            }
            let acuteGrades = Self.grades(acuteInputs, settings: settings)
            func hit(_ nights: ClosedRange<Int>) -> Bool {
                acute.days.indices.contains { nights.contains(acute.days[$0].night) && acuteGrades[$0].grade != .none }
            }
            for effect in acute.effects {
                guard case .acute(let cluster) = effect else { continue }
                if cluster.kind == .infection {
                    counts.infectionClusters += 1
                    if hit(cluster.startNight...(cluster.startNight + 1)) { counts.infectionEarlyHits += 1 }
                    if hit(EffectEvaluator.window(of: effect)) { counts.infectionHits += 1 }
                } else {
                    counts.vaccineClusters += 1
                    if hit(EffectEvaluator.window(of: effect)) { counts.vaccineHits += 1 }
                }
            }
            points[settings] = counts
        }
    }

    public static func + (lhs: OffSignalTally, rhs: OffSignalTally) -> OffSignalTally {
        var sum = lhs
        for (settings, counts) in rhs.points { sum.points[settings] = (lhs.points[settings] ?? OffSignalCounts()) + counts }
        return sum
    }

    /// 每天的判定，与生产同一个纯函数（`OffSignalGrader`）：撤销按引擎在那一天的事后改标（`DayTrace.relabelsChanged` 复原的时间线，
    /// 与结算时读引擎此刻的改标同一口径）。
    static func grades(trace: UserRunTrace, settings: OffSignalSettings) -> [OffSignalGrader.Result] {
        grades(inputs(trace: trace), settings: settings)
    }

    /// 每天的判定输入（当夜与之前 6 天，按那一天此刻的撤销）。
    static func inputs(trace: UserRunTrace) -> [(tonight: OffSignalNight, history: [OffSignalNight])] {
        var relabels: [Int: ContextLabel] = [:]
        return trace.days.indices.map { index in
            let day = trace.days[index]
            if let changed = day.relabelsChanged { relabels = changed }
            let revised = Set(relabels.filter { $0.value == .transientImmune }.keys)
            let history = trace.days[max(0, index - (OffSignalGrader.redPeriodDays - 1))..<index].map { night($0, revised: revised) }
            return (night(day, revised: revised), history)
        }
    }

    static func grades(
        _ inputs: [(tonight: OffSignalNight, history: [OffSignalNight])], settings: OffSignalSettings
    ) -> [OffSignalGrader.Result] {
        inputs.map { OffSignalGrader.grade(tonight: $0.tonight, history: $0.history, settings: settings) }
    }

    /// 每天是否在红事件期（独立地按定义算一遍，对拍 likely）。
    static func redPeriod(trace: UserRunTrace) -> [Bool] {
        var relabels: [Int: ContextLabel] = [:]
        return trace.days.indices.map { index -> Bool in
            if let changed = trace.days[index].relabelsChanged { relabels = changed }
            let start = max(0, index - (OffSignalGrader.redPeriodDays - 1))
            return trace.days[start...index].contains { $0.cusumIsRed && relabels[$0.row] != .transientImmune }
        }
    }

    /// 一天的轨迹 → 判定的中立输入（z 取引擎当夜的基线 z，缺的通道不放）。
    static func night(_ day: DayTrace, revised: Set<Int>) -> OffSignalNight {
        var z: [AcuteChannel: Double] = [:]
        z[.sleepRHR] = day.rhrZ
        z[.respiratoryRate] = day.respiratoryZ
        z[.skinTemp] = day.skinTempZ
        z[.lnRMSSD] = day.lnRMSSDZ
        return OffSignalNight(
            dayIndex: day.row, baselineZ: z, acuteIsYellow: day.isYellow, cusumIsRed: day.cusumIsRed,
            cusumGateWithheld: day.cusumGateWithheld, isHotNight: day.acute == .hotNight, labels: day.labels,
            redRevoked: revised.contains(day.row)
        )
    }
}
