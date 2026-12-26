import AppPresentation
import Testing

/// Where a sentence in the headline's place breaks when it needs a second line (D-UI-25, the plan's 3.10 b).
struct HeadlineBreakTests {

    @Test("After its first clause, in both languages", arguments: [
        ("You slept less. You may feel old today", "You slept less.\nYou may feel old today"),
        ("You changed time zones. You look as usual for now", "You changed time zones.\nYou look as usual for now"),
        ("You said you're not feeling well. Rest today", "You said you're not feeling well.\nRest today"),
        ("昨晚睡得少，今天可能觉得有点老", "昨晚睡得少，\n今天可能觉得有点老"),
        ("散步不错。今天照旧", "散步不错。\n今天照旧"),
    ])
    func breaks(sentence: String, expected: String) {
        #expect(HeadlineBreak.broken(sentence) == expected)
    }

    /// The plan of 25 December 2026, 4.2. Until then a colon ended a clause, and "Uphill:" stood alone on its line.
    @Test("One clause breaks near its middle, never after the colon of a word of the picture", arguments: [
        ("Uphill: your body needs more rest", "Uphill: your body\nneeds more rest"),
        ("Flat road: your body is rested as usual", "Flat road: your body\nis rested as usual"),
        ("Clear sky: high energy until about 2:45 PM", "Clear sky: high energy\nuntil about 2:45 PM"),
        ("Clouds: medium energy for the rest of the day", "Clouds: medium energy\nfor the rest of the day"),
        ("Take it easy today.", "Take it\neasy today."),
    ])
    func oneClause(sentence: String, expected: String) {
        #expect(HeadlineBreak.broken(sentence) == expected)
    }

    @Test("The strongest end of a clause wins: semicolon, full stop, comma", arguments: [
        ("Low recovery, steep hill; low energy, rain", "Low recovery, steep hill;\nlow energy, rain"),
        ("Low recovery, steep hill. Low energy, rain", "Low recovery, steep hill.\nLow energy, rain"),
        ("多云：精力一般，大约到 14:45", "多云：精力一般，\n大约到 14:45"),
        ("恢复偏低，上坡；精力偏低，下雨", "恢复偏低，上坡；\n精力偏低，下雨"),
    ])
    func strongest(sentence: String, expected: String) {
        #expect(HeadlineBreak.broken(sentence) == expected)
    }

    @Test("Nothing to break: a single word, and Chinese in one clause, which wraps by the character", arguments: [
        "Yesterday", "上坡：身体需要多休息", "今天多走走。", "",
    ])
    func whole(sentence: String) {
        #expect(HeadlineBreak.broken(sentence) == nil)
    }

    /// On the pages behind Home's picture (25 December 2026) a headline is cut at its clause and nowhere else: each part wraps by itself.
    @Test("The clauses of a headline: two, or the whole sentence where it is one", arguments: [
        ("You slept less. You may feel old today", ["You slept less.", "You may feel old today"]),
        ("昨晚睡得少，今天可能觉得有点老", ["昨晚睡得少，", "今天可能觉得有点老"]),
        ("Your body needs more rest", ["Your body needs more rest"]),
        ("Rest today.", ["Rest today."]),
        ("身体需要多休息", ["身体需要多休息"]),
        ("", [""]),
    ])
    func clauses(sentence: String, expected: [String]) {
        #expect(HeadlineBreak.clauses(sentence) == expected)
    }

    @Test("Only the first of a kind breaks, and no word is lost")
    func onceAndWhole() throws {
        let sentence = "One, two, three"
        let broken = try #require(HeadlineBreak.broken(sentence))
        #expect(broken == "One,\ntwo, three")
        #expect(broken.replacingOccurrences(of: "\n", with: " ") == sentence)
    }
}
