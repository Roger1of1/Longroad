import Foundation
import Testing
import VitalsCore
@testable import EngineReplayLab

@Suite("SleepTruth：睡眠真值含没戴的夜（阶段 7 Task 1）")
struct SleepTruthTests {

    @Test("睡眠真值：没戴的夜也有计划入睡与起床，worn = false；戴着的夜与观测记录逐秒相同")
    func unwornNightsHavePlannedSleep() throws {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 400...400)
        let observations = PhysiologyModel.observe(user: user, effects: [])
        let truths = SleepTruth.truths(user: user, observations: observations)
        #expect(truths.count == user.nights.count)
        let unworn = truths.filter { !$0.worn }
        #expect(!unworn.isEmpty)
        for truth in unworn {
            #expect(truth.end > truth.onset)
            #expect(truth.end.timeIntervalSince(truth.onset) > 3 * 3600)
            #expect(!user.nights[truth.night].isRecorded)
            #expect(truth.dayNumber == user.nights[truth.night].dayNumber)
        }
        // 戴着的夜：真值的主睡眠与小睡就是给引擎的睡眠记录。
        let records = RecordAssembler.assemble(user: user, observations: observations)
        let observed = Set(records.sleeps.map { "\($0.start.timeIntervalSince1970)-\($0.end.timeIntervalSince1970)-\($0.isNap)" })
        let wornTruth = Set(truths.filter(\.worn).flatMap(\.records).map {
            "\($0.start.timeIntervalSince1970)-\($0.end.timeIntervalSince1970)-\($0.isNap)"
        })
        #expect(observed == wornTruth)
        let nap = try #require(truths.first { !$0.napStarts.isEmpty })
        #expect(nap.records.count == 2 && nap.records[1].isNap)
    }
}
