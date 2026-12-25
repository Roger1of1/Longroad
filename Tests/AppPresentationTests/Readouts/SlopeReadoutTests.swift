import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// 坡度读数：ln → ms、平常范围的退路、在不在范围、「还没有」的三种原因、「since」（调研地图 map-ports-coverage 第 4.1、5.1 节）。
@Suite("Readouts：坡度 SlopeReadout")
struct SlopeReadoutTests {

    private static func reading(_ state: SlopeReadout.State) -> SlopeReadout? {
        if case .reading(let readout) = state { return readout }
        return nil
    }

    @Test("ln → ms：7 夜均值与平常范围按 exp 换回毫秒（几何均值），档与坡同画面的映射")
    func convertsLnBandToMilliseconds() throws {
        let report = ReadoutFixtures.report(tier: .recover, confidence: .medium, milliseconds: 34, band: 41...55, bandPosition: -1.6)
        let readout = try #require(Self.reading(SlopeReadout.make(report: report, sceneIsDashed: false, firstRun: false)))
        #expect(readout.tier == .recover && readout.slope == .recover)
        #expect(abs(try #require(readout.milliseconds) - 34) < 1e-9)
        let range = try #require(readout.usualRange)
        #expect(abs(range.lowerBound - 41) < 1e-9 && abs(range.upperBound - 55) < 1e-9)
        #expect(readout.bandWord == .below)
        #expect(!readout.isSDNN)
    }

    @Test("报告还没补齐带（afterSettlement 之前）：退回序列最近一夜的带；SDNN 的夜标 SDNN")
    func usesSeriesBandWhenReportNotEnriched() throws {
        let report = ReadoutFixtures.report(milliseconds: 46, band: nil, bandPosition: nil)
        let fallback = log(40.0)...log(52.0)
        let readout = try #require(Self.reading(SlopeReadout.make(
            report: report, sceneIsDashed: false, firstRun: false, bandFallback: fallback, hrvMeasure: .sdnn
        )))
        let range = try #require(readout.usualRange)
        #expect(abs(range.lowerBound - 40) < 1e-9 && abs(range.upperBound - 52) < 1e-9)
        #expect(readout.bandWord == .within, "没有带位置时按值与范围比")
        #expect(readout.isSDNN)
    }

    @Test("在不在平常范围：带位置 < −1 低于、> +1 高于、±1 含端点算在内；没有带位置时按值比（端点算在内）")
    func bandWordByPosition() {
        let cases: [(Double, SlopeReadout.BandWord)] = [(-1.01, .below), (-1, .within), (0, .within), (1, .within), (1.2, .above)]
        for (position, word) in cases {
            #expect(SlopeReadout.bandWord(position: position, value: nil, range: nil) == word, "\(position)")
        }
        #expect(SlopeReadout.bandWord(position: nil, value: 41, range: 41...55) == .within)
        #expect(SlopeReadout.bandWord(position: nil, value: 40.9, range: 41...55) == .below)
        #expect(SlopeReadout.bandWord(position: nil, value: 55.1, range: 41...55) == .above)
        #expect(SlopeReadout.bandWord(position: nil, value: nil, range: 41...55) == nil)
        #expect(SlopeReadout.bandWord(position: .nan, value: 46, range: 41...55) == .within, "带位置非有限时按值比")
    }

    @Test("还没有：首跑 → firstData；没有今天的报告、等打分、没有睡眠记录、画面虚线 → lastNight；出行等 → notAssessed(原因)")
    func waitReasons() {
        #expect(SlopeReadout.make(report: ReadoutFixtures.report(), sceneIsDashed: false, firstRun: true) == .waiting(.firstData))
        #expect(SlopeReadout.make(report: nil, sceneIsDashed: false, firstRun: false) == .waiting(.lastNight))
        let awaiting = ReadoutFixtures.report(tier: nil, haze: .full([.awaitingScore]), confidence: nil)
        #expect(SlopeReadout.make(report: awaiting, sceneIsDashed: true, firstRun: false) == .waiting(.lastNight))
        let noSleep = ReadoutFixtures.report(tier: nil, haze: .full([.noSleepRecord, .watchWearLow]), confidence: nil)
        #expect(SlopeReadout.make(report: noSleep, sceneIsDashed: true, firstRun: false) == .waiting(.lastNight))
        let travel = ReadoutFixtures.report(tier: nil, haze: .full([.travelNotAssessed]), confidence: nil)
        #expect(SlopeReadout.make(report: travel, sceneIsDashed: true, firstRun: false) == .waiting(.notAssessed(.travelNotAssessed)))
        let thin = ReadoutFixtures.report(tier: nil, haze: .full([.watchWearLow, .weekWindowThin]), confidence: nil)
        #expect(SlopeReadout.make(report: thin, sceneIsDashed: true, firstRun: false) == .waiting(.notAssessed(.weekWindowThin)),
                "只看让坡度不评估的原因")
        // 报告是好的，但画面虚线（新周期待结算、陈旧）：画面是裁判。
        #expect(SlopeReadout.make(report: ReadoutFixtures.report(), sceneIsDashed: true, firstRun: false) == .waiting(.lastNight))
        // 只是小人线稿（haze 部分）：坡度照常。
        let partial = ReadoutFixtures.report(haze: .partial([.bodyAgeCalibrating]))
        #expect(Self.reading(SlopeReadout.make(report: partial, sceneIsDashed: false, firstRun: false)) != nil)
    }

    /// Until later on 25 December 2026 Home's cell said "Waiting" for all of them.
    @Test("A missing reading is \"waiting\" only while last night is on its way, \"learning\" until the usual is known, else no reading")
    func whatAMissingReadingIsCalled() {
        #expect(SlopeReadout.Wait.lastNight.kind == .waiting)
        #expect(SlopeReadout.Wait.firstData.kind == .learning)
        for reason in HazeReason.allCases {
            let expected: SlopeReadout.Wait.Kind = reason == .bandNotEstablished ? .learning : .noReading
            #expect(SlopeReadout.Wait.notAssessed(reason).kind == expected, "\(reason)")
        }
        // Through the reports: a night still awaited is waited for in the first weeks and on a trip too.
        func kind(_ reasons: [HazeReason]) -> SlopeReadout.Wait.Kind? {
            let report = ReadoutFixtures.report(tier: nil, haze: .full(reasons), confidence: nil)
            guard case .waiting(let wait) = SlopeReadout.make(report: report, sceneIsDashed: true, firstRun: false) else { return nil }
            return wait.kind
        }
        #expect(kind([.awaitingScore, .bandNotEstablished]) == .waiting && kind([.noSleepRecord, .travelNotAssessed]) == .waiting)
        #expect(kind([.bandNotEstablished, .bodyAgeCalibrating]) == .learning)
        #expect(kind([.travelNotAssessed]) == .noReading && kind([.unscorable, .bandNotEstablished]) == .noReading)
    }

    @Test("since：同一显示档往前数到最早一份的醒来日；不可评估的日子跳过不打断；遇到不同档即停")
    func sinceSkipsHazeDaysAndStopsAtTierChange() throws {
        let today = ReadoutFixtures.today
        func report(_ offset: Int, _ tier: StatusTier?, haze: Haze = .clear) -> DailyReport {
            let day = today.adding(days: offset - 1)
            return ReadoutFixtures.report(day: day, wakeDay: day.adding(days: 1), tier: tier, haze: haze)
        }
        let current = report(0, .steady)
        let reports = [
            report(-6, .care), report(-5, .steady), report(-4, nil, haze: .full([.awaitingScore])), report(-3, .steady),
            report(-2, .steady), report(-1, nil, haze: .full([.travelNotAssessed])), current,
        ]
        #expect(SlopeReadout.since(reports, current: current) == today.adding(days: -5), "跨过两天不可评估的，停在 care 之后")
        #expect(SlopeReadout.since([current], current: current) == today, "只有今天：since 今天")
        let changed = [report(-1, .care), current]
        #expect(SlopeReadout.since(changed, current: current) == today)
        let hazy = report(0, nil, haze: .full([.awaitingScore]))
        #expect(SlopeReadout.since(reports, current: hazy) == nil, "今天不可评估：没有 since")
    }

    @Test("since 用醒来日标：旧报告没有醒来日按夜锚点日 + 1")
    func sinceUsesWakeDayForLabel() {
        let today = ReadoutFixtures.today
        let current = ReadoutFixtures.report(day: today.adding(days: -1), wakeDay: nil, tier: .go)
        let earlier = ReadoutFixtures.report(day: today.adding(days: -3), wakeDay: nil, tier: .go)
        #expect(SlopeReadout.since([earlier, current], current: current) == today.adding(days: -2))
    }

    @Test("28 夜图：点是 ms、均线与带从 ln 取 exp，离群或不进基线的夜打标")
    func chartConvertsUnits() throws {
        let day = ReadoutFixtures.today
        let flagged = SeriesPoint.logarithmic(
            day: day, value: 42, rolling7: log(44.0), band: log(38.0)...log(52.0), uncertainty: nil, outlier: .extremeInnovation,
            excludedFromBaseline: false, source: .whoop, deviceEpoch: 0, annotationIDs: [], hrvMeasure: .sdnn
        )
        let missing = SeriesPoint(
            day: day.adding(days: 1), value: nil, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil,
            excludedFromBaseline: false, source: nil, deviceEpoch: 0, annotationIDs: []
        )
        let series = MetricSeries(
            metric: .hrv, style: MetricStyleCatalog.style(for: .hrv), days: day...day.adding(days: 1), points: [flagged, missing],
            annotations: [],
            summary: SeriesSummary(latestWeekMean: nil, previousFourWeekMean: nil, change: nil, verdict: .notEnoughChangeToCall, validDays: 1, coverage: 0.5)
        )
        let nights = SlopeReadout.chart(series)
        #expect(nights.count == 2)
        #expect(nights[0].milliseconds == 42 && nights[0].isFlagged)
        #expect(abs(try #require(nights[0].rolling7) - 44) < 1e-9)
        let band = try #require(nights[0].usualRange)
        #expect(abs(band.lowerBound - 38) < 1e-9 && abs(band.upperBound - 52) < 1e-9)
        #expect(nights[1].milliseconds == nil && nights[1].usualRange == nil && !nights[1].isFlagged)
        #expect(SlopeReadout.latestBand(series) == flagged.band)
        #expect(SlopeReadout.latestMeasure(series) == .sdnn)
        #expect(SlopeReadout.latestBand(nil) == nil && SlopeReadout.latestMeasure(nil) == nil)
    }

    @Test("28-night chart: the 7-night line breaks at every nil night instead of bridging a device or measure switch (LP5 G7)")
    func lineRunsBreakAtGaps() {
        let day = ReadoutFixtures.today
        func nights(_ values: [Double?]) -> [SlopeReadout.ChartNight] {
            values.indices.map { index in
                SlopeReadout.ChartNight(
                    day: day.adding(days: index - values.count + 1), milliseconds: values[index], rolling7: values[index],
                    usualRange: nil, isFlagged: false
                )
            }
        }
        #expect(SlopeReadout.lineRuns(nights([60, 60, nil, nil, 33, 33, 33])) == [[0, 1], [4, 5, 6]])
        #expect(SlopeReadout.lineRuns(nights([60, 60, 60])) == [[0, 1, 2]])
        #expect(SlopeReadout.lineRuns(nights([60, 60, nil, nil])) == [[0, 1]], "a series ending on a gap has no run at the latest night")
        #expect(SlopeReadout.lineRuns(nights([nil, 33, nil, 33])) == [[1], [3]])
        #expect(SlopeReadout.lineRuns(nights([nil, nil])).isEmpty)
        #expect(SlopeReadout.lineRuns([]).isEmpty)
    }
}
