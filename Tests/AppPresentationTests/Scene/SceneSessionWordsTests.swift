import AppPresentation
import Foundation
import Testing
import VitalsCore

/// The scene Home's words while a focus session runs (D-UI-25, 25 December 2026; the plan's 3.10 j and 3.12 g), in both languages,
/// from the catalogue itself.
struct SceneSessionWordsTests {

    /// 25 December 2026 at `hour`:`minute` (UTC).
    private static func at(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: hour, minute: minute))!
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private static func words(
        _ stage: HomeLayout.SessionStage, until end: Date, at now: Date, nextWalk: Int? = nil, goesOn: Bool = false, whoop: Bool = false
    ) -> SceneSessionWords? {
        SceneSessionWords.make(
            stage: stage, end: end, nextWalkMinutes: nextWalk, returnsToFocus: goesOn, mentionsWhoop: whoop, at: now, calendar: calendar
        )
    }

    private static func said(_ words: SceneSessionWords?, _ language: CatalogText.Language) -> [String] {
        [words?.headline, words?.next].compactMap { $0.map { CatalogText.shared.words($0, language) } }
    }

    @Test("A focused stretch says until about when, to five minutes, and the walk after it")
    func focusing() {
        let words: SceneSessionWords? = Self.words(.reading, until: Self.at(10, 22), at: Self.at(9, 42), nextWalk: 10)
        #expect(Self.said(words, .english) == ["Focus until about 10:20 AM", "Then walk 10\u{00A0}min"])
        #expect(Self.said(words, .chinese) == ["专注到大约 10:20", "然后走 10\u{00A0}分钟"])
    }

    @Test("The last stretch, with no walk after it, promises none; its end is never a time that has passed")
    func lastStretch() {
        let words: SceneSessionWords? = Self.words(.reading, until: Self.at(10, 22), at: Self.at(10, 21))
        #expect(Self.said(words, .english) == ["Focus until about 10:25 AM"])
    }

    @Test("The walk says until about when, and that the focus goes on after it")
    func walking() {
        let words: SceneSessionWords? = Self.words(.walking, until: Self.at(10, 30), at: Self.at(10, 21), nextWalk: 10, goesOn: true)
        #expect(Self.said(words, .english) == ["Walk until about 10:30 AM", "Then back to it"])
        #expect(Self.said(words, .chinese) == ["走到大约 10:30", "然后接着专注"])
    }

    @Test("The last walk before the three-hour limit ends the session, and promises no more focus")
    func lastWalk() {
        let words: SceneSessionWords? = Self.words(.walking, until: Self.at(12, 0), at: Self.at(11, 56))
        #expect(Self.said(words, .english) == ["Walk until about 12:00 PM"])
        #expect(Self.said(words, .chinese) == ["走到大约 12:00"])
    }

    @Test("A workout names no time, for it has none of its own; WHOOP is named only to who wears it")
    func exercising() {
        let watch: SceneSessionWords? = Self.words(.exercising, until: Self.at(14, 0), at: Self.at(10, 0))
        #expect(Self.said(watch, .english) == ["Ends on its own when you stop", "Start your workout on your watch as usual."])
        let whoop: SceneSessionWords? = Self.words(.exercising, until: Self.at(14, 0), at: Self.at(10, 0), whoop: true)
        #expect(Self.said(whoop, .english).last == "Start your workout on your watch or WHOOP as usual.")
        #expect(Self.said(whoop, .chinese).last?.contains("WHOOP") == true)
    }

    @Test("No session, no words of its own: the day's stay")
    func idle() {
        #expect(Self.words(.idle, until: Self.at(10, 0), at: Self.at(9, 0)) == nil)
    }
}
