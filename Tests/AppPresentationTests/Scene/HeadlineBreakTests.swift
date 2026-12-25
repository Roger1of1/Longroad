import AppPresentation
import Testing

/// Where a sentence in the headline's place breaks when it needs a second line (D-UI-25, the plan's 3.10 b).
struct HeadlineBreakTests {

    @Test("After its first clause, in both languages", arguments: [
        ("You slept less, so you look old today", "You slept less,\nso you look old today"),
        ("Uphill: your recovery is low this week", "Uphill:\nyour recovery is low this week"),
        ("You're not feeling well. Rest today", "You're not feeling well.\nRest today"),
        ("昨晚睡得少，今天的你有点显老", "昨晚睡得少，\n今天的你有点显老"),
        ("上坡：这几晚恢复偏低", "上坡：\n这几晚恢复偏低"),
        ("散步不错。今天照旧", "散步不错。\n今天照旧"),
    ])
    func breaks(sentence: String, expected: String) {
        #expect(HeadlineBreak.broken(sentence) == expected)
    }

    @Test("The strongest end of a clause wins: semicolon, full stop, comma, colon", arguments: [
        ("Low recovery, steep hill; low energy, rain", "Low recovery, steep hill;\nlow energy, rain"),
        ("Low recovery, steep hill. Low energy, rain", "Low recovery, steep hill.\nLow energy, rain"),
        ("多云：精力一般，大约到 14:45", "多云：精力一般，\n大约到 14:45"),
        ("恢复偏低，上坡；精力偏低，下雨", "恢复偏低，上坡；\n精力偏低，下雨"),
    ])
    func strongest(sentence: String, expected: String) {
        #expect(HeadlineBreak.broken(sentence) == expected)
    }

    @Test("Nothing to break: one clause, a time, a number, a full stop at the end", arguments: [
        "Take a 25-min walk", "Bed by 10:45 PM", "About 7.5 hours", "Take it easy today.", "今天多走走。", "",
    ])
    func whole(sentence: String) {
        #expect(HeadlineBreak.broken(sentence) == nil)
    }

    @Test("Only the first of a kind breaks, and no word is lost")
    func onceAndWhole() throws {
        let sentence = "One, two, three"
        let broken = try #require(HeadlineBreak.broken(sentence))
        #expect(broken == "One,\ntwo, three")
        #expect(broken.replacingOccurrences(of: "\n", with: " ") == sentence)
    }
}
