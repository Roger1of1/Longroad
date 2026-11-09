import AgeEngine
import Foundation
import Insights
import ModelEngine
import SceneEngine
import Storage
import VitalsCore

/// 把一次结算的事实交给 `Insights.DailyReportBuilder`（计划 Task 19）。两条路共用同一套取数与同一个纯函数：
/// - **结算时**（`SettlementCoordinator.writeSettlement`）：行、引擎输出、主睡眠、上一周期的 Apple 日聚合都在手里，只从库里数两个夜数；
/// - **按库重建**（`InsightsService` 的升版重算，`ReportHistory`）：全部从库里取——同一周期同一份库，两条路给出同一份报告
///   （「重放全部结算得到同一串报告」，`DailyReportSettlementTests` 钉住）。
///
/// 夜数的口径见 `ReportNightCounter`：累计有效 HRV 夜数到目标为止的全部周期；7 日窗按行下标取目标及之前 6 行（周期之间的空洞按
/// `FeatureRowBuilder` 同一规则补占位行），行的标签取每个周期最后一条 `engineRun` 的有效标签（目标用这一次的输出），再并上引擎此刻的
/// 事后改标（`EngineService.currentRelabels()`，键是绝对行下标，与 `DailyEngineOutput.dayIndex` 同一套）。
public enum DailyReportAssembler {

    /// 报告核心的版本。动作引擎的版本 Ingestion 看不到（不依赖 ActionEngine），由 `InsightsService` 补齐时填上（`DailyReport.enriched`）；
    /// 空串 = 还没补齐（`DailyReportLog` 据此排同一时刻的两条）。
    public static var coreVersions: EngineVersions {
        EngineVersions(model: ModelEngine.version, age: AgeEngine.version, scene: SceneEngine.version, action: "", insights: Insights.version)
    }

    /// 7 日窗往回取几天的周期：窗 7 行，多留一天给跨时区的周期起点抖动；更早的周期不会落进最后 7 行。
    static let weekWindowLookback: TimeInterval = TimeInterval(EngineParameters.SWC.rollingWindowCycles + 1) * 86_400

    // MARK: - 结算时

    /// 结算时的输入：夜数从库里数（目标的 recovery 与行已经落库），其余用手里的值。
    public static func inputs(
        settlementKind: SettlementKind, generatedAt: Date, cycle: CycleRecord, row: FeatureRow, output: DailyEngineOutput,
        mainSleep: SleepRecord?, apple: AppleDailyRecord?, isAgeCalibrating: Bool, relabels: [Int: ContextLabel], store: VitalsStore
    ) async throws -> ReportInputs {
        let cycles = try await store.cycles(from: .distantPast, to: cycle.start.addingTimeInterval(1))
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let windowStart = cycle.start.addingTimeInterval(-weekWindowLookback)
        let windowCycles = FeatureRowBuilder.sortedByStart(cycles.filter { $0.start >= windowStart })
        let windowIDs = Set(windowCycles.map(\.cycleID.rawValue))
        var outputs = latestOutputs(in: try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: windowIDs))
        outputs[cycle.cycleID] = output
        let counts = nightCounts(
            target: cycle, targetDayIndex: output.dayIndex, cycles: cycles, recoveries: recoveries, labels: outputs.mapValues(\.labels),
            relabels: relabels
        )
        // 阶段 7 Task 21：「有点不对劲」（与按库重建同一个纯函数）。
        var workouts: [WhoopWorkoutRecord] = []
        if let onset = mainSleep?.start {
            workouts = try await store.whoopWorkouts(
                from: onset.addingTimeInterval(-OffSignalAssembler.workoutLookback), to: onset.addingTimeInterval(1)
            )
        }
        let offSignal = OffSignalAssembler.summary(
            output: output, outputs: outputs, relabels: relabels,
            previousRowCycleIDs: OffSignalAssembler.previousRowCycleIDs(cycles: windowCycles, recoveries: recoveries),
            mainSleep: mainSleep, workouts: workouts,
            journalTags: try await store.journalTags(from: windowStart.addingTimeInterval(-journalLookback), to: cycle.start.addingTimeInterval(1)),
            cycles: windowCycles
        )
        // 车道 I T35（裁定 R-P7-I25）：只戴 Apple Watch 的夜带上当夜 RMSSD 的样本数（报告的 HRV 质量）；WHOOP 的夜不查。
        let hrvSampleCount = AppleNightRecord.isAppleNight(cycle.cycleID)
            ? try await store.appleNights(from: cycle.start, to: cycle.start.addingTimeInterval(1))
                .last { $0.cycleID == cycle.cycleID }?.rmssdSampleCount
            : nil
        return ReportInputs(
            settlementKind: settlementKind, generatedAt: generatedAt, versions: coreVersions, row: row, output: output,
            mainSleep: mainSleep, apple: apple, isAgeCalibrating: isAgeCalibrating, validHRVNights: counts.validHRVNights,
            validNightsInWeek: counts.validNightsInWeek, offSignal: offSignal, hrvSampleCount: hrvSampleCount
        )
    }

    /// journal 往 7 日窗之前多读一天：窗里最早的周期的标签起点可能比窗起点早几分钟到一小时。
    static let journalLookback: TimeInterval = 86_400

    // MARK: - 按库重建

    /// 一个周期按库重建的输入：周期、recovery、最后一条 `engineRun`、结算行都在才有；主睡眠按 `MainSleepIndex`（与结算的
    /// `DayBoundary.mainSleep` 逐项相等）；「昨天的白天」= 库里开始早于它的最近一个周期的 Apple 日聚合。
    public static func rebuiltInputs(
        cycleID: CycleID, history: ReportHistory, settlementKind: SettlementKind, generatedAt: Date, versions: EngineVersions,
        relabels: [Int: ContextLabel]
    ) -> ReportInputs? {
        guard let index = history.cycles.firstIndex(where: { $0.cycleID == cycleID }),
              let output = history.outputs[cycleID],
              let settlement = history.settlements[cycleID.rawValue] else { return nil }
        let cycle = history.cycles[index]
        let recovery = history.recoveries[cycleID]
        let mainSleep = history.mainSleeps.mainSleep(for: cycle, recovery: recovery)
        let previous = index > 0 ? history.cycles[index - 1] : nil
        let counts = nightCounts(
            target: cycle, targetDayIndex: output.dayIndex, cycles: history.cycles, recoveries: history.recoveries,
            labels: history.labels, relabels: relabels
        )
        // 阶段 7 Task 21：与结算时同一口径的窗（7 日窗里的周期、入睡前 12 小时起的锻炼、窗前一天起的 journal）。
        let windowStart = cycle.start.addingTimeInterval(-weekWindowLookback)
        let windowCycles = history.cycles[...index].filter { $0.start >= windowStart }
        let onset = mainSleep?.start
        let offSignal = OffSignalAssembler.summary(
            output: output, outputs: history.outputs, relabels: relabels,
            previousRowCycleIDs: OffSignalAssembler.previousRowCycleIDs(cycles: Array(windowCycles), recoveries: history.recoveries),
            mainSleep: mainSleep,
            workouts: onset.map { onset in
                history.workouts.filter {
                    $0.start >= onset.addingTimeInterval(-OffSignalAssembler.workoutLookback) && $0.start < onset.addingTimeInterval(1)
                }
            } ?? [],
            journalTags: history.journalTags.filter {
                $0.cycleStart >= windowStart.addingTimeInterval(-journalLookback) && $0.cycleStart < cycle.start.addingTimeInterval(1)
            },
            cycles: Array(windowCycles)
        )
        return ReportInputs(
            settlementKind: settlementKind, generatedAt: generatedAt, versions: versions,
            row: FeatureRow(cycle: cycle, mainSleep: mainSleep, recovery: recovery, labels: output.labels), output: output,
            mainSleep: mainSleep, apple: previous.flatMap { history.appleDailies[$0.cycleID] },
            isAgeCalibrating: settlement.ageIsCalibrating, validHRVNights: counts.validHRVNights,
            validNightsInWeek: counts.validNightsInWeek, offSignal: offSignal, hrvSampleCount: history.appleHRVSampleCounts[cycleID]
        )
    }

    // MARK: - 纯函数

    /// 两个夜数（类型注释）。`cycles` 可以含目标之后的周期（会被滤掉）；`labels` 缺的周期按没有标签。
    public static func nightCounts(
        target: CycleRecord, targetDayIndex: Int, cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord],
        labels: [CycleID: Set<ContextLabel>], relabels: [Int: ContextLabel]
    ) -> (validHRVNights: Int, validNightsInWeek: Int) {
        let through = cycles.filter { $0.start <= target.start }
        let hrvNights = ReportNightCounter.validHRVNights(recoveries: through.compactMap { recoveries[$0.cycleID] })
        let windowStart = target.start.addingTimeInterval(-weekWindowLookback)
        let window = through.filter { $0.start >= windowStart }
        let rows = FeatureRowBuilder.rows(
            cycles: window, sleeps: [], recoveries: recoveries, appleDailies: [:], labels: labels
        )
        let last = rows.count - 1
        let relabeled = rows.enumerated().map { local, row -> FeatureRow in
            guard let label = relabels[targetDayIndex - (last - local)] else { return row }
            return row.adding(labels: [label])
        }
        return (hrvNights, ReportNightCounter.validNightsInWeek(rows: relabeled))
    }

    /// 每个周期最后一条 `engineRun` 的输出（事件按记录时刻升序，后到的覆盖先到的；解不开的跳过）。
    ///
    /// D6 (8 November 2026): the events are walked newest first and a cycle's are skipped once one of them has decoded, so about
    /// one output per cycle is decoded instead of every copy a full replay left (about 10 KB of JSON each). The result is the one
    /// the old walk gave (the last decodable output per cycle) because `EngineService` stores every `engineRun` on its own
    /// output's cycle (`cycleID: output.cycleID.rawValue`, and backups carry those rows as they are): the event's cycle tells
    /// which output it holds before it is decoded.
    public static func latestOutputs(in events: [EventLogSnapshot]) -> [CycleID: DailyEngineOutput] {
        let decoder = JSONDecoder()
        var outputs: [CycleID: DailyEngineOutput] = [:]
        var decodedCycles: Set<String> = []
        for event in events.reversed() where !decodedCycles.contains(event.cycleID) {
            guard let output = try? decoder.decode(DailyEngineOutput.self, from: event.detail) else { continue }
            decodedCycles.insert(event.cycleID)
            if outputs[output.cycleID] == nil {
                outputs[output.cycleID] = output
            }
        }
        return outputs
    }
}
