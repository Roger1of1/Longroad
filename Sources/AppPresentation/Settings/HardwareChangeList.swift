import AppCore
import Foundation
import Ingestion

/// 设置页「WHOOP Device Changes」的列表判定（阶段 6 裁定 R-P6-15）：登记的更换按当地日去重、降序（最近的在上）；
/// 能登记的日子不晚于今天（当地日）。纯函数。
public enum HardwareChangeList {

    /// 登记过的换设备日：同一当地日只出现一次，降序。
    public static func days(in settings: ProfileSettings, calendar: Calendar) -> [HardwareChangeDay] {
        let days = Set(settings.whoopHardwareChanges.map { HardwareChangeDay(instant: $0, calendar: calendar) })
        return days.sorted(by: >)
    }

    /// `day` 能不能登记：不晚于 `today`（当地日；换设备只能登记已经发生的）。
    public static func accepts(_ day: HardwareChangeDay, today: HardwareChangeDay) -> Bool {
        day <= today
    }
}
