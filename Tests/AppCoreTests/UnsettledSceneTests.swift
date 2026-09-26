import AgeEngine
import Foundation
import ModelEngine
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 7 车道 I T36：还没有结算时的场景输入（参照阶梯、线稿事实位、今晨主睡眠）。纯函数部分；服务路径见 `SceneServiceTests`。
@Suite("还没有结算的场景输入（车道 I T36）")
struct UnsettledSceneTests {

    @Test("参照阶梯：位置 u 与本人阶梯相同（女 60 岁、男 22 岁、女 35 岁，各步数上 1e-9 内），所以没有档案也画得出同一个位置")
    func referenceLadderMatchesPersonalPositions() throws {
        let sleep: TimeInterval = 7.5 * 3_600
        let reference = try SceneInputsBuilder.referenceLadder(totalSleepTime: sleep)
        let table = try LifeTable.bundled(region: LifeTable.fallbackRegion)
        let profiles = [
            UserProfile(sex: .female, ageYears: 60, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
            UserProfile(sex: .male, ageYears: 22, isRegularlyTrained: true, menstrualCycleLengthDays: nil),
            UserProfile(sex: .female, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: 28, nightSource: .appleWatch),
        ]
        for profile in profiles {
            let personal = MicrolifeLadderBuilder.ladder(profile: profile, lifeTable: table, totalSleepTime: sleep)
            for steps in [0.0, 2_000, 4_000, 6_500, 8_000, 12_000] {
                let difference = abs(
                    PositionMapper.position(ladder: reference, steps: steps) - PositionMapper.position(ladder: personal, steps: steps)
                )
                #expect(difference < 1e-9, "\(profile.sex) \(profile.ageYears) 岁 \(steps) 步")
            }
        }
    }

    @Test("线稿事实位：没有档位、未 SCORED、临时、年龄校准中、没有年龄行；位置照画（手表位为真）；天空跟着有没有今晨主睡眠；关闭身体年龄照传")
    func unsettledFacts() {
        let withSleep = SceneInputsBuilder.unsettledFacts(hasSleepRecord: true)
        #expect(withSleep.statusTier == nil && !withSleep.isScored && withSleep.isProvisional)
        #expect(withSleep.isAgeCalibrating && withSleep.watchWornYesterday && withSleep.ageLine.isEmpty)
        #expect(withSleep.hasSleepRecord)
        #expect(!SceneInputsBuilder.unsettledFacts(hasSleepRecord: false).hasSleepRecord)
        #expect(SceneInputsBuilder.unsettledFacts(hasSleepRecord: true, bodyAgeOptOut: true).bodyAgeOptOut)
    }

    @Test("今晨主睡眠：取最新的已结束非小睡；起床超过 20 小时的不算；小睡与还没结束的不算")
    func unsettledWakeSleep() {
        let now = Fixture.at(day: 0, hour: 10)
        let sleeps = [
            Fixture.sleep(endDay: -1),
            Fixture.sleep(endDay: 0),
            Fixture.sleep(endDay: 0, wakeHour: 9, hours: 1, id: "nap", isNap: true),
            Fixture.sleep(endDay: 0, wakeHour: 12, hours: 1, id: "future"),
        ]
        #expect(SceneService.unsettledWakeSleep(sleeps: sleeps, now: now)?.sleepID.rawValue == "sleep-0")
        #expect(SceneService.unsettledWakeSleep(sleeps: [Fixture.sleep(endDay: -1)], now: Fixture.at(day: 0, hour: 4)) == nil)
        #expect(SceneService.unsettledWakeSleep(sleeps: [], now: now) == nil)
    }
}
