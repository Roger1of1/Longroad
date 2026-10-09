import Foundation
import Insights
import ModelEngine
import Storage
import VitalsCore

/// 报告核心里的「有点不对劲」（计划 Task 21，裁定 R-P7-E45）：结算时（`DailyReportAssembler.inputs`）与按库重建
///（`rebuiltInputs`）调同一个纯函数，两条路给出同一份摘要。只读急性层的输出（`OffSignalGrader`）；日常原因只在 ≥ possible 时列。
///
/// - 历史夜：`outputs` 里行下标落在 [t − 6, t − 1] 的输出（每个周期最后一条 `engineRun`）；撤销 = 引擎此刻的事后改标里的
///   TRANSIENT_IMMUNE（`relabels`，键是绝对行下标）。
/// - 日常原因：当夜有效标签（输出的标签 ∪ 此刻的改标）、R4 热夜、WHOOP 锻炼（库里的，同 R-P7-E32）结束到当夜入睡 < 3 小时、
///   导入的 journal 在前一行或再前一行的周期答了饮酒「是」（与 T20 同一对齐，`JournalAlignment`；那一行是占位行时没有答案）。
/// - 身体不适：当夜带 FEELING_UNWELL（T15，用户标签覆盖的夜）。
public enum OffSignalAssembler {

    public static func summary(
        output: DailyEngineOutput, outputs: [CycleID: DailyEngineOutput], relabels: [Int: ContextLabel],
        previousRowCycleIDs: [CycleID], mainSleep: SleepRecord?, workouts: [WhoopWorkoutRecord],
        journalTags: [ExportEnvelope.JournalTag], cycles: [CycleRecord], settings: OffSignalSettings = .production
    ) -> OffSignalSummary {
        let revised = Set(relabels.filter { $0.value == .transientImmune }.keys)
        let t = output.dayIndex
        let history = outputs.values
            .filter { $0.cycleID != output.cycleID && $0.dayIndex >= t - (OffSignalGrader.redPeriodDays - 1) && $0.dayIndex < t }
            .map { OffSignalNight(output: $0, revised: revised) }
        let result = OffSignalGrader.grade(
            tonight: OffSignalNight(output: output, revised: revised), history: history, settings: settings
        )
        // 身体不适（阶段 7 Task 15）：当夜带 FEELING_UNWELL（用户标签覆盖的夜）。
        let unwell = output.labels.contains(.feelingUnwell)
        guard result.grade != .none else { return OffSignalGrader.summary(result, reasons: [], userMarkedUnwell: unwell) }
        let labels = output.labels.union(relabels[t].map { [$0] } ?? [])
        let alcohol = JournalAlignment.answers(.alcohol, tags: journalTags, cycles: cycles)
        let reasons = EverydayReasonFinder.reasons(
            labels: labels,
            isHotNight: output.acute == .hotNight,
            lateWorkout: EverydayReasonFinder.isLateWorkout(workoutEnds: workouts.map(\.end), sleepOnset: mainSleep?.start),
            loggedAlcohol: previousRowCycleIDs.contains { alcohol[$0.rawValue] == true }
        )
        return OffSignalGrader.summary(result, reasons: reasons, userMarkedUnwell: unwell)
    }

    /// 目标行之前两行的周期号（前一行在前；占位行的周期号不在库里，配不到 journal）：按 `FeatureRowBuilder` 同一规则建行。
    /// `cycles` 按开始时刻升序、最后一个是目标。
    static func previousRowCycleIDs(cycles: [CycleRecord], recoveries: [CycleID: RecoveryRecord]) -> [CycleID] {
        let rows = FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: recoveries, appleDailies: [:], labels: [:])
        guard rows.count >= 2 else { return [] }
        return rows[max(0, rows.count - 3)..<(rows.count - 1)].reversed().map(\.cycleID)
    }

    /// 晚锻炼要看的锻炼：开始在入睡前 12 小时内（结束在入睡前 3 小时内的锻炼一定在这里面）。
    static let workoutLookback: TimeInterval = 12 * 3_600
}
