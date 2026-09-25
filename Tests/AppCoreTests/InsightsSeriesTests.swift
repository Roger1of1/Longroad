import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 图表序列的服务侧（阶段 7 Task 23）：按库读、交给 `SeriesInputsAssembler` → `MetricSeriesBuilder`；序列的带与引擎当日的判定同一口径
///（收口闸的接缝「序列的带 ↔ 引擎当日带」）；窗截到 400 天。真实引擎、内存库、串行。
@Suite("InsightsService.series：按库组装、与引擎同一口径的带", .serialized)
struct InsightsSeriesTests {

    /// 第 d 天（`Fixture` 的日，+8 h）的一夜：HRV 慢波动、RHR / 呼吸率 / 皮温轻微起伏（不够触发急性规则）。
    private static func seed(_ store: VitalsStore, days: ClosedRange<Int>) async throws {
        for day in days {
            let cycle = Fixture.cycle(startDay: day, id: "c\(day)", isOpen: day == days.upperBound)
            let start = cycle.start
            let sleep = SleepRecord(
                sleepID: SleepID("s\(day)"), start: start, end: start.addingTimeInterval(8 * 3_600), timezoneOffset: Fixture.offset,
                isNap: false, scoreState: .scored, totalSleepTime: 7 * 3_600 + Double(day % 5) * 300, remTime: 5_400, slowWaveTime: 5_400,
                awakeTime: 1_800, respiratoryRate: 14 + Double(day % 3) * 0.2, sleepNeeded: 7.5 * 3_600, updatedAt: start
            )
            let fetched = start.addingTimeInterval(9 * 3_600)
            _ = try await store.ingest(cycle: cycle, fetchedAt: fetched)
            _ = try await store.ingest(sleep: sleep, fetchedAt: fetched)
            _ = try await store.ingest(recovery: RecoveryRecord(
                cycleID: cycle.cycleID, sleepID: sleep.sleepID, scoreState: .scored, userCalibrating: false,
                restingHeartRate: 52 + Double(day % 4) * 0.5, hrvRMSSD: 60 * exp(0.15 * sin(Double(day) / 4)),
                spo2Percentage: 95 + Double(day % 3) * 0.5, skinTempCelsius: 33.4 + Double(day % 5) * 0.04, updatedAt: fetched
            ), fetchedAt: fetched)
            _ = try await store.ingest(appleDaily: AppleDailyRecord(
                cycleID: cycle.cycleID, windowStart: sleep.end, windowEnd: sleep.end.addingTimeInterval(16 * 3_600),
                steps: 7_000 + Double(day % 7) * 300, walkingSpeed: 1.25, vo2Max: day % 6 == 0 ? 42 : nil, standHours: 10,
                heartSampleCount: 150, fetchedAt: fetched, zeroStepHeartRate: 60 + Double(day % 4)
            ), fetchedAt: fetched)
        }
    }

    private static let profile = UserProfile(sex: .female, ageYears: 38, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    private func harness() async throws -> (store: VitalsStore, engine: EngineService, service: InsightsService) {
        let store = try Fixture.makeStore()
        try await Self.seed(store, days: -129...0)
        let engine = EngineService(
            store: store, profile: Self.profile, seed: 5, now: { Fixture.at(day: 0, hour: 8) },
            engine: EngineRunnerDriver(calibrationSimulations: 200)
        )
        _ = try await engine.run(upTo: CycleID("c0"), forceReplay: true)
        let service = InsightsService(
            store: store,
            sources: InsightsSources(
                relabels: { await engine.currentRelabels() }, crossSource: { nil }, hardwareChanges: { [] },
                baselineOptions: BaselineOptions.forProfile(Self.profile)
            ),
            preferences: makeDefaults(), now: { Fixture.at(day: 0, hour: 8) }
        )
        return (store, engine, service)
    }

    private static func day(_ index: Int) -> LocalDay {
        LocalDay(date: Fixture.at(day: index, hour: 12), calendar: Fixture.calendar)
    }

    @Test("序列的带 ↔ 引擎当日的判定：HRV 的 7 日线落在带的哪一侧 = 引擎的带位置；睡眠 RHR、呼吸率、皮温的（值 − 带中心）换算成 z = 引擎的基线 z（皮温含女性刻度下限）")
    func bandsMatchEngine() async throws {
        let (store, _, service) = try await harness()
        let outputs = DailyReportAssembler.latestOutputs(in: try await store.events(kind: EngineService.engineRunEventKind))
        let byDay = Dictionary(outputs.values.map { output -> (LocalDay, DailyEngineOutput) in
            (Self.day((Int(output.cycleID.rawValue.dropFirst()) ?? 0) - 1), output)
        }, uniquingKeysWith: { _, later in later })
        let days = Self.day(-60)...Self.day(-1)

        let hrv = try #require(await service.series(.hrv, days: days))
        var compared = 0
        for point in hrv.points {
            guard let output = byDay[point.day], output.band != .unavailable, let band = point.band, let rolling = point.rolling7 else { continue }
            let position: BandPosition = rolling > band.upperBound ? .above : (rolling < band.lowerBound ? .below : .within)
            #expect(position == output.band, "\(point.day)")
            if let engineMean = output.swcRolling7Mean { #expect(abs(engineMean - rolling) < 1e-12) }
            compared += 1
        }
        #expect(compared >= 50)
        #expect(Set(hrv.points.compactMap { byDay[$0.day]?.band }).count >= 2, "档位真的走动")

        typealias B = EngineParameters.Baseline
        for (metric, channel) in [(MetricID.sleepingHeartRate, AcuteChannel.sleepRHR), (.respiratoryRate, .respiratoryRate), (.skinTemperature, .skinTemp)] {
            let series = try #require(await service.series(metric, days: days))
            var checked = 0
            for point in series.points {
                guard let z = byDay[point.day]?.baselineZ[channel], let value = point.value, let band = point.band else { continue }
                let center = (band.lowerBound + band.upperBound) / 2
                let half = (band.upperBound - band.lowerBound) / 2
                let scale = half * B.madToSigma / B.typicalRangeMADMultiplier
                #expect(abs((value - center) / scale - z) < 1e-9, "\(metric) \(point.day)")
                checked += 1
            }
            #expect(checked >= 50, "\(metric)")
        }
    }

    @Test("服务读口：每个指标都建得出、窗截到 400 天、Apple 的指标按起床日、VO2 取日聚合里的估计")
    func serviceReads() async throws {
        let (_, _, service) = try await harness()
        for metric in MetricID.allCases {
            let series = try #require(await service.series(metric, days: Self.day(-30)...Self.day(-1)), "\(metric)")
            #expect(series.points.count == 30)
        }
        let long = try #require(await service.series(.steps, days: Self.day(-900)...Self.day(-1)))
        #expect(long.points.count == InsightsService.maximumSeriesDays && long.days.upperBound == Self.day(-1))
        let steps = try #require(await service.series(.steps, days: Self.day(-10)...Self.day(-1)))
        // 第 d 天周期的白天（第 d 天起床）→ 起床日 = 第 d 天；第 −1 天写的是 7000 + (−1 % 7) × 300。
        #expect(steps.points.last?.value == 6_700)
        let vo2 = try #require(await service.series(.cardioFitness, days: Self.day(-12)...Self.day(-1)))
        #expect(vo2.points.filter { $0.value != nil }.count == 2)
    }
}
