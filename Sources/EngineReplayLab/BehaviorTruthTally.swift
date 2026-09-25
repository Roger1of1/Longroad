import Foundation

/// AA 表的真值部分（阶段 7 Task 2；T25 加检验部分）：行为真值、感觉打卡与身体不适标签在人群里是什么样子。可相加。
public struct BehaviorTruthTally: Sendable, Equatable {
    public var users = 0
    public var journalUsers = 0
    public var nights = 0
    public var drinkingNights = 0
    /// 用 journal 的人的饮酒夜与其中被登记的。
    public var journalDrinkingNights = 0
    public var loggedDrinkingNights = 0
    public var lateCaffeineNights = 0
    public var loggedLateCaffeineNights = 0
    public var trainingDayNights = 0
    public var lateWorkoutNights = 0
    public var coinFlipNights = 0
    /// 空跑的早上与打卡；打卡的感觉分之和（均值用），饮酒次晨与其余早上分开。
    public var mornings = 0
    public var checkIns = 0
    public var feelSum = 0
    public var afterDrinkingCheckIns = 0
    public var afterDrinkingFeelSum = 0
    /// 急性注入里感染簇内的早上打卡。
    public var infectionCheckIns = 0
    public var infectionFeelSum = 0
    /// 空跑的无效应「身体不适」标签（段）与急性注入里被标的感染簇。
    public var spuriousUnwellTags = 0
    public var infectionClusters = 0
    public var taggedInfectionClusters = 0

    public init() {}

    public init(user: SyntheticUser, acuteEffects: [InjectedEffect]?) {
        users = 1
        journalUsers = BehaviorTruth.usesJournal(user: user) ? 1 : 0
        let truths = BehaviorTruth.nights(user: user)
        nights = truths.count
        for (index, truth) in truths.enumerated() {
            if truth.drinks > 0 {
                drinkingNights += 1
                if journalUsers == 1 { journalDrinkingNights += 1 }
                if truth.alcoholLogged { loggedDrinkingNights += 1 }
            }
            if truth.lateCaffeine { lateCaffeineNights += 1 }
            if truth.lateCaffeineLogged { loggedLateCaffeineNights += 1 }
            if index >= 1, user.nights[index - 1].daytimeTrains { trainingDayNights += 1 }
            if truth.lateWorkout { lateWorkoutNights += 1 }
            if truth.coinFlip { coinFlipNights += 1 }
        }
        let observations = PhysiologyModel.observe(user: user, effects: [])
        let feels = FeelCheckInModel.checkIns(user: user, observations: observations, effects: [])
        mornings = feels.count
        for (night, feel) in feels.enumerated() {
            guard let feel else { continue }
            checkIns += 1
            feelSum += feel
            if user.nights[night].drinks > 0 {
                afterDrinkingCheckIns += 1
                afterDrinkingFeelSum += feel
            }
        }
        spuriousUnwellTags = UnwellTagBehavior.tags(user: user, effects: []).count
        guard let acuteEffects else { return }
        let acuteObservations = PhysiologyModel.observe(user: user, effects: acuteEffects)
        let acuteFeels = FeelCheckInModel.checkIns(user: user, observations: acuteObservations, effects: acuteEffects)
        for (night, feel) in acuteFeels.enumerated() where EffectLoad(effects: acuteEffects, night: night).infectionShape > 0 {
            guard let feel else { continue }
            infectionCheckIns += 1
            infectionFeelSum += feel
        }
        infectionClusters = acuteEffects.filter { effect in
            if case .acute(let cluster) = effect { return cluster.kind == .infection }
            return false
        }.count
        taggedInfectionClusters = UnwellTagBehavior.tags(user: user, effects: acuteEffects).filter(\.followsInfection).count
    }

    public static func + (lhs: BehaviorTruthTally, rhs: BehaviorTruthTally) -> BehaviorTruthTally {
        var sum = lhs
        sum.users += rhs.users
        sum.journalUsers += rhs.journalUsers
        sum.nights += rhs.nights
        sum.drinkingNights += rhs.drinkingNights
        sum.journalDrinkingNights += rhs.journalDrinkingNights
        sum.loggedDrinkingNights += rhs.loggedDrinkingNights
        sum.lateCaffeineNights += rhs.lateCaffeineNights
        sum.loggedLateCaffeineNights += rhs.loggedLateCaffeineNights
        sum.trainingDayNights += rhs.trainingDayNights
        sum.lateWorkoutNights += rhs.lateWorkoutNights
        sum.coinFlipNights += rhs.coinFlipNights
        sum.mornings += rhs.mornings
        sum.checkIns += rhs.checkIns
        sum.feelSum += rhs.feelSum
        sum.afterDrinkingCheckIns += rhs.afterDrinkingCheckIns
        sum.afterDrinkingFeelSum += rhs.afterDrinkingFeelSum
        sum.infectionCheckIns += rhs.infectionCheckIns
        sum.infectionFeelSum += rhs.infectionFeelSum
        sum.spuriousUnwellTags += rhs.spuriousUnwellTags
        sum.infectionClusters += rhs.infectionClusters
        sum.taggedInfectionClusters += rhs.taggedInfectionClusters
        return sum
    }
}
