import Foundation
import Testing
@testable import EngineReplayLab

/// WHOOP 读数阶跃（阶段 7 Task 2 的 `.whoopStep` 场景）。
@Suite("WhoopStepChange：只改 WHOOP 的 RHR")
struct WhoopStepTests {

    @Test("WHOOP 阶跃只改 WHOOP 的 RHR：第 300 ± 30 夜起读数 +6（取整后差 5–7），其余通道、Apple 日间 RHR、白天心率一夜不动")
    func stepOnlyTouchesWhoopRestingHeartRate() throws {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 1, dayRange: 700...700)
        let effects = EffectSchedule.effects(for: .whoopStep, user: user)
        guard case .whoopStep(let step) = try #require(effects.first) else {
            Issue.record("应是 WHOOP 阶跃")
            return
        }
        #expect((270...330).contains(step.startNight) && step.bpm == 6)
        let null = PhysiologyModel.observe(user: user, effects: [])
        let injected = PhysiologyModel.observe(user: user, effects: effects)
        let unrounded = PhysiologyModel.observe(user: user, effects: effects, data: .unroundedRHR)
        let unroundedNull = PhysiologyModel.observe(user: user, effects: [], data: .unroundedRHR)
        for night in user.nights.indices {
            let a = null[night]
            let b = injected[night]
            #expect(a.hrvRMSSD == b.hrvRMSSD && a.respiratoryRate == b.respiratoryRate && a.skinTemp == b.skinTemp && a.spo2 == b.spo2)
            #expect(a.onset == b.onset && a.totalSleepMinutes == b.totalSleepMinutes && a.isRecorded == b.isRecorded)
            if night < step.startNight {
                #expect(a == b)
            } else {
                #expect(abs(unrounded[night].restingHeartRate - unroundedNull[night].restingHeartRate - 6) < 1e-9)
                #expect((5...7).contains(b.restingHeartRate - a.restingHeartRate))
            }
        }
        #expect(DaytimeHeartModel.generate(user: user, effects: effects) == DaytimeHeartModel.generate(user: user, effects: []))
        // 放不下（开始 + 112 夜）就不注入。
        #expect(EffectSchedule.effects(for: .whoopStep, user: SyntheticUser.generate(
            populationSeed: 20_260_923, userIndex: 1, dayRange: 300...300
        )).isEmpty)
    }
}
