import Foundation
import Testing
@testable import EngineReplayLab

/// 心肺通道（阶段 7 Task 2）：步行平均心率与心率恢复。
@Suite("CardioChannels：步行心率的有值条件、随 VO2 下降同步变化")
struct CardioChannelsTests {

    @Test("步行心率只在步数 ≥ 3000（且手表记了白天心率）的天有；心率恢复只在训练日")
    func walkingHeartRateNeedsSteps() {
        var walkingDays = 0
        for index in 0..<6 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 300...300)
            let observations = PhysiologyModel.observe(user: user, effects: [])
            let daytime = DaytimeHeartModel.generate(user: user, effects: [])
            let cardio = CardioChannels.generate(user: user, observations: observations, effects: [], daytime: daytime)
            for day in user.nights.indices {
                if cardio.walkingHeartRate[day] != nil {
                    walkingDays += 1
                    #expect((observations[day].steps ?? 0) >= CardioChannels.minimumSteps)
                    #expect(daytime.hasHeartRate(day: day))
                } else if daytime.hasHeartRate(day: day) {
                    #expect((observations[day].steps ?? 0) < CardioChannels.minimumSteps)
                }
                if cardio.heartRateRecovery[day] != nil { #expect(user.nights[day].daytimeTrains) }
            }
        }
        #expect(walkingDays > 300)
    }

    @Test("VO2 大幅度下降的用户步行心率同步上升（每夜 = −1 × VO2 的注入量，保持段 +4）、心率恢复同步下降")
    func walkingHeartRateTracksVO2Decline() throws {
        var checked = 0
        for index in 0..<4 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 800...800)
            let effects = EffectSchedule.slow(for: user, magnitude: .large)
            guard let change = effects.compactMap({ effect -> SlowChange? in
                guard case .slow(let change) = effect, change.kind == .vo2MaxDecline else { return nil }
                return change
            }).first else { continue }
            let nullObservations = PhysiologyModel.observe(user: user, effects: [])
            let injectedObservations = PhysiologyModel.observe(user: user, effects: effects)
            let null = CardioChannels.generate(
                user: user, observations: nullObservations, effects: [], daytime: DaytimeHeartModel.generate(user: user, effects: [])
            )
            let injected = CardioChannels.generate(
                user: user, observations: injectedObservations, effects: effects,
                daytime: DaytimeHeartModel.generate(user: user, effects: effects)
            )
            for day in (change.startNight - 5)..<(change.startNight + 100) {
                let expected = -change.amount(atNight: day)
                if let a = injected.walkingHeartRate[day], let b = null.walkingHeartRate[day] {
                    #expect(abs((a - b) - expected) < 1e-9, "第 \(day) 天")
                    checked += 1
                }
                if let a = injected.heartRateRecovery[day], let b = null.heartRateRecovery[day] {
                    #expect(abs((a - b) + expected) < 1e-9)
                }
            }
            #expect(abs(change.amount(atNight: change.startNight + 70) - -4) < 1e-12)
        }
        #expect(checked > 100)
    }
}
