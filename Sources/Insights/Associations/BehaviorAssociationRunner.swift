import Foundation
import ModelEngine
import VitalsCore

/// 行为关联（B6；计划 Task 25，裁定 R-P7-31）。纯函数、确定性。
///
/// - **窗**：截至 `asOf` 的近 120 天（行为日）。
/// - **模型**：每个（行为，结局）对，在「行为与结局都知道、负荷也知道」的日子上 OLS：结局 ~ 1 + 行为 + 休息日 + z(负荷)；Newey–West（滞后 7，
///   按日历、空日计间隔，`DailyNeweyWest`）；t 分布、自由度 n − q。负荷 = 这一天的负荷（次夜的「前一白天负荷」）；「训练特别重」本身就是
///   这一天的负荷过线，它的回归改调前一天的负荷（否则把效应调掉，裁定 R-P7-E32）。窗里全是休息日或全是工作日时不放休息日列、负荷全相同时
///   不放负荷列（q 随之变小，自由度照 n − q）。
/// - **可评估**：两态各 ≥ 5 天、总 ≥ 30 天；次晨感觉要窗里 ≥ 20 个有打卡的早上；回归解不出（共线、非有限）不评。
/// - **多重比较**：这一次运行里全部可评估的对一起 Benjamini–Hochberg（`BenjaminiHochberg`）。
/// - **报出**：q ≤ `reportQ` 且 |效应| ≥ 实际意义门；q ≤ 0.05 为 clear，≤ 0.10 为 suggestive（`associations`）。计划的报出门是 0.10，
///   回放 AA 表不达标，按预注册的唯一备选采纳 0.05（裁定 R-P7-E34），所以报出的都是 clear。标签恒为「关联，未证实」。
/// - **共现**：两个行为在都知道的日子上 φ > 0.5 → 互相列在 `coOccursWith`（句子说「常一起出现，分不开」）。
/// - **钩子**：clear 的关联附 `SelfExperimentProposal`（`SelfExperimentPlanner`）。
public enum BehaviorAssociationRunner {

    /// 一对的统计（模型单位：HRV 为 ln、睡眠 RHR 为 bpm、睡眠时长为分钟、感觉为分）。
    public struct Evaluation: Sendable, Equatable {
        public let behavior: String
        public let outcome: AssociationOutcome
        public let daysWith: Int
        public let daysWithout: Int
        public let effect: Double
        public let standardError: Double
        public let interval95: ClosedRange<Double>
        public let pValue: Double
        public let qValue: Double
        public let residualSD: Double
    }

    /// 窗里的日子（按日升序）。
    public static func window(_ days: [BehaviorDay], asOf: LocalDay) -> [BehaviorDay] {
        let start = asOf.adding(days: -(InsightsConstants.Associations.windowDays - 1))
        return days.filter { $0.day >= start && $0.day <= asOf }.sorted { $0.day < $1.day }
    }

    /// 全部可评估的对（按 `behaviors` 的顺序、再按结局的声明顺序），q 已按这一批一起算。
    public static func evaluate(days: [BehaviorDay], asOf: LocalDay, behaviors: [String]) -> [Evaluation] {
        let window = window(days, asOf: asOf)
        let feelDays = window.filter { $0.outcomes[.nextMorningFeel] != nil }.count
        var raw: [(behavior: String, outcome: AssociationOutcome, with: Int, without: Int, fit: (effect: Double, se: Double, df: Int, sd: Double))] = []
        for behavior in behaviors {
            for outcome in AssociationOutcome.allCases {
                if outcome == .nextMorningFeel, feelDays < InsightsConstants.Associations.feelMinimumCheckIns { continue }
                if let result = evaluatePair(window, behavior: behavior, outcome: outcome) { raw.append(result) }
            }
        }
        let pValues = raw.map { 2 * DeterministicStats.studentTCDF(-abs($0.fit.effect / $0.fit.se), df: Double($0.fit.df)) }
        let qValues = BenjaminiHochberg.qValues(pValues)
        return raw.indices.map { index in
            let item = raw[index]
            let quantile = DeterministicStats.studentTQuantile(0.5 + InsightsConstants.Associations.intervalLevel / 2, df: Double(item.fit.df))
            let half = quantile * item.fit.se
            return Evaluation(
                behavior: item.behavior, outcome: item.outcome, daysWith: item.with, daysWithout: item.without, effect: item.fit.effect,
                standardError: item.fit.se, interval95: (item.fit.effect - half)...(item.fit.effect + half), pValue: pValues[index],
                qValue: qValues[index], residualSD: item.fit.sd
            )
        }
    }

    /// q 对应的强度：≤ 0.05 clear、≤ 0.10 suggestive、其余不报（nil）。
    public static func strength(q: Double) -> AssociationStrength? {
        if q <= InsightsConstants.Associations.clearQ { return .clear }
        return q <= InsightsConstants.Associations.suggestiveQ ? .suggestive : nil
    }

    /// 这一对报不报（`q` 门：生产 `reportQ` = 0.05；回放实验室另算计划原设定的 0.10 作对照）。
    public static func isReported(_ evaluation: Evaluation, q: Double = InsightsConstants.Associations.reportQ) -> Bool {
        evaluation.qValue <= q && abs(evaluation.effect) >= InsightsConstants.Associations.practicalGate(evaluation.outcome)
    }

    /// 报出的关联（生产：`BehaviorKey` 的九个行为）：按行为、再按结局的声明顺序。效应与区间换成展示单位（HRV 为百分比 100·(e^x − 1)、
    /// 睡眠 RHR 为 bpm、睡眠时长为小时、感觉为分）；clear 的附自我实验提议（从 `asOf` 的次日排起，`seed` = 引擎种子）。
    public static func associations(days: [BehaviorDay], asOf: LocalDay, seed: UInt64) -> [BehaviorAssociation] {
        let behaviors = BehaviorKey.allCases.map(\.rawValue)
        let window = window(days, asOf: asOf)
        return evaluate(days: days, asOf: asOf, behaviors: behaviors).compactMap { evaluation -> BehaviorAssociation? in
            guard isReported(evaluation), let behavior = BehaviorKey(rawValue: evaluation.behavior),
                  let strength = strength(q: evaluation.qValue) else { return nil }
            let (effect, interval, unit) = display(evaluation)
            let partners = BehaviorKey.allCases.filter { other in
                other != behavior && (phi(window, behavior.rawValue, other.rawValue) ?? 0) > InsightsConstants.Associations.coOccurrencePhi
            }
            let proposal = strength == .clear
                ? SelfExperimentPlanner.proposal(
                    behavior: behavior, outcome: evaluation.outcome, effect: evaluation.effect, residualSD: evaluation.residualSD,
                    startDay: asOf.adding(days: 1), seed: seed
                )
                : nil
            return BehaviorAssociation(
                behavior: behavior, outcome: evaluation.outcome, daysWith: evaluation.daysWith, daysWithout: evaluation.daysWithout,
                effect: effect, interval95: interval, unit: unit, qValue: evaluation.qValue, strength: strength, coOccursWith: partners,
                proposal: proposal
            )
        }
    }

    /// 两个行为在都知道的日子上的 φ 系数；某一边全是或全不是时 nil。
    public static func phi(_ days: [BehaviorDay], _ first: String, _ second: String) -> Double? {
        var n11 = 0.0, n10 = 0.0, n01 = 0.0, n00 = 0.0
        for day in days {
            guard let a = day.behaviors[first], let b = day.behaviors[second] else { continue }
            switch (a, b) {
            case (true, true): n11 += 1
            case (true, false): n10 += 1
            case (false, true): n01 += 1
            case (false, false): n00 += 1
            }
        }
        let denominator = ((n11 + n10) * (n01 + n00) * (n11 + n01) * (n10 + n00)).squareRoot()
        guard denominator > 0 else { return nil }
        return (n11 * n00 - n10 * n01) / denominator
    }

    // MARK: - 私有

    /// 一对的回归；不可评估为 nil。
    static func evaluatePair(
        _ window: [BehaviorDay], behavior: String, outcome: AssociationOutcome
    ) -> (behavior: String, outcome: AssociationOutcome, with: Int, without: Int, fit: (effect: Double, se: Double, df: Int, sd: Double))? {
        typealias A = InsightsConstants.Associations
        let usesDayBefore = behavior == BehaviorKey.hardTrainingDay.rawValue
        let rows = window.compactMap { day -> (day: Int, behavior: Double, y: Double, rest: Double, load: Double)? in
            guard let present = day.behaviors[behavior], let y = day.outcomes[outcome],
                  let load = usesDayBefore ? day.loadDayBefore : day.load else { return nil }
            return (day.day.dayNumber, present ? 1 : 0, y, day.isRestDay ? 1 : 0, load)
        }
        let with = rows.filter { $0.behavior == 1 }.count
        let without = rows.count - with
        guard with >= A.minimumDaysPerState, without >= A.minimumDaysPerState, rows.count >= A.minimumTotalDays else { return nil }
        let restVaries = Set(rows.map(\.rest)).count > 1
        let loads = rows.map(\.load)
        let loadMean = DeterministicStats.mean(loads) ?? 0
        let loadSD = DeterministicStats.sampleSD(loads, mean: loadMean) ?? 0
        let design = rows.map { row -> [Double] in
            var columns = [1, row.behavior]
            if restVaries { columns.append(row.rest) }
            if loadSD > 0 { columns.append((row.load - loadMean) / loadSD) }
            return columns
        }
        guard let fit = DailyNeweyWest.fit(design: design, response: rows.map(\.y), dayIndex: rows.map(\.day), lag: A.neweyWestLag) else {
            return nil
        }
        let se = fit.covariance[1][1].squareRoot()
        guard se.isFinite, se > 0, fit.coefficients[1].isFinite else { return nil }
        return (behavior, outcome, with, without, (fit.coefficients[1], se, fit.degreesOfFreedom, fit.residualSD))
    }

    /// 模型单位 → 展示单位（见 `associations`）。
    static func display(_ evaluation: Evaluation) -> (Double, ClosedRange<Double>, MetricUnit) {
        let interval = evaluation.interval95
        switch evaluation.outcome {
        case .nextNightHRV:
            let convert: (Double) -> Double = { (exp($0) - 1) * 100 }
            return (convert(evaluation.effect), convert(interval.lowerBound)...convert(interval.upperBound), .percent)
        case .nextNightSleepingHeartRate:
            return (evaluation.effect, interval, .beatsPerMinute)
        case .nextNightSleepDuration:
            return (evaluation.effect / 60, (interval.lowerBound / 60)...(interval.upperBound / 60), .hours)
        case .nextMorningFeel:
            return (evaluation.effect, interval, .checkInPoints)
        }
    }
}
