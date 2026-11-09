import Foundation
import Insights
import ModelEngine
import VitalsCore

/// AA 表的检验部分（阶段 7 Task 25，裁定 R-P7-31、R-P7-E34；真值部分是 T2 的 `BehaviorTruthTally`）：生产口径空跑里，**生产的**
/// `BehaviorAssociationRunner` 在实验室的行为真值上报出了什么。可相加。
///
/// - **行为日**：次夜 n 的前一个白天（日 = 夜 n 的锚点日）。行为：零效应的掷币（`coinFlip`，每天都「登记」）、登记的饮酒与晚间咖啡因（用 journal
///   的人每天都答——没登记的饮酒夜答「否」，照实稀释；不用 journal 的人不知道）、晚锻炼、有训练的白天、前一夜睡不到 6 小时、次夜 LATE。
///   结局：引擎当夜的 ln rMSSD 与睡眠 RHR 的 d_t、睡眠时长（分钟）、次晨打卡。协变量：休息日（周六日）、白天负荷（行的 strain）。
/// - **运行**：每个用户每 120 个行为日一次（不重叠的窗），与生产一周一次的回看同一个窗长；BH 在每次运行的全部可评估对上（生产的 m 是 9 个行为，
///   这里 7 个，含掷币）。
/// - **预注册**（计划 Task 25）：掷币被报出（任一结局，q ≤ 0.10 且过实际意义门）的运行 ≤ 10%；用 journal、窗里登记饮酒 ≥ 10 天的运行里，
///   登记饮酒 → 次夜 HRV 报出（且方向为低）≥ 50%，效应估计相对真值的中位偏差 < 30%。不达标 → q 改 0.05 再评一次（唯一备选），
///   仍不达标只记录、不进周报建议。结果：0.10 下掷币不达标，0.05 下全部达标，生产采纳 0.05（裁定 R-P7-E34）；两列照算。真值 = 这次回归用到的日子里，饮酒对 ln rMSSD 的真实贡献（当夜 −0.065·drinks^0.85，前夜的 1/4）在
///   「是」与「否」两组的均值之差（登记不全照样稀释到真值里，偏差只量估计器本身）。
public struct AssociationTally: Sendable, Equatable {
    public var users = 0
    public var nights = 0
    public var runs = 0
    public var evaluatedPairs = 0
    /// 有至少一对掷币可评估的运行，与其中掷币被报出的（`Planned` = 计划原设定的 q ≤ 0.10；另一个 = 生产采纳的 q ≤ 0.05）。
    public var coinRuns = 0
    public var coinReportedPlanned = 0
    public var coinReported = 0
    /// 饮酒可评估的运行（用 journal、窗里登记饮酒 ≥ 10 天、这一对可评估），与其中报出且方向为低的（两个 q 门）。
    public var alcoholRuns = 0
    public var alcoholDetectedPlanned = 0
    public var alcoholDetected = 0
    /// 饮酒可评估的运行里，（估计 − 真值）/ |真值|。
    public var alcoholRelativeErrors: [Double] = []
    /// 全部报出的对（两个 q 门）。
    public var reportedPlanned = 0
    public var reported = 0
    /// Reported pairs (production q) by behaviour id, and the behaviour days on which "slept under 6 hours" was evaluable and
    /// true (the TS-6 realism tables, metric (j); no existing table reads them).
    public var reportedByBehavior: [String: Int] = [:]
    public var shortSleepEvaluableDays = 0
    public var shortSleepDays = 0

    public init() {}

    /// 零效应行为的 id（不在 `BehaviorKey` 里：只在实验室用）。
    public static let coinFlipID = "coinFlip"
    /// 实验室评估的行为（有真值的）。
    public static let behaviorIDs = [
        coinFlipID, BehaviorKey.loggedAlcohol.rawValue, BehaviorKey.loggedLateCaffeine.rawValue, BehaviorKey.lateWorkout.rawValue,
        BehaviorKey.workoutDay.rawValue, BehaviorKey.shortSleep.rawValue, BehaviorKey.lateBedtime.rawValue,
    ]
    /// 饮酒检出只看登记饮酒 ≥ 这么多天的运行（计划 Task 25）。
    public static let alcoholMinimumLoggedDays = 10
    /// 计划原设定的报出门（对照列）。
    public static let plannedQ = InsightsConstants.Associations.suggestiveQ

    public init(user: SyntheticUser, nullTrace: UserRunTrace) {
        guard user.traits.population == .phase7 else { return }
        users = 1
        nights = user.nights.count
        let days = Self.behaviorDays(user: user, trace: nullTrace)
        for day in days {
            if let short = day.behaviors[BehaviorKey.shortSleep.rawValue] {
                shortSleepEvaluableDays += 1
                if short { shortSleepDays += 1 }
            }
        }
        let alcoholTruth = Self.alcoholTruth(user: user)
        let first = user.traits.firstNightDayNumber
        let windowDays = InsightsConstants.Associations.windowDays
        var end = windowDays
        while end < user.nights.count {
            let asOf = LocalDay(dayNumber: first + end)
            let evaluations = BehaviorAssociationRunner.evaluate(days: days, asOf: asOf, behaviors: Self.behaviorIDs)
            runs += 1
            evaluatedPairs += evaluations.count
            reported += evaluations.filter { BehaviorAssociationRunner.isReported($0) }.count
            for evaluation in evaluations where BehaviorAssociationRunner.isReported(evaluation) {
                reportedByBehavior[evaluation.behavior, default: 0] += 1
            }
            reportedPlanned += evaluations.filter { BehaviorAssociationRunner.isReported($0, q: Self.plannedQ) }.count
            let coin = evaluations.filter { $0.behavior == Self.coinFlipID }
            if !coin.isEmpty {
                coinRuns += 1
                if coin.contains(where: { BehaviorAssociationRunner.isReported($0) }) { coinReported += 1 }
                if coin.contains(where: { BehaviorAssociationRunner.isReported($0, q: Self.plannedQ) }) { coinReportedPlanned += 1 }
            }
            let window = BehaviorAssociationRunner.window(days, asOf: asOf)
            let rows = window.filter { $0.behaviors[BehaviorKey.loggedAlcohol.rawValue] != nil && $0.outcomes[.nextNightHRV] != nil && $0.load != nil }
            let logged = rows.filter { $0.behaviors[BehaviorKey.loggedAlcohol.rawValue] == true }
            if logged.count >= Self.alcoholMinimumLoggedDays, let alcohol = evaluations.first(where: {
                $0.behavior == BehaviorKey.loggedAlcohol.rawValue && $0.outcome == .nextNightHRV
            }) {
                alcoholRuns += 1
                if alcohol.effect < 0, BehaviorAssociationRunner.isReported(alcohol) { alcoholDetected += 1 }
                if alcohol.effect < 0, BehaviorAssociationRunner.isReported(alcohol, q: Self.plannedQ) { alcoholDetectedPlanned += 1 }
                let yes = logged.compactMap { alcoholTruth[$0.day.dayNumber - first] }
                let no = rows.filter { $0.behaviors[BehaviorKey.loggedAlcohol.rawValue] == false }.compactMap { alcoholTruth[$0.day.dayNumber - first] }
                if let yesMean = DeterministicStats.mean(yes), let noMean = DeterministicStats.mean(no), yesMean != noMean {
                    let truth = yesMean - noMean
                    alcoholRelativeErrors.append((alcohol.effect - truth) / abs(truth))
                }
            }
            end += windowDays
        }
    }

    /// 一个用户的行为日表（见类型注释）；日 = 次夜的锚点日（`firstNightDayNumber + n`）。
    static func behaviorDays(user: SyntheticUser, trace: UserRunTrace) -> [BehaviorDay] {
        let truths = BehaviorTruth.nights(user: user)
        let journal = BehaviorTruth.usesJournal(user: user)
        let feels = FeelCheckInModel.checkIns(user: user, observations: PhysiologyModel.observe(user: user, effects: []), effects: [])
        var dayOfNight: [Int: DayTrace] = [:]
        for day in trace.days where day.isScored && dayOfNight[day.night] == nil {
            dayOfNight[day.night] = day
        }
        let first = user.traits.firstNightDayNumber
        return user.nights.indices.dropFirst().compactMap { night -> BehaviorDay? in
            guard truths.indices.contains(night), let tonight = dayOfNight[night] else { return nil }
            let truth = truths[night]
            let row = trace.rows[tonight.row]
            let previousRow = dayOfNight[night - 1].map { trace.rows[$0.row] }
            let earlierRow = dayOfNight[night - 2].map { trace.rows[$0.row] }
            let day = LocalDay(dayNumber: first + night)
            var behaviors: [String: Bool] = [
                coinFlipID: truth.coinFlip,
                BehaviorKey.lateWorkout.rawValue: truth.lateWorkout,
                BehaviorKey.workoutDay.rawValue: user.nights[night - 1].daytimeTrains,
                BehaviorKey.lateBedtime.rawValue: tonight.labels.contains(.late),
            ]
            if journal {
                behaviors[BehaviorKey.loggedAlcohol.rawValue] = truth.alcoholLogged
                behaviors[BehaviorKey.loggedLateCaffeine.rawValue] = truth.lateCaffeineLogged
            }
            if let hours = previousRow?.totalSleepTime.map({ $0 / 3_600 }) {
                behaviors[BehaviorKey.shortSleep.rawValue] = hours < InsightsConstants.Associations.shortSleepHours
            }
            var outcomes: [AssociationOutcome: Double] = [:]
            outcomes[.nextNightHRV] = tonight.lnRMSSDDeviation
            outcomes[.nextNightSleepingHeartRate] = tonight.rhrDeviation
            outcomes[.nextNightSleepDuration] = row.totalSleepTime.map { $0 / 60 }
            if feels.indices.contains(night) { outcomes[.nextMorningFeel] = feels[night].map(Double.init) }
            let weekday = ((day.dayNumber + 4) % 7 + 7) % 7 + 1
            return BehaviorDay(
                day: day, behaviors: behaviors, outcomes: outcomes, isRestDay: weekday == 1 || weekday == 7,
                load: previousRow?.strain, loadDayBefore: earlierRow?.strain
            )
        }
    }

    /// 夜 n 饮酒对 ln rMSSD 的真实贡献（`PhysiologyModel`：当夜 −drinkLnRMSSD，前夜的 1/4；生产口径 physiologyOn = 1），按夜下标。
    static func alcoholTruth(user: SyntheticUser) -> [Int: Double] {
        var result: [Int: Double] = [:]
        for night in user.nights.indices {
            let drinks = Double(user.nights[night].drinks)
            let previous = night > 0 ? Double(user.nights[night - 1].drinks) : 0
            result[night] = -PhysiologyModel.drinkLnRMSSD(drinks) - 0.25 * PhysiologyModel.drinkLnRMSSD(previous)
        }
        return result
    }

    public static func + (lhs: AssociationTally, rhs: AssociationTally) -> AssociationTally {
        var sum = lhs
        sum.users += rhs.users
        sum.nights += rhs.nights
        sum.runs += rhs.runs
        sum.evaluatedPairs += rhs.evaluatedPairs
        sum.coinRuns += rhs.coinRuns
        sum.coinReportedPlanned += rhs.coinReportedPlanned
        sum.coinReported += rhs.coinReported
        sum.alcoholRuns += rhs.alcoholRuns
        sum.alcoholDetectedPlanned += rhs.alcoholDetectedPlanned
        sum.alcoholDetected += rhs.alcoholDetected
        sum.alcoholRelativeErrors += rhs.alcoholRelativeErrors
        sum.reportedPlanned += rhs.reportedPlanned
        sum.reported += rhs.reported
        sum.reportedByBehavior.merge(rhs.reportedByBehavior, uniquingKeysWith: +)
        sum.shortSleepEvaluableDays += rhs.shortSleepEvaluableDays
        sum.shortSleepDays += rhs.shortSleepDays
        return sum
    }
}
