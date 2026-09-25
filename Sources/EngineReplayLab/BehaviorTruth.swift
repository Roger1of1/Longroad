import Foundation
import ModelEngine

/// 一夜的行为真值（阶段 7 Task 2，计划「行为真值」）：喝了多少、有没有登记，晚间咖啡因、晚锻炼，以及零效应的「掷币」行为。
/// 给 B6 行为关联（T25 的 AA 表：零效应行为被报出的比例、真效应的检出）与 B4 / B3 的「记下的原因」用。
///
/// 模型（区间与比例是**裁定值，弱**，只供关联检验的真值，不作任何引擎参数的依据）：
/// - 50% 的用户「用 journal」；其中饮酒夜 60% 被登记（饮酒本身已在生活计划里）。
/// - 晚间咖啡因：10% 的夜；TST −U(10, 30) 分、ln rMSSD −0.02；用 journal 的人同样 60% 登记。
/// - 晚锻炼：前一白天有训练的夜里 20%（锻炼结束到入睡 < 3 h）；RHR +1 bpm、ln rMSSD −0.03。
/// - 掷币：30% 的夜，对任何通道都没有效应，全部「登记」——关联检验的零假设。
///
/// 取数：`ReplaySeed.Stream.behavior` 一条流：先 1 个数定 journal，再每夜恰好 6 个数（与结果无关）。阶段 6 人群为空。
public struct BehaviorTruth: Sendable, Equatable {
    public let night: Int
    public let drinks: Double
    public let alcoholLogged: Bool
    public let lateCaffeine: Bool
    public let lateCaffeineLogged: Bool
    public let lateWorkout: Bool
    public let coinFlip: Bool
    /// 晚间咖啡因让这一夜少睡的分钟（没有咖啡因为 0）。
    public let caffeineSleepLossMinutes: Double

    public init(
        night: Int, drinks: Double, alcoholLogged: Bool, lateCaffeine: Bool, lateCaffeineLogged: Bool, lateWorkout: Bool,
        coinFlip: Bool, caffeineSleepLossMinutes: Double
    ) {
        self.night = night
        self.drinks = drinks
        self.alcoholLogged = alcoholLogged
        self.lateCaffeine = lateCaffeine
        self.lateCaffeineLogged = lateCaffeineLogged
        self.lateWorkout = lateWorkout
        self.coinFlip = coinFlip
        self.caffeineSleepLossMinutes = caffeineSleepLossMinutes
    }

    public static let journalShare = 0.5
    public static let alcoholLogProbability = 0.6
    public static let lateCaffeineProbability = 0.10
    public static let caffeineLogProbability = 0.6
    static let caffeineSleepLoss = 10.0..<30.0
    public static let caffeineLnRMSSDDrop = 0.02
    public static let lateWorkoutShare = 0.2
    public static let lateWorkoutRHR = 1.0
    public static let lateWorkoutLnRMSSDDrop = 0.03
    public static let coinFlipProbability = 0.3

    /// 用户用不用 journal（流的第一个数）。
    public static func usesJournal(user: SyntheticUser) -> Bool {
        var g = generator(for: user)
        return g.bernoulli(journalShare)
    }

    /// 逐夜的行为真值（与 `SyntheticUser.nights` 对齐）；阶段 6 人群为空。
    public static func nights(user: SyntheticUser) -> [BehaviorTruth] {
        guard user.traits.population == .phase7 else { return [] }
        var g = generator(for: user)
        let journal = g.bernoulli(journalShare)
        return user.nights.indices.map { night in
            let plan = user.nights[night]
            let uAlcohol = g.nextUnitOpen()
            let uCaffeine = g.nextUnitOpen()
            let uCaffeineLog = g.nextUnitOpen()
            let caffeineMinutes = g.uniform(caffeineSleepLoss.lowerBound, caffeineSleepLoss.upperBound)
            let uLateWorkout = g.nextUnitOpen()
            let uCoin = g.nextUnitOpen()
            let caffeine = uCaffeine < lateCaffeineProbability
            // 夜 n 之前的白天 = 夜 n − 1 醒来之后的那个白天（`NightPlan.daytimeTrains`）。
            let trainedToday = night >= 1 && user.nights[night - 1].daytimeTrains
            return BehaviorTruth(
                night: night,
                drinks: Double(plan.drinks),
                alcoholLogged: journal && plan.drinks > 0 && uAlcohol < alcoholLogProbability,
                lateCaffeine: caffeine,
                lateCaffeineLogged: journal && caffeine && uCaffeineLog < caffeineLogProbability,
                lateWorkout: trainedToday && uLateWorkout < lateWorkoutShare,
                coinFlip: uCoin < coinFlipProbability,
                caffeineSleepLossMinutes: caffeine ? caffeineMinutes : 0
            )
        }
    }

    private static func generator(for user: SyntheticUser) -> SeededGenerator {
        SeededGenerator(seed: ReplaySeed.derive(population: user.traits.populationSeed, user: user.traits.userIndex, stream: .behavior))
    }
}
