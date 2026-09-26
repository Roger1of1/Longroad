import Foundation
import VitalsCore

/// 「有点不对劲」时列出的日常原因（计划 Task 21）：只列测到或记下的，按 `EverydayReason` 的声明顺序。纯函数。
public enum EverydayReasonFinder {

    /// 晚锻炼：锻炼结束到入睡不到这么久。
    public static let lateWorkoutWindow: TimeInterval = 3 * 3_600

    /// - `labels`：当夜有效标签（TRAVEL、ALTITUDE、CLOCK_SHIFT、LATE、TRAINING、LUTEAL）；
    /// - `isHotNight`：当夜急性判定为 R4 热夜；
    /// - `lateWorkout`：锻炼结束到当夜入睡 < 3 小时（`isLateWorkout`）；
    /// - `loggedAlcohol`：导入的 journal 答了饮酒「是」。
    public static func reasons(labels: Set<ContextLabel>, isHotNight: Bool, lateWorkout: Bool, loggedAlcohol: Bool) -> [EverydayReason] {
        var found: Set<EverydayReason> = []
        if labels.contains(.travel) { found.insert(.travel) }
        if labels.contains(.altitude) { found.insert(.altitude) }
        if labels.contains(.clockShift) { found.insert(.clockShift) }
        if lateWorkout { found.insert(.lateWorkout) }
        if labels.contains(.training) { found.insert(.hardTrainingDay) }
        if isHotNight { found.insert(.warmNight) }
        if labels.contains(.late) { found.insert(.lateBedtime) }
        if loggedAlcohol { found.insert(.loggedAlcohol) }
        if labels.contains(.luteal) { found.insert(.lutealPhase) }
        return EverydayReason.allCases.filter(found.contains)
    }

    /// 有一次锻炼在入睡之前 3 小时内结束（结束不晚于入睡）。没有入睡时刻为 false。
    public static func isLateWorkout(workoutEnds: [Date], sleepOnset: Date?) -> Bool {
        guard let onset = sleepOnset else { return false }
        return workoutEnds.contains { $0 <= onset && onset.timeIntervalSince($0) < lateWorkoutWindow }
    }
}
