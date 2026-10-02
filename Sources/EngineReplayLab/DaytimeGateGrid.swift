import Foundation
import ModelEngine

/// X2 表的一组计数（阶段 7 Task 13，计划 T13「预注册采纳条件」，执行口径 R-P7-H10）：生产与「门 + 白天零步心率」变体各一份
/// `AcuteVariantTally`，按用户有没有白天零步心率分组；另记生产轨迹上白天辅助 z 的诊断（X 表：有效天占比、z 的分布、
/// 感染簇前 1–2 天与饮酒次日 z ≥ 2 的比例）。一个用户或一群人合计。
public struct DaytimeGateCounts: Sendable, Equatable {
    /// 键：`true` = 有白天零步心率的用户（空跑的行里至少一行有夜前白天值），`false` = 没有的用户。
    public var production: [Bool: AcuteVariantTally] = [:]
    public var variant: [Bool: AcuteVariantTally] = [:]
    /// 没有白天零步心率的用户里，变体与生产的空跑与急性注入输出不逐日相同的用户数（应为 0）。
    public var differingWithoutDaytime = 0
    /// 诊断（生产的空跑）：全部行、有夜前白天值的行、有白天 z 的行与 z 的一、二阶和。
    public var nullRows = 0
    public var rowsWithDaytime = 0
    public var zCount = 0
    public var zSum = 0.0
    public var zSquareSum = 0.0
    /// 诊断（生产的急性注入）：感染簇、其中簇首夜与前一夜的夜前白天 z 有一个 ≥ 2 的簇（前驱在白天）。
    public var infectionClusters = 0
    public var infectionEarlyDaytime = 0
    /// 诊断（生产的空跑）：饮酒夜（≥ 1 杯）的次日白天有白天 z 的、其中 z ≥ 2 的（宿醉心动过速的误触发面）。
    public var drinkNextDays = 0
    public var drinkNextDaysElevated = 0

    public init() {}

    public static func + (lhs: DaytimeGateCounts, rhs: DaytimeGateCounts) -> DaytimeGateCounts {
        var sum = lhs
        for (key, tally) in rhs.production { sum.production[key] = (lhs.production[key] ?? AcuteVariantTally()) + tally }
        for (key, tally) in rhs.variant { sum.variant[key] = (lhs.variant[key] ?? AcuteVariantTally()) + tally }
        sum.differingWithoutDaytime += rhs.differingWithoutDaytime
        sum.nullRows += rhs.nullRows
        sum.rowsWithDaytime += rhs.rowsWithDaytime
        sum.zCount += rhs.zCount
        sum.zSum += rhs.zSum
        sum.zSquareSum += rhs.zSquareSum
        sum.infectionClusters += rhs.infectionClusters
        sum.infectionEarlyDaytime += rhs.infectionEarlyDaytime
        sum.drinkNextDays += rhs.drinkNextDays
        sum.drinkNextDaysElevated += rhs.drinkNextDaysElevated
        return sum
    }

    /// 全人群（两组合计）。
    public func total(_ tallies: [Bool: AcuteVariantTally]) -> AcuteVariantTally {
        (tallies[false] ?? AcuteVariantTally()) + (tallies[true] ?? AcuteVariantTally())
    }

    public var zStandardDeviation: Double? {
        guard zCount >= 2 else { return nil }
        let mean = zSum / Double(zCount)
        let variance = (zSquareSum - Double(zCount) * mean * mean) / Double(zCount - 1)
        return variance > 0 ? variance.squareRoot() : nil
    }

    /// 白天 z 的门阈（诊断用，与门变体同一个数）。
    static let elevated = EngineParameters.AcuteScale.daytimeHeartRateGateZ

    init(user: SyntheticUser, production: (null: UserRunTrace, acute: UserRunTrace?), variant: (null: UserRunTrace, acute: UserRunTrace?)) {
        let hasDaytime = production.null.rows.contains { $0.precedingDaytimeZeroStepHR != nil }
        self.production[hasDaytime] = AcuteVariantTally(user: user, nullTrace: production.null, acuteTrace: production.acute)
        self.variant[hasDaytime] = AcuteVariantTally(user: user, nullTrace: variant.null, acuteTrace: variant.acute)
        if !hasDaytime {
            let same = production.null.days.map(\.cusumIsRed) == variant.null.days.map(\.cusumIsRed)
                && production.acute?.days.map(\.cusumIsRed) == variant.acute?.days.map(\.cusumIsRed)
            differingWithoutDaytime = same ? 0 : 1
        }
        nullRows = production.null.rows.count
        rowsWithDaytime = production.null.rows.filter { $0.precedingDaytimeZeroStepHR != nil }.count
        for z in production.null.days.compactMap(\.daytimeHeartZ) {
            zCount += 1
            zSum += z
            zSquareSum += z * z
        }
        if let acute = production.acute {
            let zByNight = Dictionary(acute.days.map { ($0.night, $0.daytimeHeartZ) }, uniquingKeysWith: { _, later in later })
            for effect in acute.effects {
                guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
                infectionClusters += 1
                let early = [cluster.startNight - 1, cluster.startNight].contains { night in
                    (zByNight[night] ?? nil).map { $0 >= Self.elevated } ?? false
                }
                if early { infectionEarlyDaytime += 1 }
            }
        }
        let nullZByNight = Dictionary(production.null.days.map { ($0.night, $0.daytimeHeartZ) }, uniquingKeysWith: { _, later in later })
        for (night, plan) in user.nights.enumerated() where plan.drinks > 0 {
            // 饮酒夜 d 的次日白天 = 夜 d + 1 的夜前白天。
            guard let z = nullZByNight[night + 1] ?? nil else { continue }
            drinkNextDays += 1
            if z >= Self.elevated { drinkNextDaysElevated += 1 }
        }
    }
}

/// X2 表的执行（阶段 7 Task 13）：每个用户在生产与门变体下各让引擎整段重跑空跑与急性注入（同一个校准备忘）。
/// 确定性：每个用户的结果只取决于 (种子, 序号, 配置)；并行收齐后按 (种子序, 用户序) 相加。
public enum DaytimeGateGrid {

    public static let scenarios: [ReplayScenario] = [.null, .acute]

    public struct Result: Sendable {
        public let configuration: ReplayConfiguration
        public let counts: DaytimeGateCounts
    }

    public static func run(_ configuration: ReplayConfiguration, progress: (@Sendable (Int, Int) -> Void)? = nil) async -> Result {
        let jobs = ReplayLab.jobs(for: configuration)
        struct UserResult: Sendable {
            let seedIndex: Int
            let userIndex: Int
            let counts: DaytimeGateCounts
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
        var total = DaytimeGateCounts()
        for result in collected.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            total = total + result.counts
        }
        return Result(configuration: configuration, counts: total)
    }

    static func evaluateUser(seed: UInt64, userIndex: Int, configuration: ReplayConfiguration) -> DaytimeGateCounts {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        let nullEffects = EffectSchedule.effects(for: .null, user: user)
        let acuteEffects = EffectSchedule.effects(for: .acute, user: user)
        var memo = CalibrationMemo()
        func traces(_ tuning: AcuteTuning) -> (null: UserRunTrace, acute: UserRunTrace?) {
            let null = UserReplay.run(
                user: user, scenario: .null, effects: nullEffects, calibrationSimulations: configuration.calibrationSimulations,
                memo: &memo, tuning: tuning
            )
            let acute = configuration.scenarios.contains(.acute)
                ? UserReplay.run(
                    user: user, scenario: .acute, effects: acuteEffects, calibrationSimulations: configuration.calibrationSimulations,
                    memo: &memo, tuning: tuning
                )
                : nil
            return (null, acute)
        }
        return DaytimeGateCounts(user: user, production: traces(.production), variant: traces(.daytimeHeartRateGateVariant))
    }
}

/// T13 的采纳判定（计划 T13「预注册采纳条件」，执行口径 R-P7-H10），按未取整的点估计比（R-P7-C5）。
public enum DaytimeGateSelection {

    public static let detectionGain = 0.02
    public static let pushBudget = 6.0

    public static func redBudget(isHoldout: Bool) -> Double { isHoldout ? 3.15 : 3.00 }

    /// 三条约束与「没有白天心率的用户逐日相同」（全人群口径）。
    public static func checks(_ counts: DaytimeGateCounts, isHoldout: Bool) -> [(title: String, passed: Bool)] {
        let production = counts.total(counts.production)
        let variant = counts.total(counts.variant)
        let gain: Bool = {
            guard let mine = variant.infections.rate, let reference = production.infections.rate else { return false }
            return mine >= reference + detectionGain
        }()
        let red = variant.redEventRate.map { $0 <= redBudget(isHoldout: isHoldout) } ?? false
        let pushes = variant.pushRate.map { $0 <= pushBudget } ?? false
        return [
            ("感染检出 ≥ 生产 + 2 个百分点", gain),
            ("红色 ≤ \(isHoldout ? "3.15" : "3.00") / 激活人年", red),
            ("推送 ≤ 6.0 / 人年", pushes),
            ("没有白天零步心率的用户与生产逐日相同", counts.differingWithoutDaytime == 0),
        ]
    }

    public static func passes(_ counts: DaytimeGateCounts, isHoldout: Bool) -> Bool {
        checks(counts, isHoldout: isHoldout).allSatisfy(\.passed)
    }
}
