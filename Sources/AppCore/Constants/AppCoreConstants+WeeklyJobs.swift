import Foundation

extension AppCoreConstants {

    // MARK: - 周任务（阶段 4 Task 10；Task 11 的精神预报校准等后续周期作业共用）

    /// 周任务运行器（`WeeklyJobRunner`）的持久量。命名避开 Task 12 留给周通知时刻的 `AppCoreConstants.Weekly`。
    public enum WeeklyJobs {
        /// 每个作业上次**成功**时的周序号（`WeekIndex`，周一起）存在 App Group defaults 的「前缀 + 作业 id」下
        ///（阶段 4 计划「SharedDefaults 新键」：`"weeklyJobs.lastWeek.<jobID>"`）。
        public static let lastWeekKeyPrefix = "weeklyJobs.lastWeek."
        /// SwiftData change history younger than this survives the weekly prune (`StoreHistoryPruneJob`): seven days.
        public static let historyRetention: TimeInterval = 7 * 86_400
        /// The weekly prune of superseded event rows (`SupersededEventPruneJob`, 9 November 2026): rows recorded before this time
        /// (seconds since 1970, a `Double`) were examined by its last completed run. Absent: every cycle is examined. A backup
        /// import removes it (`BackupImport`); Delete All Data clears it with the rest of the App Group defaults.
        public static let eventPruneExaminedBeforeKey = "weeklyJobs.eventPrune.examinedBefore"
    }
}
