import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import VitalsCore

extension InsightsService {

    /// 图表序列的最长窗（天）：12 个月图加余量（计划 Task 23「窗 ≤ 400 天」）；更长的请求截到终点往前这么多天。
    public static let maximumSeriesDays = 400

    /// 一个指标在 `days` 上的图表序列（计划 Task 23）：读库（周期、睡眠、recovery、Apple 日聚合、结算、窗内周期最后一条 `engineRun`、报告的修订）
    /// 与引擎此刻的事后改标，交给 `SeriesInputsAssembler` → `MetricSeriesBuilder`。窗超过 400 天截到终点往前 400 天。读库失败为 nil。
    public func series(_ metric: MetricID, days: ClosedRange<LocalDay>) async -> MetricSeries? {
        let span = LocalDay.days(from: days.lowerBound, to: days.upperBound) + 1
        let window = span > Self.maximumSeriesDays ? days.upperBound.adding(days: -(Self.maximumSeriesDays - 1))...days.upperBound : days
        do {
            let inputs = try await seriesInputs(days: window)
            return MetricSeriesBuilder.series(metric, inputs: inputs, days: window)
        } catch {
            logger.error("图表序列读库失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// What is usual for the person, seen from `today` (`UsualDay`, 25 December 2026, D-UI-25): what the scene service sets the day's
    /// numbers beside, from the same series and by the same rules as Home's facts and the week's tab. One read of the store for the
    /// night and the steps. nil: it could not be read.
    public func usualDay(today: LocalDay) async -> UsualDay? {
        let days: ClosedRange<LocalDay> = UsualNight.days(today: today)
        do {
            let inputs = try await seriesInputs(days: days)
            let sleep: MetricSeries = MetricSeriesBuilder.series(.sleepDuration, inputs: inputs, days: days)
            let steps: MetricSeries = MetricSeriesBuilder.series(.steps, inputs: inputs, days: days)
            return UsualDay(
                night: UsualNight(sleep: sleep), steps: TypicalSteps.of(steps, today: today), ageYears: sources.ageYears
            )
        } catch {
            logger.error("The usual day could not be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 组装序列输入（读库部分）。`reports` = 调用方已读的每周期最后一份报告（准备度解释，T20）；nil 时这里读。
    func seriesInputs(days: ClosedRange<LocalDay>, reports: [DailyReport]? = nil) async throws -> SeriesInputs {
        let earliest = Date(timeIntervalSince1970: TimeInterval(days.lowerBound.dayNumber - SeriesInputs.leadInDays - 2) * 86_400)
        let latest = Date(timeIntervalSince1970: TimeInterval(days.upperBound.dayNumber + 2) * 86_400)
        let cycles = try await store.cycles(from: .distantPast, to: latest)
        let windowCycleIDs = Set(cycles.filter { $0.start >= earliest }.map(\.cycleID.rawValue))
        let outputs = DailyReportAssembler.latestOutputs(
            in: try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: windowCycleIDs)
        )
        let latestReports: [DailyReport]
        if let reports {
            latestReports = reports
        } else {
            latestReports = try await DailyReportLog.latestReports(store: store)
        }
        return SeriesInputsAssembler.inputs(
            days: days, cycles: cycles, sleeps: try await store.sleeps(from: earliest, to: latest),
            recoveries: try await store.recoveries(forCycles: cycles.map(\.cycleID)),
            appleDailies: try await store.appleDailies(from: earliest, to: latest),
            settlements: try await store.settlements(from: earliest, to: latest), outputs: outputs,
            relabels: await sources.relabels(), reports: latestReports,
            hardwareChanges: try await HardwareChanges.all(registered: sources.hardwareChanges(), store: store), holidays: sources.holidays, baselineOptions: sources.baselineOptions,
            vo2SampleSD: AgeInputsBuilder.vo2MaxSampleSD
        )
    }
}
