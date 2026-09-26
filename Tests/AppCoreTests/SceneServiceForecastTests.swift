import Foundation
import HealthKitSource
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 场景服务的精神预报一侧（阶段 4 Task 11）：天气时刻表用校准后的个人参数；`currentForecastInputs()` 给自评标签用的预报输入。
@Suite("场景服务：精神预报的个人参数与预报输入（规格 10.3、阶段 4 Task 11）", .serialized)
struct SceneServiceForecastTests {

    /// 一组明显不同于初值的个人参数：θ 0.27（雨线低、8 h 典型日白天就入雨）、A₁₂ 0.12、一般锻炼 E₀ 0.35。
    static let calibrated: ForecastParameters = {
        var p = ForecastParameters.initial
        p.theta = 0.27
        p.a12 = 0.12
        p.e0General = 0.35
        return p
    }()

    /// day 0 07:00 起床、23:00 中位入睡：场景时刻表的区间。
    static func expectedTimeline(inputs: ForecastInputs, parameters: ForecastParameters) -> [WeatherTransition] {
        WeatherForecaster.timeline(
            from: inputs.wakeTime, until: Fixture.at(day: 0, hour: 23), step: SceneConstants.Forecast.timelineStep,
            inputs: inputs, parameters: parameters
        )
    }

    @Test("SceneService 用校准后的参数出天气时间线（组合根的接法：每次刷新从 App Group 读个人参数）")
    func timelineUsesCalibratedParameters() async throws {
        let harness = try await SceneServiceTests.Harness(forecastParameters: { ForecastCalibrationState.load(from: $0).parameters })
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)

        // 没校准过：规格初值。
        try await harness.service.refreshAfterSettlement()
        let inputs = try #require(await harness.service.currentForecastInputs())
        let initialTimeline = Self.expectedTimeline(inputs: inputs, parameters: .initial)
        #expect(try await harness.latestSnapshot().snapshot.weatherTimeline == initialTimeline)

        // 周任务写入个人参数后，下一次刷新就用它。
        try ForecastCalibrationState(parameters: Self.calibrated, lastRunAt: Fixture.at(day: 0, hour: 8)).save(to: harness.defaults)
        harness.clock.advance(by: 600)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let calibratedTimeline = Self.expectedTimeline(inputs: inputs, parameters: Self.calibrated)
        #expect(calibratedTimeline != initialTimeline, "前提：两组参数给出不同的时刻表")
        #expect(calibratedTimeline.contains { $0.weather == .rain && $0.at < Fixture.at(day: 0, hour: 18) }, "θ 0.27 下白天入雨")
        let snapshot = try await harness.latestSnapshot().snapshot
        #expect(snapshot.weatherTimeline == calibratedTimeline)
        let refreshedAt = Fixture.at(day: 0, hour: 10).addingTimeInterval(600)
        #expect(snapshot.base.weather == calibratedTimeline.last { $0.at <= refreshedAt }?.weather)
    }

    @Test("不注入参数时天气时间线与规格初值逐位相同（3.1.0 行为）")
    func defaultParametersMatchInitial() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        try await harness.service.refreshAfterSettlement()
        let inputs = try #require(await harness.service.currentForecastInputs())
        #expect(try await harness.latestSnapshot().snapshot.weatherTimeline == Self.expectedTimeline(inputs: inputs, parameters: .initial))
    }

    @Test("预报输入：今晨主睡眠定起床；与场景同一口径（睡眠段、习惯起床、时区）")
    func inputsFromMainSleep() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        let inputs = try #require(await harness.service.currentForecastInputs())
        #expect(inputs.wakeTime == Fixture.at(day: 0, hour: 7))
        #expect(!inputs.usesSteadyStateStart)
        #expect(inputs.episodes.count == 7)
        #expect(inputs.habitualWakeSecondsOfDay == 7 * 3_600)
        #expect(inputs.lastWorkoutEnd == nil)
        #expect(inputs.timezoneOffset == Fixture.offset)
    }

    @Test("预报输入：没有主睡眠时用当天第一个心率桶、S₀ 取稳态；连心率也没有 → nil（不按 06:00 兜底）")
    func inputsWithoutMainSleep() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.store.upsertSettlement(try Fixture.settlement())
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: nil)
        #expect(await harness.service.currentForecastInputs() == nil)

        await harness.setBuckets(from: Fixture.at(day: 0, hour: 8), count: 24, steps: 100, heartRate: 70)
        let inputs = try #require(await harness.service.currentForecastInputs())
        #expect(inputs.wakeTime == Fixture.at(day: 0, hour: 8))
        #expect(inputs.usesSteadyStateStart)
    }

    @Test("预报输入：锁屏时不读 HealthKit，主睡眠照样定起床；识别记下的运动结束照样带上；库里没有结算 → nil")
    func inputsWhileLockedAndWithoutSettlement() async throws {
        let unlocked = TestFlag(false)
        let harness = try await SceneServiceTests.Harness(protectedDataAvailable: { unlocked.isOn })
        #expect(await harness.service.currentForecastInputs() == nil, "没有结算")
        try await harness.seedNormalDay()
        var recognition = ActivityRecognitionStore(defaults: harness.defaults).load()
        recognition.state.lastExerciseEnd = Fixture.at(day: 0, hour: 9)
        ActivityRecognitionStore(defaults: harness.defaults).save(recognition)

        let inputs = try #require(await harness.service.currentForecastInputs())
        #expect(inputs.wakeTime == Fixture.at(day: 0, hour: 7))
        #expect(inputs.lastWorkoutEnd == Fixture.at(day: 0, hour: 9))
        #expect(await harness.querying.bucketStatisticsCalls.isEmpty)
        #expect(await harness.querying.workoutsCallCount == 0)
    }
}
