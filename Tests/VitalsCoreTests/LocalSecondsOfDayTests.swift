import Foundation
import Testing
@testable import VitalsCore

@Suite("本地日内秒数：整数算术与确定性日历对拍")
struct LocalSecondsOfDayTests {

    /// 日期网格（自 1970-01-01 00:00 UTC 起的秒）：纪元两侧、1970 前的负时间戳（含亚秒）、UTC 与本地午夜两侧、
    /// 1900 年、格里历改历前（约 1526 年）、2100 年。
    static let instants: [TimeInterval] = [
        0, 0.25, 0.999, -0.25, -0.5, -1, -59.75, -86_400, -86_400.5, -86_401.25,
        86_399, 86_399.999, 86_400, 86_400.001,
        -1_000_000_000.75,          // 1938-04-24
        -2_208_988_800,             // 1900-01-01 00:00 UTC
        -2_208_988_800.5,
        -14_000_000_000.3,          // 1526 年，早于 1582 年格里历改历
        1_773_534_600,              // 2026-03-15 00:30 UTC
        1_773_534_600.999,
        1_773_532_799.5,            // 2026-03-14 23:59:59.5 UTC
        1_773_590_399.75,           // 2026-03-15 15:59:59.75 UTC（东八区本地 23:59:59.75）
        1_798_804_800,              // 2027-01-01 12:00 UTC
        4_102_444_800,              // 2100-01-01 00:00 UTC
        4_102_444_799.5,
    ]

    /// 偏移网格（秒）：整点、半点、45 分、±18 h 边界两侧、秒级偏移（归一到整分钟：1 → 0、±45 → ±60、3 600.5 → 3 600）、非有限。
    /// 64 800.4 与 −64 800.5 在归一之前就超出 ±18 h → 两条路都回退 0；64 799.6 → 64 800 仍合法。
    static let offsets: [TimeInterval] = [
        0, 0.4, -0.4, 1, -45, 3_600.5, -3_600.5,
        28_800, -18_000, 19_800, 20_700, -34_200, 45_900, 50_400,
        64_799.6, 64_800, -64_800, 64_800.4, -64_800.5, 64_801, -100_000, 1e300,
        .nan, .infinity, -.infinity,
    ]

    @Test("日期网格 × 偏移网格：与 deterministic(offset:) 的时分秒换算逐位相等", arguments: offsets)
    func matchesDeterministicCalendar(offset: TimeInterval) throws {
        let calendar = Calendar.deterministic(offset: offset)
        for instant in Self.instants {
            let date = Date(timeIntervalSince1970: instant)
            let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
            let hour = try #require(parts.hour)
            let minute = try #require(parts.minute)
            let second = try #require(parts.second)
            let viaCalendar = TimeInterval(hour * 3_600 + minute * 60 + second)
            let viaArithmetic = Calendar.localSecondsOfDay(date, offset: offset)
            #expect(
                viaArithmetic.bitPattern == viaCalendar.bitPattern,
                "instant \(instant), offset \(offset): arithmetic \(viaArithmetic) vs calendar \(viaCalendar)"
            )
        }
    }

    @Test("已知钟点：东八区 08:30、西五区 19:30、1970 前 23:59:59 截掉亚秒，结果落在 [0, 86 400)")
    func knownValuesAndRange() {
        let sundayJustAfterMidnightUTC = Date(timeIntervalSince1970: 1_773_534_600)
        #expect(Calendar.localSecondsOfDay(sundayJustAfterMidnightUTC, offset: 8 * 3_600) == 30_600)
        #expect(Calendar.localSecondsOfDay(sundayJustAfterMidnightUTC, offset: -5 * 3_600) == 70_200)
        // 秒级偏移归一到整分钟：1 s → 0（00:30:00），45 s → 1 分（00:31:00），90 s → 2 分（00:32:00，.5 远离零）。
        #expect(Calendar.localSecondsOfDay(sundayJustAfterMidnightUTC, offset: 1) == 1_800)
        #expect(Calendar.localSecondsOfDay(sundayJustAfterMidnightUTC, offset: 45) == 1_860)
        #expect(Calendar.localSecondsOfDay(sundayJustAfterMidnightUTC, offset: 90) == 1_920)
        // −0.5 s 是 1969-12-31 23:59:59.5 UTC：向下取整到 86 399，不是向零截断到 0。
        #expect(Calendar.localSecondsOfDay(Date(timeIntervalSince1970: -0.5), offset: 0) == 86_399)
        // 非法偏移按 GMT。
        #expect(Calendar.localSecondsOfDay(sundayJustAfterMidnightUTC, offset: .nan) == 1_800)
        for instant in Self.instants {
            for offset in Self.offsets {
                let value = Calendar.localSecondsOfDay(Date(timeIntervalSince1970: instant), offset: offset)
                #expect(value >= 0 && value < 86_400 && value == value.rounded(.down))
            }
        }
    }
}
