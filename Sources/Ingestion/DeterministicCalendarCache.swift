import Foundation
import VitalsCore

/// 按偏移记忆 `Calendar.deterministic(offset:)`。
///
/// 一次引擎运行要为几百个周期取日历（标签序列器每个真实周期一份、占位行每行一份），而偏移通常只有一两个取值；
/// 每次都新建 `Calendar` + `Locale` + `TimeZone` 是几微秒到十几微秒。`Calendar` 是值类型、构造是纯函数，
/// 同一偏移取回的与新建的逐位相同。键是偏移原值：`-0.0` 与 `0.0` 相等且哈希相同、构造出的也是同一个 GMT 日历；
/// NaN 永不命中，每次新建——仍然正确。
struct DeterministicCalendarCache {
    private var calendars: [TimeInterval: Calendar] = [:]

    mutating func calendar(offset: TimeInterval) -> Calendar {
        if let cached = calendars[offset] { return cached }
        let calendar = Calendar.deterministic(offset: offset)
        calendars[offset] = calendar
        return calendar
    }
}
