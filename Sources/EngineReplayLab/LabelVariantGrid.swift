import Foundation
import Ingestion
import ModelEngine

/// W2 表的执行（阶段 7 Task 15，执行口径见计划 T15、裁定 R-P7-H8）：每个用户在每一格下让引擎整段重跑空跑、急性注入与高原行，
/// 标签按格的 `LabelSettings` 打（身体不适用第 16.AA 表的 `UnwellTagBehavior`，按各场景自己的效应；ALTITUDE 按实时时点贴、事后补标续跑）。
/// 确定性：每个用户的结果只取决于 (种子, 序号, 配置, 格)；并行收齐后按 (种子序, 用户序) 排序再相加。
public enum LabelVariantGrid {

    public static let scenarios: [ReplayScenario] = [.null, .acute, .altitudeTrips]

    public struct Result: Sendable {
        public let configuration: ReplayConfiguration
        public let variants: [LabelVariant]
        public let tallies: [LabelVariant: LabelVariantTally]
    }

    public static func run(
        _ configuration: ReplayConfiguration, variants: [LabelVariant] = LabelVariant.all,
        progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> Result {
        let jobs = ReplayLab.jobs(for: configuration)
        struct UserResult: Sendable {
            let seedIndex: Int
            let userIndex: Int
            let tallies: [LabelVariant: LabelVariantTally]
        }
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    UserResult(
                        seedIndex: job.seedIndex, userIndex: job.userIndex,
                        tallies: evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration, variants: variants)
                    )
                }
            }
            var results: [UserResult] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        var totals: [LabelVariant: LabelVariantTally] = [:]
        for result in collected.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            for (variant, tally) in result.tallies {
                let sum = (totals[variant] ?? LabelVariantTally()) + tally
                totals[variant] = sum
            }
        }
        return Result(configuration: configuration, variants: variants, tallies: totals)
    }

    static func evaluateUser(
        seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, variants: [LabelVariant]
    ) -> [LabelVariant: LabelVariantTally] {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        let effects = Dictionary(uniqueKeysWithValues: scenarios.map { ($0, EffectSchedule.effects(for: $0, user: user)) })
        var tallies: [LabelVariant: LabelVariantTally] = [:]
        for variant in variants {
            func trace(_ scenario: ReplayScenario) -> UserRunTrace? {
                guard scenario == .null || configuration.scenarios.contains(scenario), let scenarioEffects = effects[scenario] else { return nil }
                return UserReplay.run(
                    user: user, scenario: scenario, effects: scenarioEffects, calibrationSimulations: configuration.calibrationSimulations,
                    memo: &memo, labels: variant.settings, unwellTags: UnwellTagBehavior.tags(user: user, effects: scenarioEffects)
                )
            }
            guard let null = trace(.null) else { continue }
            tallies[variant] = LabelVariantTally(user: user, nullTrace: null, acuteTrace: trace(.acute), altitudeTrace: trace(.altitudeTrips))
        }
        return tallies
    }
}
