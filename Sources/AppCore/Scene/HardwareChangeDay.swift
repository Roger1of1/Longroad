import Foundation
import Ingestion

/// 设置页登记的 WHOOP 换设备日（规格 5.7；阶段 6 裁定 R-P6-15；承接清单第三节「硬件更换」）：当地日历日。
///
/// 设置页只让选日期；存进 `ProfileSettings.whoopHardwareChanges` 的是**当地当天 12:00**（`AppCoreConstants.Settings.hardwareChangeLocalHour`）
/// 这一时刻——与夜锚点（`cycleStart − 12 h` 所在的当地日）同一约定：当天凌晨入睡的那一夜仍归旧设备，当天晚上入睡的那一夜是新设备的
/// 第一夜。按钟面取 12:00（`Calendar.date(from:)`），不是「当地零点 + 12 h」：夏令时切换那天两者差一小时。
///
/// 同一当地日只存一条（`adding`）；删除按当地日删（`removing`：连同以前不在 12:00 的旧时刻）。改完由调用方经
/// `updateProfileSettings` 写回（重建引擎，下一次运行全量重放，`EngineReplayReason.hardwareChangesChanged`）。纯值、纯函数。
public struct HardwareChangeDay: Sendable, Hashable, Comparable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// 某一时刻在 `calendar`（含时区）里落在哪个当地日。
    public init(instant: Date, calendar: Calendar) {
        self.init(
            year: calendar.component(.year, from: instant),
            month: calendar.component(.month, from: instant),
            day: calendar.component(.day, from: instant)
        )
    }

    /// 当地当天 12:00。公历里合法的年月日都有当地 12:00（夏令时切换在凌晨）；拿不到只会是越界的分量（不经 `init(instant:calendar:)`
    /// 构造的坏值），退回纪元起点而不崩（全局约束禁强制解包）。
    public func instant(calendar: Calendar) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: AppCoreConstants.Settings.hardwareChangeLocalHour)
        guard let noon = calendar.date(from: components) else {
            return Date(timeIntervalSince1970: 0)
        }
        return noon
    }

    public static func < (lhs: HardwareChangeDay, rhs: HardwareChangeDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    /// 加一天：这个当地日已经登记过（任何时刻落在这一天）就原样返回；否则加上当地当天 12:00，并按时间升序存（顺序对引擎无所谓，
    /// 排好便于核对）。
    public static func adding(_ day: HardwareChangeDay, to settings: ProfileSettings, calendar: Calendar) -> ProfileSettings {
        let existing = settings.whoopHardwareChanges
        guard !existing.contains(where: { HardwareChangeDay(instant: $0, calendar: calendar) == day }) else {
            return settings
        }
        var updated = settings
        updated.whoopHardwareChanges = (existing + [day.instant(calendar: calendar)]).sorted()
        return updated
    }

    /// 删一天：落在这个当地日的时刻全部删掉（其余原样、原顺序）。
    public static func removing(_ day: HardwareChangeDay, from settings: ProfileSettings, calendar: Calendar) -> ProfileSettings {
        var updated = settings
        updated.whoopHardwareChanges.removeAll { HardwareChangeDay(instant: $0, calendar: calendar) == day }
        return updated
    }
}
