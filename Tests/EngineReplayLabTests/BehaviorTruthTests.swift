import Foundation
import Testing
@testable import EngineReplayLab

/// 行为真值（阶段 7 Task 2）：journal 登记、掷币零效应、晚锻炼只在训练日。
@Suite("BehaviorTruth：登记率、掷币、晚锻炼")
struct BehaviorTruthTests {

    private static let users: [SyntheticUser] = (0..<24).map {
        SyntheticUser.generate(populationSeed: 20_260_923, userIndex: $0, dayRange: 500...500)
    }

    @Test("journal 登记率：用 journal 的饮酒者约 60%（不用 journal 的人一条不登）；约一半用户用 journal")
    func journalLoggingRate() {
        var journalDrinking = 0
        var logged = 0
        var journalUsers = 0
        for user in Self.users {
            let truths = BehaviorTruth.nights(user: user)
            let journal = BehaviorTruth.usesJournal(user: user)
            if journal { journalUsers += 1 }
            #expect(truths.allSatisfy { !$0.alcoholLogged || $0.drinks > 0 })
            #expect(truths.allSatisfy { !$0.lateCaffeineLogged || $0.lateCaffeine })
            if !journal {
                #expect(truths.allSatisfy { !$0.alcoholLogged && !$0.lateCaffeineLogged })
                continue
            }
            journalDrinking += truths.filter { $0.drinks > 0 }.count
            logged += truths.filter(\.alcoholLogged).count
        }
        let rate = Double(logged) / Double(journalDrinking)
        #expect(journalDrinking > 200 && abs(rate - 0.6) < 0.06, "登记率 \(rate)")
        #expect(journalUsers > 6 && journalUsers < 18)
    }

    @Test("掷币行为对任何通道没有效应（成对比较逐夜相同）：把每夜的掷币翻过来，观测逐位不变；约 30% 的夜、全部登记")
    func coinFlipHasNoEffect() {
        for user in Self.users.prefix(4) {
            let truths = BehaviorTruth.nights(user: user)
            let flipped = truths.map { truth in
                BehaviorTruth(
                    night: truth.night, drinks: truth.drinks, alcoholLogged: truth.alcoholLogged, lateCaffeine: truth.lateCaffeine,
                    lateCaffeineLogged: truth.lateCaffeineLogged, lateWorkout: truth.lateWorkout, coinFlip: !truth.coinFlip,
                    caffeineSleepLossMinutes: truth.caffeineSleepLossMinutes
                )
            }
            let shift = ClockShift.generate(user: user)
            let original = LifestyleNightEffects.combine(clockShift: shift, behavior: truths)
            let alternative = LifestyleNightEffects.combine(clockShift: shift, behavior: flipped)
            #expect(original == alternative)
            let a = PhysiologyModel.observe(user: user, effects: [], data: .production, lifestyle: original)
            let b = PhysiologyModel.observe(user: user, effects: [], data: .production, lifestyle: alternative)
            #expect(a == b)
            #expect(a == PhysiologyModel.observe(user: user, effects: []))
            let share = Double(truths.filter(\.coinFlip).count) / Double(truths.count)
            #expect(abs(share - BehaviorTruth.coinFlipProbability) < 0.06)
        }
        // 反例：把晚间咖啡因翻过来，观测就变了（这条测试不是空测）。
        let user = Self.users[0]
        let truths = BehaviorTruth.nights(user: user)
        let toggled = truths.map { truth in
            BehaviorTruth(
                night: truth.night, drinks: truth.drinks, alcoholLogged: truth.alcoholLogged, lateCaffeine: !truth.lateCaffeine,
                lateCaffeineLogged: false, lateWorkout: truth.lateWorkout, coinFlip: truth.coinFlip, caffeineSleepLossMinutes: 20
            )
        }
        let shift = ClockShift.generate(user: user)
        #expect(
            PhysiologyModel.observe(user: user, effects: [], data: .production, lifestyle: LifestyleNightEffects.combine(clockShift: shift, behavior: truths))
                != PhysiologyModel.observe(user: user, effects: [], data: .production, lifestyle: LifestyleNightEffects.combine(clockShift: shift, behavior: toggled))
        )
    }

    @Test("晚锻炼只出现在训练日（前一白天有训练的夜），约占其中 20%")
    func lateWorkoutsOnlyOnTrainingDays() {
        var trainingNights = 0
        var late = 0
        for user in Self.users {
            for truth in BehaviorTruth.nights(user: user) {
                let trained = truth.night >= 1 && user.nights[truth.night - 1].daytimeTrains
                if truth.lateWorkout { #expect(trained) }
                if trained { trainingNights += 1 }
                if truth.lateWorkout { late += 1 }
            }
        }
        let share = Double(late) / Double(trainingNights)
        #expect(trainingNights > 500 && abs(share - BehaviorTruth.lateWorkoutShare) < 0.04, "占比 \(share)")
    }
}
