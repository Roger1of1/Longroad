import Foundation
import Testing
@testable import WhoopClient

@Suite("时区偏移解析器")
struct TimezoneOffsetParserTests {

    @Test("带符号的正偏移 +08:00 解成 28800 秒")
    func parsesPositiveOffset() {
        #expect(TimezoneOffsetParser.seconds(from: "+08:00") == 28800)
    }

    @Test("带符号的负偏移 -05:00 解成 -18000 秒")
    func parsesNegativeOffset() {
        #expect(TimezoneOffsetParser.seconds(from: "-05:00") == -18000)
    }

    @Test("Z 解成 0 秒")
    func parsesZuluAsZero() {
        #expect(TimezoneOffsetParser.seconds(from: "Z") == 0)
    }

    @Test("无符号形式 10:00 不应被误当成负偏移，解成 36000 秒")
    func parsesUnsignedOffsetWithoutEatingFirstDigit() {
        // 回归测试：修复前 dropFirst() 无条件丢弃首字符，
        // 会把 "10:00" 的 "1" 当成符号位吞掉，误解成 "0:00" = 0 秒。
        #expect(TimezoneOffsetParser.seconds(from: "10:00") == 36000)
    }
}
