import AgeEngine
import Foundation
import ModelEngine
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 今天的步数细节（Field Notebook「Today's road」与天气图右端，例外 E5）：投影步数与画面 û 同一个式子（逐位钉住），时刻表右端与刷新
/// 同一规则，`SceneService.todayDetail(at:)` 只读（不写快照、不推进识别、不 reload、不落 degraded）。建 `ModelContainer` 的 suite 串行。
@Suite("今天的步数细节 SceneTodayDetail（例外 E5）", .serialized)
struct SceneTodayDetailTests {

    /// 几条阶梯：黄金阶梯、参照阶梯（35 岁男）与 65 岁女的阶梯（步数上限 8 000）。
    private static func ladders() throws -> [MicrolifeLadder] {
        let table = try LifeTable.bundled(region: LifeTable.fallbackRegion)
        let older = UserProfile(sex: .female, ageYears: 65, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        return [
            Fixture.ladder,
            try SceneInputsBuilder.referenceLadder(totalSleepTime: 7 * 3_600),
            MicrolifeLadderBuilder.ladder(profile: older, lifeTable: table, totalSleepTime: 5 * 3_600),
        ]
    }

    @Test("投影步数：PositionMapper.position(ladder:, steps: projectedSteps) 与 PositionMapper.projection 逐位相同（含封顶、已过入睡、非有限）")
    func projectedStepsMatchesPositionMapperBitForBit() throws {
        let stepsGrid: [Double] = [0, 512, 3_600, 7_999, 9_100, 12_000]
        let rateGrid: [Double] = [0, 3.25, 20, 97.5, .nan, .infinity]
        let minutesGrid: [Double] = [-30, 0, 47.5, 780, .nan]
        var checked = 0
        for ladder in try Self.ladders() {
            for steps in stepsGrid {
                for rate in rateGrid {
                    for minutes in minutesGrid {
                        let projected = SceneInputsBuilder.projectedSteps(ladder: ladder, steps: steps, ratePerMinute: rate, minutesRemaining: minutes)
                        let viaSteps = PositionMapper.position(ladder: ladder, steps: projected)
                        let direct = PositionMapper.projection(ladder: ladder, steps: steps, ratePerMinute: rate, minutesRemaining: minutes)
                        #expect(viaSteps.bitPattern == direct.bitPattern, "steps \(steps) rate \(rate) minutes \(minutes)")
                        #expect(projected <= max(steps, ladder.stepCap), "不超过封顶（起点本身超过封顶时不往下拉）")
                        checked += 1
                    }
                }
            }
        }
        #expect(checked == 3 * 6 * 6 * 5)
        let older = try Self.ladders()[2]
        #expect(older.stepCap == 8_000, "60 岁及以上的步数上限")
    }

    @Test("时刻表右端：习惯入睡在起床之后取它；不在之后或没有时起床 + 16 小时")
    func forecastEndFollowsTheRefreshRule() {
        let wake = Fixture.at(day: 0, hour: 7)
        #expect(SceneInputsBuilder.forecastEnd(wakeTime: wake, habitualBedtime: Fixture.at(day: 0, hour: 23)) == Fixture.at(day: 0, hour: 23))
        #expect(SceneInputsBuilder.forecastEnd(wakeTime: wake, habitualBedtime: Fixture.at(day: 0, hour: 6)) == Fixture.at(day: 0, hour: 23))
        #expect(SceneInputsBuilder.forecastEnd(wakeTime: wake, habitualBedtime: nil) == Fixture.at(day: 0, hour: 23))
        #expect(SceneConstants.Forecast.steadyWakeHours == 16)
    }

    @Test("After midnight the scene day's bedtime is still the evening just gone; from 04:00 it is the coming one")
    func theSceneDaysBedtime() {
        func bedtime(clock: Double, day: Int, hour: Double) -> Date {
            SceneInputsBuilder.habitualBedtimeOfSceneDay(
                secondsOfDay: clock * 3_600, now: Fixture.at(day: day, hour: hour), calendar: Fixture.calendar
            )
        }
        let eleven = Fixture.at(day: 0, hour: 23)
        #expect(bedtime(clock: 23, day: 0, hour: 4) == eleven && bedtime(clock: 23, day: 0, hour: 22) == eleven)
        #expect(bedtime(clock: 23, day: 1, hour: 0.5) == eleven && bedtime(clock: 23, day: 1, hour: 3.9) == eleven)
        #expect(bedtime(clock: 23, day: 1, hour: 4) == Fixture.at(day: 1, hour: 23))
        // A bedtime after midnight belongs to the evening before it.
        let halfPastMidnight = Fixture.at(day: 1, hour: 0.5)
        #expect(bedtime(clock: 0.5, day: 0, hour: 22) == halfPastMidnight && bedtime(clock: 0.5, day: 1, hour: 0.75) == halfPastMidnight)
    }

    @Test("一切正常的一天：步数、桶、步速、投影（封顶）、习惯入睡与时刻表右端；投影步数换成位置 = 同一刻刷新写进快照的 û")
    func detailMatchesTheSnapshotWrittenAtTheSameInstant() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        let now = Fixture.at(day: 0, hour: 10)

        let detail = try #require(await harness.service.todayDetail(at: now))
        #expect(detail.at == now)
        #expect(detail.since == Fixture.at(day: 0, hour: 7), "今晨主睡眠结束")
        #expect(detail.buckets.count == 36)
        #expect(detail.stepsNow == 3_600)
        #expect(detail.stepRatePerMinute120 == 20, "近 120 分钟 24 桶 × 100 步 ÷ 120")
        #expect(detail.habitualBedtime == Fixture.at(day: 0, hour: 23))
        #expect(detail.forecastEnd == Fixture.at(day: 0, hour: 23))
        #expect(detail.stepCap == Fixture.ladder.stepCap)
        let projected = try #require(detail.projectedSteps)
        #expect(projected == Fixture.ladder.stepCap, "3 600 + 20 × 780 分钟 超过上限，封顶")

        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let (_, snapshot) = try await harness.latestSnapshot()
        let drawn = try #require(snapshot.base.projectedPosition)
        #expect(PositionMapper.position(ladder: Fixture.ladder, steps: projected).bitPattern == drawn.bitPattern)
        #expect(snapshot.weatherTimeline.allSatisfy { $0.at <= detail.forecastEnd })
    }

    @Test("After midnight the day still heads for the evening just gone: no steps are counted on to the next one")
    func afterMidnightNothingIsProjected() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 210, steps: 30, heartRate: 62)
        let detail = try #require(await harness.service.todayDetail(at: Fixture.at(day: 1, hour: 0.5)))
        #expect(detail.habitualBedtime == Fixture.at(day: 0, hour: 23))
        #expect(detail.projectedSteps == detail.stepsNow, "the bedtime has passed")
    }

    @Test("只读：不写快照、不推进识别状态、不 reload、不落 degraded")
    func todayDetailIsReadOnly() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)

        _ = try #require(await harness.service.todayDetail(at: Fixture.at(day: 0, hour: 10)))
        #expect(try await harness.store.latestSceneSnapshot() == nil)
        #expect(ActivityRecognitionStore(defaults: harness.defaults).load().lastProcessedBucketStart == nil)
        #expect(await harness.reloader.reloadCount == 0)
        #expect(try await harness.store.events(kind: EventLogEntry.degradedKind).isEmpty)
    }

    @Test("设备锁定：nil（不读 HealthKit）；还没有结算：照给（参照阶梯的上限、当地零点起）")
    func lockedAndUnsettled() async throws {
        let locked = try await SceneServiceTests.Harness(protectedDataAvailable: { false })
        try await locked.seedNormalDay()
        #expect(await locked.service.todayDetail(at: Fixture.at(day: 0, hour: 10)) == nil)

        let fresh = try await SceneServiceTests.Harness()
        await fresh.setBuckets(from: Fixture.at(day: 0, hour: 0), count: 12, steps: 50, heartRate: nil)
        let detail = try #require(await fresh.service.todayDetail(at: Fixture.at(day: 0, hour: 10)))
        #expect(detail.since == Fixture.calendar.startOfDay(for: Fixture.at(day: 0, hour: 10)), "没有今晨主睡眠：当地零点")
        #expect(detail.stepsNow == 600)
        #expect(detail.stepCap == (try SceneInputsBuilder.referenceLadder(totalSleepTime: nil)).stepCap)
        #expect(detail.habitualBedtime == nil && detail.projectedSteps == nil, "没有睡眠记录：没有习惯入睡，不外推")
        #expect(detail.forecastEnd == Fixture.at(day: 0, hour: 6 + SceneConstants.Forecast.steadyWakeHours), "没有起床与心率：06:00 起 16 小时")
    }
}
