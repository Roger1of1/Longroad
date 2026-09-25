import Foundation
import ModelEngine

/// A3 预注册网格的执行（阶段 7 Task 10，AE 表）：在调参种子上按阶段跑、按 `AcuteVariantSelection` 逐阶段选赢家；
/// 再把调参种子上跑过的**全部**格原样在留出种子上跑一遍（只确认、不选）。每格让引擎在空跑与急性注入上整段重跑
///（`UserReplay.run(tuning:)`），不是离线重算。
///
/// 同一个 `AcuteTuning` 只跑一次：阶段 2 的「φ 拼接 + 单位方差」就是阶段 1 的赢家、阶段 3 的「全关」就是阶段 2 的赢家，结果按设置复用。
/// 确定性：每个用户的结果只取决于 (种子, 序号, 配置, 设置)；并行收齐后按 (种子序, 用户序) 排序再相加（浮点累加顺序固定）。
public enum AcuteVariantGrid {

    /// 网格用到的场景：生产口径空跑（误报、推送、诊断）与急性注入（感染与疫苗检出）。
    public static let scenarios: [ReplayScenario] = [.null, .acute]

    /// 一次网格的全部结果。
    public struct Result: Sendable, Equatable {
        public let tuningConfiguration: ReplayConfiguration
        public let holdoutConfiguration: ReplayConfiguration?
        /// 按阶段排好的全部格（含现行 = 阶段 0）。
        public let variants: [AcuteVariant]
        public let tuning: [AcuteTuning: AcuteVariantTally]
        public let holdout: [AcuteTuning: AcuteVariantTally]
        /// 各阶段的赢家（1…3）；没有满足约束的阶段不在字典里，其后的阶段也不跑。
        public let winners: [Int: AcuteVariant]

        /// 调参种子上现行的误报周报率（阶段 1、2 的推送近似用）。
        public var legacyFindingWeekRate: Double? {
            tuning[.legacy]?.findingWeekRate
        }

        /// 预注册选出的组合（阶段 3 的赢家）；任一阶段没有赢家为 nil。
        public var selected: AcuteVariant? {
            winners[3]
        }
    }

    /// 并行跑（命令行）。`progress`：(阶段标签, 已完成用户, 总用户)。
    public static func run(
        tuning: ReplayConfiguration, holdout: ReplayConfiguration?,
        progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async -> Result {
        await run(tuning: tuning, holdout: holdout) { label, configuration, tunings in
            await evaluate(configuration, tunings: tunings) { done, total in progress?(label, done, total) }
        }
    }

    /// 阶段推进的骨架（并行版）。
    private static func run(
        tuning: ReplayConfiguration, holdout: ReplayConfiguration?,
        evaluate: (String, ReplayConfiguration, [AcuteTuning]) async -> [AcuteTuning: AcuteVariantTally]
    ) async -> Result {
        var variants: [AcuteVariant] = [.legacy]
        var results: [AcuteTuning: AcuteVariantTally] = [:]
        var winners: [Int: AcuteVariant] = [:]
        var stageCells = AcuteVariant.stage1()
        results.merge(
            await evaluate("调参·阶段 1", tuning, [AcuteTuning.legacy] + stageCells.map(\.tuning)), uniquingKeysWith: { a, _ in a }
        )
        for stage in 1...3 {
            variants += stageCells
            guard let winner = stageWinner(stageCells, results: results) else { break }
            winners[stage] = winner
            guard stage < 3 else { break }
            stageCells = stage == 1 ? AcuteVariant.stage2(winner: winner.tuning) : AcuteVariant.stage3(winner: winner.tuning)
            let fresh = stageCells.map(\.tuning).filter { results[$0] == nil }
            results.merge(await evaluate("调参·阶段 \(stage + 1)", tuning, fresh), uniquingKeysWith: { a, _ in a })
        }
        var holdoutResults: [AcuteTuning: AcuteVariantTally] = [:]
        if let holdout {
            holdoutResults = await evaluate("留出", holdout, uniqueTunings(variants))
        }
        return Result(
            tuningConfiguration: tuning, holdoutConfiguration: holdout, variants: variants, tuning: results,
            holdout: holdoutResults, winners: winners
        )
    }

    static func stageWinner(_ cells: [AcuteVariant], results: [AcuteTuning: AcuteVariantTally]) -> AcuteVariant? {
        AcuteVariantSelection.winner(
            cells.compactMap { variant in results[variant.tuning].map { (variant: variant, tally: $0) } },
            legacyFindingWeekRate: results[.legacy]?.findingWeekRate
        )
    }

    /// 去重、保持首次出现的顺序。
    static func uniqueTunings(_ variants: [AcuteVariant]) -> [AcuteTuning] {
        var seen: Set<AcuteTuning> = []
        return variants.map(\.tuning).filter { seen.insert($0).inserted }
    }

    // MARK: - 逐用户

    private struct UserResult: Sendable {
        let seedIndex: Int
        let userIndex: Int
        let tallies: [AcuteTuning: AcuteVariantTally]
    }

    private static func evaluate(
        _ configuration: ReplayConfiguration, tunings: [AcuteTuning], progress: (@Sendable (Int, Int) -> Void)?
    ) async -> [AcuteTuning: AcuteVariantTally] {
        guard !tunings.isEmpty else { return [:] }
        let jobs = ReplayLab.jobs(for: configuration)
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    UserResult(
                        seedIndex: job.seedIndex, userIndex: job.userIndex,
                        tallies: evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration, tunings: tunings)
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
        return sum(collected)
    }

    /// 按 (种子序, 用户序) 排序后逐格相加（浮点累加顺序固定）。
    private static func sum(_ results: [UserResult]) -> [AcuteTuning: AcuteVariantTally] {
        var totals: [AcuteTuning: AcuteVariantTally] = [:]
        for result in results.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            for (tuning, tally) in result.tallies {
                totals[tuning] = (totals[tuning] ?? AcuteVariantTally()) + tally
            }
        }
        return totals
    }

    /// 一个用户在每个设置下的空跑与急性注入（同一个校准备忘：同一 φ 与 σ 的校准直接取回，结果逐位相同）。
    static func evaluateUser(
        seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, tunings: [AcuteTuning]
    ) -> [AcuteTuning: AcuteVariantTally] {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        let nullEffects = EffectSchedule.effects(for: .null, user: user)
        let acuteEffects = EffectSchedule.effects(for: .acute, user: user)
        var memo = CalibrationMemo()
        var tallies: [AcuteTuning: AcuteVariantTally] = [:]
        for tuning in tunings {
            let nullTrace = UserReplay.run(
                user: user, scenario: .null, effects: nullEffects, calibrationSimulations: configuration.calibrationSimulations,
                memo: &memo, tuning: tuning
            )
            let acuteTrace = configuration.scenarios.contains(.acute)
                ? UserReplay.run(
                    user: user, scenario: .acute, effects: acuteEffects,
                    calibrationSimulations: configuration.calibrationSimulations, memo: &memo, tuning: tuning
                )
                : nil
            tallies[tuning] = AcuteVariantTally(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace)
        }
        return tallies
    }
}
