import Foundation
import ModelEngine

/// 第 34 节的计数（阶段 7 Task 18，执行口径见计划 T18、裁定 R-P7-H11）：一个用户或一群人在生产引擎上的心肺通道表（`CardioTally`，
/// 模型部分与引擎部分）与空跑的长期层合计、推送（`LongTermInferenceCounts` 同一算法）。可相加。
public struct CardioCounts: Sendable, Equatable {
    public var cardio = CardioTally()
    public var longTerm = LongTermInferenceCounts()

    public init() {}

    public static func + (lhs: CardioCounts, rhs: CardioCounts) -> CardioCounts {
        var sum = lhs
        sum.cardio = lhs.cardio + rhs.cardio
        sum.longTerm = lhs.longTerm + rhs.longTerm
        return sum
    }
}

/// 第 34 节的执行：每个用户在生产引擎上跑空跑与慢变化（大幅度）。确定性：每个用户的结果只取决于 (种子, 序号, 配置)；并行收齐后按
/// (种子序, 用户序) 相加。
public enum CardioGrid {

    public static let scenarios: [ReplayScenario] = [.null, .slow(.large)]

    public struct Result: Sendable {
        public let configuration: ReplayConfiguration
        public let counts: CardioCounts
    }

    public static func run(_ configuration: ReplayConfiguration, progress: (@Sendable (Int, Int) -> Void)? = nil) async -> Result {
        let jobs = ReplayLab.jobs(for: configuration)
        struct UserResult: Sendable {
            let seedIndex: Int
            let userIndex: Int
            let counts: CardioCounts
        }
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    UserResult(
                        seedIndex: job.seedIndex, userIndex: job.userIndex,
                        counts: evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration)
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
        var total = CardioCounts()
        for result in collected.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            total = total + result.counts
        }
        return Result(configuration: configuration, counts: total)
    }

    static func evaluateUser(seed: UInt64, userIndex: Int, configuration: ReplayConfiguration) -> CardioCounts {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var traces: [ReplayScenario: UserRunTrace] = [:]
        for scenario in scenarios where scenario == .null || configuration.scenarios.contains(scenario) {
            traces[scenario] = UserReplay.run(
                user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
        }
        var counts = CardioCounts()
        counts.cardio = CardioTally(
            user: user, largeSlowEffects: traces[.slow(.large)]?.effects, nullTrace: traces[.null], slowTrace: traces[.slow(.large)]
        )
        counts.longTerm = LongTermInferenceCounts(user: user, traces: traces.filter { $0.key == .null })
        return counts
    }
}

/// T18 的判定（计划 T18「执行口径」，裁定 R-P7-H11），按未取整的点估计（R-P7-C5）。
public enum CardioSelection {

    public static let longTermBudget = 2.0
    public static let pushBudget = 6.0

    /// 一个通道这组种子上的三条：本通道空跑发现、长期层合计、推送。
    public static func checks(_ counts: CardioCounts, key: FeatureKey) -> [(title: String, passed: Bool)] {
        let rate = key == .walkingHeartRate ? counts.cardio.walkingNullRate : counts.cardio.recoveryNullRate
        return [
            ("本通道空跑发现 ≤ \(CardioTally.nullFindingBudget) / 人年", rate.map { $0 <= CardioTally.nullFindingBudget } ?? false),
            ("长期层合计 ≤ 2 / 激活人年", counts.longTerm.longTermRate.map { $0 <= longTermBudget } ?? false),
            ("推送 ≤ 6.0 / 人年", counts.longTerm.pushRate.map { $0 <= pushBudget } ?? false),
        ]
    }

    public static func passes(_ counts: CardioCounts, key: FeatureKey) -> Bool {
        checks(counts, key: key).allSatisfy(\.passed)
    }
}
