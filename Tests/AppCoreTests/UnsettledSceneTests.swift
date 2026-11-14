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

    @Test("参照阶梯：= 35 岁男、兜底寿命表的本人阶梯；步数越多位置越高、都在 [0, 1]；别的年龄性别有差（近似，第一份结算后换成本人的）")
    func referenceLadderIsTheThirtyFiveYearOldMale() throws {
        let sleep: TimeInterval = 7.5 * 3_600
        let reference = try SceneInputsBuilder.referenceLadder(totalSleepTime: sleep)
        let table = try LifeTable.bundled(region: LifeTable.fallbackRegion)
        let male35 = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        #expect(reference == MicrolifeLadderBuilder.ladder(profile: male35, lifeTable: table, totalSleepTime: sleep))
        let positions = [0.0, 2_000, 4_000, 6_500, 8_000, 12_000].map { PositionMapper.position(ladder: reference, steps: $0) }
        #expect(positions == positions.sorted() && positions.first! < positions.last!)
        #expect(positions.allSatisfy { (0...1).contains($0) })
        // 近似的幅度（写进文档的「约 0.3」）：60 岁女在各步数上的差不超过 0.35。
        let female60 = UserProfile(sex: .female, ageYears: 60, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let personal = MicrolifeLadderBuilder.ladder(profile: female60, lifeTable: table, totalSleepTime: sleep)
        for steps in [0.0, 4_000, 8_000, 12_000] {
            let difference = abs(PositionMapper.position(ladder: reference, steps: steps) - PositionMapper.position(ladder: personal, steps: steps))
            #expect(difference <= 0.35, "\(steps) 步")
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

    /// The unsettled facts composed with or without this morning's sleep and today's steps.
    static func composeUnsettled(sleep: Bool, steps: Double?) -> SceneParameters {
        let now = Fixture.at(day: 0, hour: 10)
        let inputs = SceneInputs(
            facts: SceneInputsBuilder.unsettledFacts(hasSleepRecord: sleep), ladder: Fixture.ladder, stepsNow: steps,
            stepRatePerMinute120: nil, activity: .initial, exerciseRecovery: 0, weather: sleep ? .clear : nil, body: BodyShapeState(),
            session: nil, subtitle: "", now: now, habitualBedtime: nil
        )
        return SceneComposer.compose(inputs)
    }

    @Test("SceneEngine 3.10.0: an unsettled picture (always calibrating) is in color with this morning's sleep or any steps")
    func unsettledFigureIsInColorWithData() {
        #expect(Self.composeUnsettled(sleep: true, steps: 3_600).sketch == [.dashedGround, .lockedBody])
        #expect(Self.composeUnsettled(sleep: false, steps: 3_600).sketch == [.dashedGround, .emptySky, .lockedBody])
        let sleepOnly = Self.composeUnsettled(sleep: true, steps: nil)
        #expect(sleepOnly.sketch == [.dashedGround, .lockedBody])
        #expect(sleepOnly.position == 0)
    }

    @Test("SceneEngine 3.10.0: an unsettled picture with neither sleep nor steps is the no-snapshot sketch, the figure at the start")
    func unsettledWithoutDataIsTheSketch() {
        let nothing = Self.composeUnsettled(sleep: false, steps: nil)
        #expect(nothing.sketch == SceneScreenFrame.noData.sketch)
        #expect(nothing.position == 0 && nothing.projectedPosition == nil && nothing.body == .level)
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
