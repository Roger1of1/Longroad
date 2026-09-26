import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// **fixture 用的是社区常见列头与问题措辞（回忆值，未经实机核实，`docs/field-validation.md` 第 7 项）**。
/// 核实真实导出后替换 fixture，并按需改 `JournalEntriesCSV.Column` 与 `JournalQuestion.classify`。
@Suite("WHOOP journal_entries.csv 解析（规格 11.7）")
struct JournalEntriesCSVTests {

    private static let communityFixture = #"""
    Cycle start time,Cycle end time,Cycle timezone,Question text,Answered yes,Notes
    2026-03-01 23:05:00,2026-03-02 22:40:00,UTC+08:00,Have any alcoholic drinks?,true,"two glasses, red"
    2026-03-01 23:05:00,2026-03-02 22:40:00,UTC+08:00,Consume caffeine late in the day?,false,
    2026-03-01 23:05:00,2026-03-02 22:40:00,UTC+08:00,Travel?,false,
    2026-03-01 23:05:00,2026-03-02 22:40:00,UTC+08:00,Feeling sick or ill?,false,
    2026-03-01 23:05:00,2026-03-02 22:40:00,UTC+08:00,Receive a vaccine?,true,"flu shot ""quadrivalent"""
    2026-03-01 23:05:00,2026-03-02 22:40:00,UTC+08:00,Read (non-screened device) while in bed?,true,
    not a date,2026-03-02 22:40:00,UTC+08:00,Have any alcoholic drinks?,true,
    2026-03-02 22:40:00,,UTC+08:00,Have any alcoholic drinks?,maybe,
    """#

    @Test("journal_entries.csv 解析映射五个问题：饮酒 / 晚间咖啡因 / 旅行 / 生病 / 疫苗；其余问题与坏行跳过")
    func mapsFiveQuestions() throws {
        let parsed = try JournalEntriesCSV.parse(Self.communityFixture)
        #expect(parsed.tags.count == 5)
        #expect(parsed.tags.map { JournalQuestion.classify($0.question) } == [.alcohol, .caffeineLate, .travel, .sick, .vaccine])
        #expect(parsed.skippedUnmapped == 1, "床上读书那一问不在五问之内")
        #expect(parsed.skippedMalformed == 2, "时间解不开一行、是否作答解不开一行")

        let alcohol = parsed.tags[0]
        #expect(alcohol.answeredYes)
        #expect(alcohol.notes == "two glasses, red", "引号内的逗号属于字段")
        #expect(alcohol.question == "Have any alcoholic drinks?", "问题原文原样保留")
        // 2026-03-01 23:05:00 +08:00 = 15:05:00 UTC。
        #expect(alcohol.cycleStart == Date(timeIntervalSince1970: 1_772_377_500))
        #expect(alcohol.cycleEnd.timeIntervalSince(alcohol.cycleStart) == 84_900, "23 h 35 min")
        #expect(parsed.tags[4].notes == #"flu shot "quadrivalent""#, "双引号转义")
        #expect(!parsed.tags[1].answeredYes)
    }

    @Test("列序无关、多余列忽略、CRLF 行尾、进行中周期的结束时刻按开始记、时间自带偏移优先")
    func tolerantLayout() throws {
        let text = "Notes,Question text,Answered yes,Extra,Cycle timezone,Cycle end time,Cycle start time\r\n"
            + ",Have any alcoholic drinks?,Yes,x,UTC-05:00,,2026-03-01 22:00:00\r\n"
            + ",Travel?,no,x,UTC-05:00,2026-03-03T06:00:00Z,2026-03-02T22:00:00+01:00\r\n"
        let parsed = try JournalEntriesCSV.parse(text)
        #expect(parsed.tags.count == 2)
        // 22:00 −05:00 = 次日 03:00 UTC。
        #expect(parsed.tags[0].cycleStart == Date(timeIntervalSince1970: 1_772_420_400))
        #expect(parsed.tags[0].cycleEnd == parsed.tags[0].cycleStart)
        #expect(parsed.tags[0].answeredYes)
        // 自带 +01:00 的时间不按列里的 −05:00。
        #expect(parsed.tags[1].cycleStart == Date(timeIntervalSince1970: 1_772_485_200))
        #expect(parsed.tags[1].cycleEnd == Date(timeIntervalSince1970: 1_772_517_600))
    }

    @Test("缺必需列或空文件整份拒绝")
    func rejectsBadHeader() {
        #expect(throws: JournalCSVError.missingColumns(["Answered yes"])) {
            try JournalEntriesCSV.parse("Cycle start time,Cycle end time,Cycle timezone,Question text\n")
        }
        #expect(throws: JournalCSVError.empty) {
            try JournalEntriesCSV.parse("\n\n")
        }
    }

    @Test("时区列的几种写法")
    func timezoneForms() {
        #expect(JournalEntriesCSV.timezoneOffset("UTC+08:00") == 28_800)
        #expect(JournalEntriesCSV.timezoneOffset("-05:30") == -19_800)
        #expect(JournalEntriesCSV.timezoneOffset("+0100") == 3_600)
        #expect(JournalEntriesCSV.timezoneOffset("UTC") == 0)
        #expect(JournalEntriesCSV.timezoneOffset("") == nil)
        #expect(JournalEntriesCSV.timezoneOffset("America/New_York") == nil)
    }
}
