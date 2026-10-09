import Foundation

extension FeelCheckIn {
    /// 打卡的事件种类（计划「命名与版本」的新事件种类；detail = `CanonicalJSON` 编码的 `FeelCheckIn`，记录时刻 = 打卡时刻）。
    /// 事件全留：同一时段的覆盖只在读的时候做（`FeelCheckInRules.effective`）。随加密备份导出（事件表整表导出，与自评同一待遇）。
    public static let eventKind = "feelCheckIn"
}
