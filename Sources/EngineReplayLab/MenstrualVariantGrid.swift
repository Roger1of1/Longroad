import Foundation
import ModelEngine

/// V 表预注册网格的执行（阶段 7 Task 12）：现行对照 + 四个候选（+ Q2 假设的四格，只报告）在调参种子上各让引擎整段重跑空跑与急性注入，
/// 按 `MenstrualVariantSelection` 选；再把全部格原样在留出种子上跑一遍确认。每格都是引擎按该格整段重跑（`UserReplay.run(menstrual:)`），
/// 不是离线重算。确定性：每个用户的结果只取决于 (种子, 序号, 配置, 格)；并行收齐后按 (种子序, 用户序) 排序再相加。
public enum MenstrualVariantGrid {

    public static let scenarios: [ReplayScenario] = [.null, .acute]

    public struct Result: Sendable {
        public let tuningConfiguration: ReplayConfiguration
        public let holdoutConfiguration: ReplayConfiguration?
        public let variants: [MenstrualVariant]
        public let tuning: [MenstrualVariant: MenstrualVariantTally]
        public let holdout: [MenstrualVariant: MenstrualVariantTally]

        /// 预注册选出的格（只在候选里选）；nil = 没有可行格。
        public var selected: MenstrualVariant? {
            guard let control = tuning[.control] else { return nil }
            return MenstrualVariantSelection.select(
                MenstrualVariant.candidates.compactMap { variant in tuning[variant].map { (variant: variant, tally: $0) } },
                control: control
            )
        }

        /// 去掉「激素避孕组 LUTEAL 精确率」一条之后的选择（只作审查材料：Q2 未获批时这条对任何候选都不可能成立，裁定 R-P7-M9）。
        public var selectedWithoutPrecision: MenstrualVariant? {
            guard let control = tuning[.control] else { return nil }
            return MenstrualVariantSelection.select(
                MenstrualVariant.candidates.compactMap { variant in tuning[variant].map { (variant: variant, tally: $0) } },
                control: control, ignoring: [.hormonalLutealPrecision]
            )
        }
    }

    public static func run(
        tuning: ReplayConfiguration, holdout: ReplayConfiguration?, variants: [MenstrualVariant],
        progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async -> Result {
        let tuningResults = await evaluate(tuning, variants: variants) { done, total in progress?("调参", done, total) }
        var holdoutResults: [MenstrualVariant: MenstrualVariantTally] = [:]
        if let holdout {
            holdoutResults = await evaluate(holdout, variants: variants) { done, total in progress?("留出", done, total) }
        }
        return Result(
            tuningConfiguration: tuning, holdoutConfiguration: holdout, variants: variants, tuning: tuningResults,
            holdout: holdoutResults
        )
    }

    private struct UserResult: Sendable {
        let seedIndex: Int
        let userIndex: Int
        let tallies: [MenstrualVariant: MenstrualVariantTally]
    }

    static func evaluate(
        _ configuration: ReplayConfiguration, variants: [MenstrualVariant], progress: (@Sendable (Int, Int) -> Void)?
    ) async -> [MenstrualVariant: MenstrualVariantTally] {
        let jobs = ReplayLab.jobs(for: configuration)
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
        var totals: [MenstrualVariant: MenstrualVariantTally] = [:]
        for result in collected.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            for (variant, tally) in result.tallies {
                totals[variant] = (totals[variant] ?? MenstrualVariantTally()) + tally
            }
        }
        return totals
    }

    /// 一个用户在每一格下的空跑与急性注入（同一个校准备忘：同一 φ 的校准直接取回，结果逐位相同）。
    /// 男性与不记经期的女性在各格下的输入相同（没有锚点），但候选格的 R0 集合与 Fourier 形式不同于现行，照样整段重跑。
    static func evaluateUser(
        seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, variants: [MenstrualVariant]
    ) -> [MenstrualVariant: MenstrualVariantTally] {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        let nullEffects = EffectSchedule.effects(for: .null, user: user)
        let acuteEffects = EffectSchedule.effects(for: .acute, user: user)
        var memo = CalibrationMemo()
        var tallies: [MenstrualVariant: MenstrualVariantTally] = [:]
        for variant in variants {
            let status = variant.reproductiveStatus(for: user)
            let nullTrace = UserReplay.run(
                user: user, scenario: .null, effects: nullEffects, calibrationSimulations: configuration.calibrationSimulations,
                memo: &memo, menstrual: variant.tuning, reproductiveStatus: status
            )
            let acuteTrace = configuration.scenarios.contains(.acute)
                ? UserReplay.run(
                    user: user, scenario: .acute, effects: acuteEffects, calibrationSimulations: configuration.calibrationSimulations,
                    memo: &memo, menstrual: variant.tuning, reproductiveStatus: status
                )
                : nil
            tallies[variant] = MenstrualVariantTally(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace)
        }
        return tallies
    }
}
