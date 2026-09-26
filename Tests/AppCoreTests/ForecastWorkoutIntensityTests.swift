import Foundation
import HealthKitSource
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 精神预报「最近一次运动」的类别（阶段 7 Task 26，裁定 R-P7-32、R-P7-F3）：`SceneInputsBuilder.lastWorkoutIntensity` 与场景服务的接线。
@Suite("预报输入：最近一次运动的类别（长 ≥ 60 分钟或 zone 4–5 ≥ 10 分钟）", .serialized)
struct ForecastWorkoutIntensityTests {

    static func apple(_ id: String, start: Double, end: Double, zones: [TimeInterval] = []) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("apple:\(id)"), start: Fixture.at(day: 0, hour: start), end: Fixture.at(day: 0, hour: end),
            sport: "running", strain: nil, zoneDurations: zones, source: .appleWatch
        )
    }

    static func whoop(_ id: String, start: Double, end: Double, zones: [TimeInterval]) -> WhoopWorkoutRecord {
        WhoopWorkoutRecord(
            workoutID: WorkoutID(id), start: Fixture.at(day: 0, hour: start), end: Fixture.at(day: 0, hour: end), timezoneOffset: Fixture.offset,
            sportName: "running", sportID: nil, scoreState: .scored, strain: 11, averageHeartRate: 150, maxHeartRate: 178, kilojoule: nil,
            percentRecorded: 100, distanceMeter: nil, altitudeGainMeter: nil, altitudeChangeMeter: nil, zoneDurations: zones,
            updatedAt: Fixture.at(day: 0, hour: end + 0.5)
        )
    }

    @Test("纯函数：没有运动 → nil；识别到的运动没有记录盖住 → 一般；盖住它的记录长或高强度 → 长或高强度")
    func classifiesTheSessionCoveringTheEnd() {
        let end = Fixture.at(day: 0, hour: 9)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [], lastWorkoutEnd: nil) == nil)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [], lastWorkoutEnd: end) == .general, "只被活动识别看到：时长不可知")
        // 60 分钟整：长。59 分钟：一般。
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [Self.apple("a", start: 8, end: 9)], lastWorkoutEnd: end) == .longOrHard)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [Self.apple("a", start: 8 + 1.0 / 60, end: 9)], lastWorkoutEnd: end) == .general)
        // 识别到的结束晚 25 分钟（整理活动、退出宽限）：同一次；晚 31 分钟：另一次（类别不可知）。
        let long = Self.apple("a", start: 7.5, end: 8.75)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [long], lastWorkoutEnd: Fixture.at(day: 0, hour: 8.75 + 25.0 / 60)) == .longOrHard)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [long], lastWorkoutEnd: Fixture.at(day: 0, hour: 8.75 + 31.0 / 60)) == .general)
        // 识别在记录中途就判了结束（记录更晚结束时 lastWorkoutEnd 取记录的结束；这里只看盖住）。
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [long], lastWorkoutEnd: Fixture.at(day: 0, hour: 8)) == .longOrHard)
        // 高强度：30 分钟的 Apple 锻炼没有区间，同一次训练的 WHOOP 记录 zone 4–5 = 12 分钟 → 高强度（回退 WHOOP 区间）。
        let shortApple = Self.apple("b", start: 8.5, end: 9)
        let whoopZones: [TimeInterval] = [0, 300, 300, 300, 420, 300]
        let whoopRecord = Self.whoop("w", start: 8.5, end: 9, zones: whoopZones).workoutRecord
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [shortApple], lastWorkoutEnd: end) == .general)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [shortApple, whoopRecord], lastWorkoutEnd: end) == .longOrHard)
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [whoopRecord, shortApple], lastWorkoutEnd: end) == .longOrHard, "与顺序无关")
        // Apple 自己的区间可用时先看它：zone 4–5 只有 5 分钟 → 一般（不回退）。
        let appleWithZones = Self.apple("c", start: 8.5, end: 9, zones: [0, 600, 600, 300, 200, 100])
        #expect(SceneInputsBuilder.lastWorkoutIntensity(workouts: [appleWithZones, whoopRecord], lastWorkoutEnd: end) == .general)
        // 早上一次长的、之后另一次短的：最近一次（短的）定类别。
        #expect(SceneInputsBuilder.lastWorkoutIntensity(
            workouts: [Self.apple("long", start: 6, end: 7.5), Self.apple("short", start: 11, end: 11.5)],
            lastWorkoutEnd: Fixture.at(day: 0, hour: 11.5)
        ) == .general)
    }

    @Test("场景服务：Apple 长锻炼（识别结束晚 10 分钟）→ 长；库里 WHOOP 的高强度区间也算；锁屏时只看 WHOOP")
    func sceneServiceCarriesIntensity() async throws {
        let unlocked = TestFlag(true)
        let harness = try await SceneServiceTests.Harness(protectedDataAvailable: { unlocked.isOn })
        try await harness.seedNormalDay()
        var recognition = ActivityRecognitionStore(defaults: harness.defaults).load()
        recognition.state.lastExerciseEnd = Fixture.at(day: 0, hour: 9 + 10.0 / 60)
        ActivityRecognitionStore(defaults: harness.defaults).save(recognition)

        // 没有任何记录盖住识别到的结束：一般。
        let recognizedOnly = try #require(await harness.service.currentForecastInputs())
        #expect(recognizedOnly.lastWorkoutEnd == Fixture.at(day: 0, hour: 9 + 10.0 / 60))
        #expect(recognizedOnly.lastWorkoutIntensity == .general)

        // Apple 锻炼 07:54–09:00（66 分钟）：长。
        await harness.querying.setWorkouts([Self.apple("run", start: 7.9, end: 9)])
        let long = try #require(await harness.service.currentForecastInputs())
        #expect(long.lastWorkoutIntensity == .longOrHard)

        // 换成 30 分钟的 Apple 锻炼 + 库里同一次的 WHOOP（zone 4–5 = 12 分钟）：高强度。
        await harness.querying.setWorkouts([Self.apple("tempo", start: 8.5, end: 9)])
        #expect(try #require(await harness.service.currentForecastInputs()).lastWorkoutIntensity == .general)
        _ = try await harness.store.ingest(
            whoopWorkout: Self.whoop("w-1", start: 8.5, end: 9, zones: [0, 300, 300, 300, 420, 300]), fetchedAt: Fixture.at(day: 0, hour: 9.6)
        )
        #expect(try #require(await harness.service.currentForecastInputs()).lastWorkoutIntensity == .longOrHard)

        // 锁屏：不读 HealthKit，WHOOP 在库里照样定类别。
        unlocked.set(false)
        let locked = try #require(await harness.service.currentForecastInputs())
        #expect(locked.lastWorkoutEnd == Fixture.at(day: 0, hour: 9 + 10.0 / 60))
        #expect(locked.lastWorkoutIntensity == .longOrHard)

        // 刷新画的时刻表与标签用的输入同一口径：长或高强度 E₀ 进 E(t)。
        unlocked.set(true)
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        try await harness.service.refreshAfterSettlement()
        let inputs = try #require(await harness.service.currentForecastInputs())
        let expected = WeatherForecaster.timeline(
            from: inputs.wakeTime, until: Fixture.at(day: 0, hour: 23), step: SceneConstants.Forecast.timelineStep,
            inputs: inputs, parameters: .initial
        )
        #expect(try await harness.latestSnapshot().snapshot.weatherTimeline == expected)
    }
}
