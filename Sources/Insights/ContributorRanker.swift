import Foundation
import VitalsCore

/// 准备度的贡献因素（计划 Task 20，裁定 R-P7-29）：按偏离排、只收与显示档同方向的、至多三条，没有就说「没有明显原因」。纯函数、确定性。
///
/// - 显示档低于 Steady（Care、Recover）收往休息推的，Go 收往出发推的；测到的只收 |偏离| ≥ 1（`minimumContributorDeviation`），
///   按 |偏离| 降序、并列按 `ContributorSignal` 的声明顺序。
/// - 记下的与标签排在测到的之后、至多 1 条（按 `ContributorSignal` 的声明顺序取第一条），总数 ≤ 3；它们都是往休息推的
///  （饮酒、身体不适、出行……），所以只在显示档低于 Steady 时出现。
/// - Steady：不作解释（`driver` 恒 `.noClearDriver`）；|偏离| ≥ 1.5（`notableSteadyDeviation`）的测到信号给一条「值得注意」，
///   两个方向都算、取 |偏离| 最大的那一条。
/// - 有贡献因素（非 Steady）→ `.contributors`；否则 `.noClearDriver`。
public enum ContributorRanker {

    public static func rank(displayTier: StatusTier, inputs: ReadinessInputs) -> (contributors: [Contributor], driver: DriverVerdict) {
        typealias R = InsightsConstants.Readiness
        let order = Dictionary(uniqueKeysWithValues: ContributorSignal.allCases.enumerated().map { ($1, $0) })
        let scored = inputs.measured.compactMap { signal -> (measured: ReadinessInputs.Measured, deviation: Double, direction: Direction)? in
            guard let deviation = signal.deviation, let direction = signal.direction else { return nil }
            return (measured: signal, deviation: deviation, direction: direction)
        }
        .sorted { lhs, rhs in
            if abs(lhs.deviation) != abs(rhs.deviation) { return abs(lhs.deviation) > abs(rhs.deviation) }
            return (order[lhs.measured.signal] ?? 0) < (order[rhs.measured.signal] ?? 0)
        }

        if displayTier == .steady {
            let notable = scored.first { abs($0.deviation) >= R.notableSteadyDeviation }
            return (contributors: notable.map { [contributor($0.measured, deviation: $0.deviation, direction: $0.direction)] } ?? [],
                    driver: .noClearDriver)
        }

        let target: Direction = displayTier == .go ? .towardGo : .towardRest
        var contributors = scored
            .filter { $0.direction == target && abs($0.deviation) >= R.minimumContributorDeviation }
            .prefix(R.maximumContributors)
            .map { contributor($0.measured, deviation: $0.deviation, direction: $0.direction) }
        if target == .towardRest, contributors.count < R.maximumContributors,
           let first = inputs.logged.sorted(by: { (order[$0] ?? 0) < (order[$1] ?? 0) }).first {
            contributors.append(Contributor(
                signal: first, evidence: evidence(of: first), direction: .towardRest, deviation: nil, value: nil, range: nil, unit: nil
            ))
        }
        return (contributors: contributors, driver: contributors.isEmpty ? .noClearDriver : .contributors)
    }

    /// 带位置：(7 日 ln 均值 − 带中心) / 半宽，裁到 ±`bandPositionLimit`（计划第 4.2 节）。缺一样或半宽为 0 为 nil。
    public static func bandPosition(rolling7: Double?, band: ClosedRange<Double>?) -> Double? {
        guard let rolling7, let band else { return nil }
        let half = (band.upperBound - band.lowerBound) / 2
        guard half > 0, rolling7.isFinite else { return nil }
        let limit = InsightsConstants.Readiness.bandPositionLimit
        return min(max((rolling7 - (band.lowerBound + band.upperBound) / 2) / half, -limit), limit)
    }

    /// 档位变化：今天的显示档连同之前同档的可评估日一起算持续日数；再往前那一档不同 → 从它变来。之前全是同一档或没有之前 → nil。
    public static func tierChange(today: StatusTier, previous: [StatusTier]) -> TierChange? {
        var held = 1
        for tier in previous.reversed() {
            guard tier == today else { return TierChange(from: tier, to: today, evaluableDaysHeld: held) }
            held += 1
        }
        return nil
    }

    /// 记下的还是标签。
    static func evidence(of signal: ContributorSignal) -> EvidenceKind {
        switch signal {
        case .travel, .altitude, .clockShift: .label
        case .feelCheckIn, .feelingUnwellTag, .loggedAlcohol, .loggedLateCaffeine: .logged
        case .hrvWeek, .sleepingHeartRate, .sleepVersusNeed, .bedtime, .priorDayLoad, .respiratoryRate, .skinTemperature: .measured
        }
    }

    private static func contributor(_ measured: ReadinessInputs.Measured, deviation: Double, direction: Direction) -> Contributor {
        Contributor(
            signal: measured.signal, evidence: .measured, direction: direction, deviation: deviation,
            value: measured.displayValue ?? measured.value, range: measured.displayRange ?? measured.range, unit: measured.unit
        )
    }
}
