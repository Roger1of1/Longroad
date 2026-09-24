import Foundation

/// 动作参数里的当地钟点 → 文字（规格 8.2 B「X 点前躺下」；阶段 5 copy-en，裁定 R-P5-A8）。纯函数。
///
/// 输入是**当地钟面分钟**（0 = 午夜；参数计算已按当地日历算出，TRAVEL 期间即目的地钟点），所以渲染不需要时区；
/// 语言决定写法：
/// - 英文：美式 12 小时制，整点不写分钟——`11 PM`、`10:30 PM`、`12 AM`（午夜）、`12 PM`（正午）。
/// - 中文：24 小时两位——`23:00`、`00:30`。
///
/// 手写而不用 `Date.FormatStyle`：ICU 72 起把 AM/PM 前的空格换成 U+202F，逐字节结果随系统版本变，字幕宽度与测试都会跟着漂；
/// 这里只有「分钟 → 钟点」一件事，写法固定。
public enum ClockText {

    public static func text(minuteOfDay: Int, language: CopyLanguage) -> String {
        let minute = ((minuteOfDay % minutesPerDay) + minutesPerDay) % minutesPerDay
        let hour = minute / 60
        let minutes = minute % 60
        switch language {
        case .en:
            let hour12 = hour % 12 == 0 ? 12 : hour % 12
            let suffix = hour < 12 ? "AM" : "PM"
            let clock = minutes == 0 ? String(hour12) : String(hour12) + ":" + twoDigits(minutes)
            return clock + " " + suffix
        case .zhHans:
            return twoDigits(hour) + ":" + twoDigits(minutes)
        }
    }

    private static let minutesPerDay = 1_440

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0" + String(value) : String(value)
    }
}
