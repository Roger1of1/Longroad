import Foundation
import ModelEngine

/// T12 第二次预注册的网格（裁定 R-P7-M13，计划 Task 12「第二次预注册」）：现行对照 V0 + 四个候选 Q1–Q4 × 两档记录比例
///（`MenstrualVariant.healthRecordShares`），在选择种子上选（`MenstrualRecordsSelection`）、确认种子上确认。每格都是引擎按该格整段重跑
///（`UserReplay.run(menstrual:reproductiveStatus:)`）。V0 读不到生殖区间，两档下引擎输出相同：每人只跑一次，按两档各记一份
///（激素避孕者按那一档「记没记避孕方式」分组，`MenstrualVariantTally.hormonalByLogging`）。
/// 确定性：每个用户的结果只取决于 (种子, 序号, 配置, 格, 档)；并行收齐后按 (种子序, 用户序) 排序再相加。
public enum MenstrualRecordsGrid {

    public static let scenarios: [ReplayScenario] = [.null, .acute]

    /// 每人整段重跑几格（V0 一次 + 每档四个候选）；每格含空跑与急性注入两次回放。
    public static var runsPerUser: Int { 1 + MenstrualHandling.allCases.count * MenstrualVariant.healthRecordShares.count }

    /// 一档记录比例下的全部格（V0 + 该档的 Q1–Q4）。
    public typealias Cells = [MenstrualVariant: MenstrualVariantTally]

    public struct Result: Sendable {
        public let selectionConfiguration: ReplayConfiguration
        public let confirmationConfiguration: ReplayConfiguration?
        /// 键 = 记录比例。
        public let selection: [Double: Cells]
        public let confirmation: [Double: Cells]

        /// 预注册选出的处理（只在 Q1–Q4 里选）；nil = 没有可行格（不采纳）。
        public var selected: MenstrualHandling? { MenstrualRecordsSelection.select(selection) }
    }

    public static func run(
        selection: ReplayConfiguration, confirmation: ReplayConfiguration?,
        progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async -> Result {
        let selected = await evaluate(selection) { done, total in progress?("选择", done, total) }
        var confirmed: [Double: Cells] = [:]
        if let confirmation {
            confirmed = await evaluate(confirmation) { done, total in progress?("确认", done, total) }
        }
        return Result(
            selectionConfiguration: selection, confirmationConfiguration: confirmation, selection: selected, confirmation: confirmed
        )
    }

    private struct UserResult: Sendable {
        let seedIndex: Int
        let userIndex: Int
        let cells: [Double: Cells]
    }

    static func evaluate(_ configuration: ReplayConfiguration, progress: (@Sendable (Int, Int) -> Void)?) async -> [Double: Cells] {
        let jobs = ReplayLab.jobs(for: configuration)
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    UserResult(
                        seedIndex: job.seedIndex, userIndex: job.userIndex,
                        cells: evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration)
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
        var totals: [Double: Cells] = [:]
        for result in collected.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            for (share, cells) in result.cells {
                for (variant, tally) in cells {
                    let sum = (totals[share]?[variant] ?? MenstrualVariantTally()) + tally
                    totals[share, default: [:]][variant] = sum
                }
            }
        }
        return totals
    }

    /// 一个用户：V0 跑一次、按两档各记一份；每档的 Q1–Q4 各跑一次（同一个校准备忘：同一 φ 的校准直接取回，结果逐位相同）。
    static func evaluateUser(seed: UInt64, userIndex: Int, configuration: ReplayConfiguration) -> [Double: Cells] {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        let nullEffects = EffectSchedule.effects(for: .null, user: user)
        let acuteEffects = EffectSchedule.effects(for: .acute, user: user)
        var memo = CalibrationMemo()

        func traces(_ variant: MenstrualVariant) -> (null: UserRunTrace, acute: UserRunTrace?) {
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
            return (nullTrace, acuteTrace)
        }

        var result: [Double: Cells] = [:]
        let control = traces(.control)
        for share in MenstrualVariant.healthRecordShares {
            let logged = MenstrualVariant.loggedContraception(user, share: share)
            var cells: Cells = [:]
            cells[.control] = MenstrualVariantTally(
                user: user, nullTrace: control.null, acuteTrace: control.acute, contraceptionLogged: logged
            )
            for variant in MenstrualVariant.healthRecordCandidates(share: share) {
                let run = traces(variant)
                cells[variant] = MenstrualVariantTally(user: user, nullTrace: run.null, acuteTrace: run.acute, contraceptionLogged: logged)
            }
            result[share] = cells
        }
        return result
    }
}
