import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// 白天零步心率与 Apple 日间 RHR（阶段 7 Task 2）。
@Suite("DaytimeHeartModel：偏移、前驱、饮酒次日、缺失、Apple RHR")
struct DaytimeHeartModelTests {

    private static func users(seed: UInt64 = 20_260_923, count: Int, days: Int) -> [SyntheticUser] {
        (0..<count).map { SyntheticUser.generate(populationSeed: seed, userIndex: $0, dayRange: days...days) }
    }

    @Test("零步心率偏移的人群均值 ≈ +9（±0.5，120 人）")
    func offsetPopulationMean() {
        let offsets = ReplayConfiguration.tuningSeeds.flatMap { seed in
            Self.users(seed: seed, count: 40, days: 60).map { DaytimeHeartModel.generate(user: $0, effects: []).offset }
        }
        #expect(offsets.count == 120)
        let mean = offsets.reduce(0, +) / Double(offsets.count)
        #expect(abs(mean - DaytimeHeartModel.offsetMean) <= 0.5, "均值 \(mean)")
    }

    @Test("感染前驱：簇首夜前 1–2 天零步心率已升（首夜前一天必升，再前一天只在前驱 2 天时升），更早的日子不变")
    func infectionProdromeRaisesDaysBefore() throws {
        var checked = 0
        var twoDayLeads = 0
        for user in Self.users(count: 8, days: 700) {
            let effects = EffectSchedule.acute(for: user)
            let null = DaytimeHeartModel.generate(user: user, effects: [])
            let acute = DaytimeHeartModel.generate(user: user, effects: effects)
            for effect in effects {
                guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
                let s = cluster.startNight
                guard let before = acute.zeroStepHeartRate(day: s - 1), let reference = null.zeroStepHeartRate(day: s - 1) else { continue }
                #expect(before - reference >= 2 * 0.6 - 1e-9)
                if let a = acute.zeroStepHeartRate(day: s - 2), let b = null.zeroStepHeartRate(day: s - 2), a > b { twoDayLeads += 1 }
                if let a = acute.zeroStepHeartRate(day: s - 3), let b = null.zeroStepHeartRate(day: s - 3) { #expect(a == b) }
                checked += 1
            }
        }
        #expect(checked > 10, "查到的簇 \(checked)")
        #expect(twoDayLeads > 0 && twoDayLeads < checked, "前驱 2 天 \(twoDayLeads)")
    }

    @Test("饮酒只让次日白天升，不让当天白天升（饮酒夜 d → 第 d 天，即夜 d 醒来之后）")
    func drinkingRaisesOnlyTheNextDay() {
        var drinkingDays = 0
        for user in Self.users(count: 4, days: 400) {
            let model = DaytimeHeartModel.generate(user: user, effects: [])
            for day in user.nights.indices {
                #expect((model.drinkEffect[day] > 0) == (user.nights[day].drinks > 0), "第 \(day) 天")
                if user.nights[day].drinks > 0 { drinkingDays += 1 }
            }
        }
        #expect(drinkingDays > 20)
    }

    @Test("不记心率的人群：该天 zeroStepHeartRate 为 nil（60–90% 的天）；其余用户只在手表缺失的日子为 nil")
    func nonRecordingUsersMissMostDays() {
        var nonRecording = 0
        for user in Self.users(count: 30, days: 300) {
            let model = DaytimeHeartModel.generate(user: user, effects: [])
            let missing = user.nights.indices.filter { model.zeroStepHeartRate(day: $0) == nil }
            if model.recordsHeartRate {
                #expect(missing == user.nights.indices.filter { user.nights[$0].isWatchMissing })
            } else {
                nonRecording += 1
                let share = Double(missing.count) / Double(user.nights.count)
                #expect(share > 0.55 && share < 0.95, "缺失占比 \(share)")
                #expect(missing.allSatisfy { model.appleRestingHeartRate(day: $0) == nil })
            }
        }
        #expect(nonRecording > 0)
    }

    @Test("Apple 日间 RHR 低于零步心率（差 1–3 bpm，每人固定）")
    func appleRestingHeartRateIsBelowZeroStep() {
        for user in Self.users(count: 6, days: 200) {
            let model = DaytimeHeartModel.generate(user: user, effects: [])
            #expect(model.appleDelta >= 1 && model.appleDelta < 3)
            for day in user.nights.indices {
                guard let zeroStep = model.zeroStepHeartRate(day: day), let apple = model.appleRestingHeartRate(day: day) else { continue }
                #expect(apple < zeroStep && abs(zeroStep - apple - model.appleDelta) < 1e-9)
            }
        }
    }
}
