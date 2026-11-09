import Foundation
import HealthKitSource
import SceneEngine
import Storage
import Synchronization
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

    // MARK: - LP3: issued forecasts through the real write path

    private static func issued(_ store: VitalsStore) async throws -> [IssuedForecast] {
        let events: [EventLogSnapshot] = try await store.events(kind: IssuedForecast.eventKind)
        return try events.map { try CanonicalJSON.decode(IssuedForecast.self, from: $0.detail) }
    }

    @Test("LP3: a written snapshot issues its +60 min forecast once per 30-minute slot; recalibration inside the slot changes nothing; the next slot records the new parameters")
    func issuedForecastOncePerSlot() async throws {
        let harness = try await SceneServiceTests.Harness(forecastParameters: { ForecastCalibrationState.load(from: $0).parameters })
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)

        // 10:00 starts a slot (Fixture.day0 is a multiple of 1,800 s).
        try await harness.service.refreshAfterSettlement()
        let (row, snapshot) = try await harness.latestSnapshot()
        let events: [EventLogSnapshot] = try await harness.store.events(kind: IssuedForecast.eventKind)
        #expect(events.count == 1)
        #expect(events.first?.cycleID == row.cycleID)
        let first = try #require(try await Self.issued(harness.store).first)
        let issuedAt = Fixture.at(day: 0, hour: 10)
        #expect(first.issuedAt == issuedAt)
        #expect(events.first?.recordedAt == issuedAt)
        #expect(first.issueSlot == IssuedForecast.slot(of: issuedAt))
        #expect(first.targetTime == issuedAt.addingTimeInterval(3_600))
        #expect(first.predictedWeather == SceneTimelineBuilder.parameters(at: first.targetTime, snapshot: snapshot).weather)
        #expect(first.predictedBand == ForecastRatingBand(weather: first.predictedWeather))
        #expect(first.shownWeather == SceneTimelineBuilder.parameters(at: issuedAt, snapshot: snapshot).weather)
        #expect(first.parameters == .initial)
        #expect(first.inputs.wakeSource == .mainSleep)
        #expect(first.inputs.wakeTime == Fixture.at(day: 0, hour: 7))

        // Recalibrate and refresh inside the same slot (10:10): a new snapshot, but no new record and the first one unchanged.
        try ForecastCalibrationState(parameters: Self.calibrated, lastRunAt: Fixture.at(day: 0, hour: 8)).save(to: harness.defaults)
        harness.clock.advance(by: 600)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(try await harness.latestSnapshot().row.generatedAt == issuedAt.addingTimeInterval(600))
        #expect(try await Self.issued(harness.store) == [first])

        // The next slot (10:40): a second record, issued with the calibrated parameters.
        harness.clock.advance(by: 1_800)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let records = try await Self.issued(harness.store)
        #expect(records.count == 2)
        #expect(records.first == first)
        #expect(records.last?.issueSlot == first.issueSlot + 1)
        #expect(records.last?.parameters == Self.calibrated)
    }

    @Test("LP3: a refresh the erasure fence refuses writes no snapshot and no issued forecast")
    func issuedForecastFenced() async throws {
        let harness = try await SceneServiceTests.Harness(writeFence: ErasureWriteFence(erasurePending: { true }))
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        await #expect(throws: AppCoreError.erasureFenced) { try await harness.service.refreshAfterSettlement() }
        #expect(try await harness.store.latestSceneSnapshot() == nil)
        #expect(try await harness.store.events(kind: IssuedForecast.eventKind).isEmpty)
    }

    @Test("LP3: an erasure that starts after the snapshot is admitted but before the record append keeps the snapshot and writes no issued forecast")
    func issuedForecastFencedAfterSnapshot() async throws {
        let pending = PendingAfterCalls()
        let harness = try await SceneServiceTests.Harness(writeFence: ErasureWriteFence(erasurePending: { pending.check() }))
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)

        // 10:00, unfenced: HR_base cache write, snapshot, record. 10:10, same slot: the baseline is cached, so the fence is asked
        // twice (snapshot admit, then record admit).
        try await harness.service.refreshAfterSettlement()
        harness.clock.advance(by: 600)
        let before = pending.calls
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let perRefresh = pending.calls - before
        #expect(perRefresh == 2, "premise: snapshot admit, then record admit")
        #expect(try await Self.issued(harness.store).count == 1)

        // 10:40, next slot: admit the snapshot, refuse the record (this refresh's last fence call).
        pending.refuse(fromCall: pending.calls + perRefresh)
        harness.clock.advance(by: 1_800)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        #expect(try await harness.latestSnapshot().row.generatedAt == Fixture.at(day: 0, hour: 10).addingTimeInterval(2_400),
                "the snapshot was admitted")
        #expect(try await Self.issued(harness.store).count == 1, "the record asks the same fence: nothing for the 10:40 slot")
    }

    /// What the store held at each widget reload (D2's order test).
    private actor ReloadLog {
        private(set) var issuedAtReload: [Int] = []

        func add(_ count: Int) {
            issuedAtReload.append(count)
        }
    }

    @Test("D2: the widget reload goes out before the issued forecast (and its C1 shadow) is written; the forecast is still written")
    func reloadBeforeIssuedForecast() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        let store = harness.store
        let log = ReloadLog()
        await harness.reloader.setOnReload {
            let count = (try? await store.events(kind: IssuedForecast.eventKind).count) ?? -1
            await log.add(count)
        }
        try await harness.service.refreshAfterSettlement()
        #expect(await log.issuedAtReload == [0], "the reload came first")
        #expect(try await Self.issued(store).count == 1, "and the forecast was recorded after it")

        // A position refresh in the next slot: the same order.
        harness.clock.advance(by: 1_800)
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 42, steps: 400, heartRate: 62)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let reloads = await log.issuedAtReload
        if reloads.count == 2 {
            #expect(reloads == [0, 1], "the second reload came before the second record")
        }
        #expect(try await Self.issued(store).count == 2)
    }

    @Test("LP3: the recorded wake source follows the wake-time order: main sleep, first heart-rate bucket, 06:00 clock fallback")
    func issuedForecastWakeSource() {
        let withHeartRate = [ActivityBucket(start: Fixture.at(day: 0, hour: 8), steps: 100, heartRate: 70)]
        let withoutHeartRate = [ActivityBucket(start: Fixture.at(day: 0, hour: 7.5), steps: 100, heartRate: nil)]
        let mainSleep = Fixture.sleep(endDay: 0)
        #expect(SceneService.forecastWakeSource(mainSleep: mainSleep, buckets: withHeartRate) == .mainSleep)
        #expect(SceneService.forecastWakeSource(mainSleep: mainSleep, buckets: []) == .mainSleep)
        #expect(SceneService.forecastWakeSource(mainSleep: nil, buckets: withoutHeartRate + withHeartRate) == .firstHeartRate)
        #expect(SceneService.forecastWakeSource(mainSleep: nil, buckets: withoutHeartRate) == .clockFallback)
        #expect(SceneService.forecastWakeSource(mainSleep: nil, buckets: []) == .clockFallback)
    }

    // MARK: - LP1: daytime sleep through the real data path (SceneEngine 3.8.0)

    /// `inputs` without daytime sleep: what the pre-LP1 forecast (3.7.0 and earlier) would have used.
    static func napless(_ inputs: ForecastInputs) -> ForecastInputs {
        ForecastInputs(
            episodes: inputs.episodes, wakeTime: inputs.wakeTime, habitualWakeSecondsOfDay: inputs.habitualWakeSecondsOfDay,
            lastWorkoutEnd: inputs.lastWorkoutEnd, lastWorkoutIntensity: inputs.lastWorkoutIntensity,
            timezoneOffset: inputs.timezoneOffset, usesSteadyStateStart: inputs.usesSteadyStateStart, travel: inputs.travel
        )
    }

    /// A 90-minute nap 14:00–15:30 on day 0.
    static let nap: SleepRecord = Fixture.sleep(endDay: 0, wakeHour: 15.5, hours: 1.5, id: "nap", isNap: true)

    @Test("LP1: a nap in the store reaches the rating inputs, the snapshot timeline and the issued forecast, issued at the clock time")
    func storedNapReachesForecastAndTimeline() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 108, steps: 100, heartRate: 62)
        _ = try await harness.store.ingest(sleep: Self.nap, fetchedAt: Fixture.at(day: 0, hour: 15.6))
        let issued = Fixture.at(day: 0, hour: 16)
        harness.clock.set(issued)
        try await harness.service.refreshAfterSettlement()

        // `currentForecastInputs()` (rating path): issued at the clock time; availability = the store-read time.
        let inputs = try #require(await harness.service.currentForecastInputs())
        let observed = try #require(inputs.daytimeSleep, "the nap in the store enters as daytime sleep")
        #expect(observed.issuedAt == issued)
        #expect(observed.episodes == [ObservedSleepEpisode(start: Self.nap.start, end: Self.nap.end, availableAt: issued)])

        // `loadContext` (refresh path): the drawn timeline is the nap-aware one, not the pre-LP1 one.
        let aware = Self.expectedTimeline(inputs: inputs, parameters: .initial)
        let plain = Self.expectedTimeline(inputs: Self.napless(inputs), parameters: .initial)
        #expect(aware != plain, "premise: the nap changes the weather timeline")
        #expect(try await harness.latestSnapshot().snapshot.weatherTimeline == aware)

        // LP3 with LP1: the forecast this snapshot issued counts the nap by the same issue-time rule.
        let record = try #require(try await Self.issued(harness.store).last)
        #expect(record.issuedAt == issued)
        #expect(record.inputs.sleepEpisodesAfterWake == 1)
        #expect(record.inputs.latestDaytimeSleepEnd == Self.nap.end)
    }

    @Test("LP1: a label recorded before a delayed nap import keeps its inputs; forecasts issued after the import use the nap")
    func labelRecordedBeforeDelayedImport() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 132, steps: 100, heartRate: 62)
        // The nap has happened but is not in the store yet; a check-in at 16:00 records a label.
        let checkIn = Fixture.at(day: 0, hour: 16)
        harness.clock.set(checkIn)
        let sceneService = harness.service
        let recorder = ForecastLabelRecorder(store: harness.store, inputs: { await sceneService.currentForecastInputs() })
        let before = try #require(await harness.service.currentForecastInputs())
        #expect(before.daytimeSleep == nil)
        await recorder.record(checkInFeel: 3, energy: 3, referenceTime: checkIn, at: checkIn)

        // The nap arrives at 18:00 (for example the next WHOOP poll).
        _ = try await harness.store.ingest(sleep: Self.nap, fetchedAt: Fixture.at(day: 0, hour: 18))
        harness.clock.set(Fixture.at(day: 0, hour: 18))

        let events = try await harness.store.events(kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind)
        let labels = try events.map { try CanonicalJSON.decode(ForecastLabel.self, from: $0.detail) }
        #expect(labels.count == 2, "LP2: an energy label and a feeling label")
        #expect(labels.allSatisfy { $0.inputs == before }, "the labels keep what the app knew at 16:00")
        let after = try #require(await harness.service.currentForecastInputs())
        #expect(after.daytimeSleep?.episodes.map(\.end) == [Self.nap.end])
        #expect(after.daytimeSleep?.issuedAt == Fixture.at(day: 0, hour: 18))
    }
}

/// Counts the erasure fence's pending checks and answers true from call `refuseFrom` on (nil = never), so a test can let the
/// snapshot save through and refuse the issued-forecast record that follows it in the same refresh.
private final class PendingAfterCalls: Sendable {
    private struct State {
        var calls = 0
        var refuseFrom: Int?
    }

    private let state = Mutex(State())

    var calls: Int { state.withLock { $0.calls } }

    func refuse(fromCall index: Int) {
        state.withLock { $0.refuseFrom = index }
    }

    func check() -> Bool {
        state.withLock { current -> Bool in
            current.calls += 1
            guard let from = current.refuseFrom else { return false }
            return current.calls >= from
        }
    }
}
