import AppPresentation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// One reading, one word (D-UI-25; the plan's 2.1): Home's key row, the answer to a tap, the card in Details, its week and its page say the
/// same word for the same reading on the same day. The key row's and the answer's words come from the code that draws them (`SceneKeyCell`,
/// `SceneAnswer`). The classic Home and Details read the entries named here (`ReadoutText`, `HomeSummaryLine`), which are the app target's and
/// not built on Linux, so their entries are compared by name.
struct OneNameTests {

    private static let text: CatalogText = .shared

    private static func value(_ key: String, _ language: CatalogText.Language) throws -> String {
        try #require(text.value(key, language), "\(key) is not in the catalogue")
    }

    /// The words of a line that carries the reading inside a sentence: lower case in English, as they are in Chinese.
    private static func inside(_ word: String) -> String {
        word.lowercased()
    }

    // MARK: Recovery

    struct Hill: Sendable, CustomTestStringConvertible {
        let tier: StatusTier
        /// The end of the entries' names in Details ("home.notebook.recovery.go") and on the line at the edge of the sheet.
        let card: String
        let line: String
        let english: String
        let chinese: String

        var testDescription: String { english }
    }

    @Test("Recovery has one word a day: the key row, the card and its week, the page's tiers and the line at the sheet's edge", arguments: [
        Hill(tier: .go, card: "go", line: "good", english: "Good", chinese: "很好"),
        Hill(tier: .steady, card: "steady", line: "normal", english: "Normal", chinese: "正常"),
        Hill(tier: .care, card: "care", line: "low", english: "Low", chinese: "偏低"),
        Hill(tier: .recover, card: "recover", line: "veryLow", english: "Very low", chinese: "很低"),
    ])
    func recovery(_ hill: Hill) throws {
        let cell: SceneKeyCell = SceneKeyCellTests.hill(hill.tier)
        for (language, word) in [(CatalogText.Language.english, hill.english), (.chinese, hill.chinese)] {
            #expect(Self.text.words(cell.value, language) == word)
            #expect(try Self.value("home.notebook.recovery.\(hill.card)", language) == word)
        }
        #expect(try Self.value("scene.summary.recovery.\(hill.line)", .english) == "\(hill.english) recovery")
        #expect(try Self.value("scene.summary.recovery.\(hill.line)", .chinese) == "恢复\(hill.chinese)")

        // The answer says the same, inside a sentence. "Good" is said as "recovered well".
        let answer: String = Self.text.words(SceneAnswerTests.hill(hill.tier).sentence, .english)
        #expect(answer.contains(hill.tier == .go ? "recovered well" : Self.inside(hill.english)), "\(answer)")
        #expect(Self.text.words(SceneAnswerTests.hill(hill.tier).sentence, .chinese).contains(hill.chinese))
    }

    struct Dashed: Sendable, CustomTestStringConvertible {
        let wait: SlopeReadout.Wait
        /// The end of the entry of the card's and the page's title ("home.slope.wait.learning").
        let title: String
        /// What the cell, the answer and the title have in common, in each language.
        let english: String
        let chinese: String

        var testDescription: String { english }
    }

    /// The titles are chosen by the same `SlopeReadout.Wait.kind` in the app target (`ReadoutText.slopeWaitTitle`).
    @Test("A recovery that has no reading is called the same too: awaited, still being learned, or none today", arguments: [
        Dashed(wait: .lastNight, title: "lastNight", english: "sleep", chinese: "昨晚的"),
        Dashed(wait: .firstData, title: "learning", english: "learn", chinese: "了解"),
        Dashed(wait: .notAssessed(.bandNotEstablished), title: "learning", english: "learn", chinese: "了解"),
        Dashed(wait: .notAssessed(.travelNotAssessed), title: "none", english: "reading", chinese: "读数"),
        Dashed(wait: .notAssessed(.weekWindowThin), title: "none", english: "reading", chinese: "读数"),
    ])
    func dashedRoad(_ dashed: Dashed) throws {
        let cell: SceneKeyCell = SceneKeyCellTests.hill(waiting: dashed.wait)
        for (language, word) in [(CatalogText.Language.english, dashed.english), (.chinese, dashed.chinese)] {
            let title: String = Self.inside(try Self.value("home.slope.wait.\(dashed.title)", language))
            let answer: String = Self.inside(Self.text.words(cell.answer.sentence, language))
            #expect(title.contains(word) && answer.contains(word), "\(title) / \(answer)")
            // The cell has room for a word or two: the first of the title's, or its reading.
            let value: String = Self.inside(Self.text.words(cell.value, language))
            #expect(dashed.wait.kind == .waiting ? value == (language == .english ? "waiting" : "等数据") : value.contains(word), "\(value)")
        }
        #expect(try Self.value("home.slope.wait.\(dashed.title)", .english).hasPrefix(Self.text.words(cell.value, .english)))
    }

    // MARK: Energy

    struct Sky: Sendable, CustomTestStringConvertible {
        let weather: Weather
        /// The end of the entries' names: by the sky ("home.weather.until.clear %@") and by the energy ("home.energy.band.high").
        let sky: String
        let energy: String
        let english: String
        let chinese: String

        var testDescription: String { english }
    }

    @Test("Energy has one word: the key row, the answer, the card's and the page's sentences, the forecast's stretches and the noted answer", arguments: [
        Sky(weather: .clear, sky: "clear", energy: "high", english: "High", chinese: "充足"),
        Sky(weather: .cloudy, sky: "cloudy", energy: "medium", english: "Medium", chinese: "一般"),
        Sky(weather: .rain, sky: "rain", energy: "low", english: "Low", chinese: "偏低"),
    ])
    func energy(_ sky: Sky) throws {
        let cell: SceneKeyCell = SceneKeyCellTests.sky(sky.weather)
        for (language, word) in [(CatalogText.Language.english, sky.english), (.chinese, sky.chinese)] {
            #expect(Self.text.words(cell.value, language) == word)
            #expect(try Self.value("detail.weather.word.\(sky.sky)", language) == word)
        }
        let english: String = "\(sky.english) energy"
        let chinese: String = "精力\(sky.chinese)"
        #expect(try Self.value("home.energy.band.\(sky.energy)", .english) == english)
        #expect(try Self.value("home.energy.band.\(sky.energy)", .chinese) == chinese)
        #expect(try Self.value("home.weather.until.\(sky.sky) %@", .english).hasPrefix(english))
        #expect(try Self.value("home.weather.until.\(sky.sky) %@", .chinese).hasPrefix(chinese))
        #expect(try Self.value("home.weather.rest.\(sky.sky)", .english).hasPrefix(english))
        #expect(try Self.value("detail.weather.then.\(sky.sky)", .english) == "Then \(Self.inside(english))")
        for pattern in ["scene.answer.sky.until.\(sky.energy) %@", "scene.answer.sky.rest.\(sky.energy)"] {
            #expect(try Self.value(pattern, .english).contains(Self.inside(english)), "\(pattern)")
            #expect(try Self.value(pattern, .chinese).contains(sky.chinese), "\(pattern)")
        }
    }

    // MARK: The person

    @Test("How the person looks has one phrase: the card, the page, the answer and the classic Home's entry", arguments: [
        (FigureAgeLevel.child, "child"), (.middle, "middle"), (.old, "old"),
    ])
    func person(level: FigureAgeLevel, name: String) throws {
        let look: String = try Self.value("home.figureAge.look.\(name)", .english)
        let chinese: String = try Self.value("home.figureAge.look.\(name)", .chinese)
        #expect(try Self.value("home.figureAge.\(name)", .english) == "\(look) today")
        #expect(try Self.value("home.figureAge.\(name)", .chinese) == "今天\(chinese)")

        let answer: SceneAnswer = SceneAnswerTests.you(level, .usual)
        let said: String = Self.text.words(answer.sentence, .english)
        // "Looking old" is a verb in the sentence: "You look old today".
        #expect(said.contains(level == .old ? "look old" : Self.inside(look)), "\(said)")
        #expect(Self.text.words(answer.sentence, .chinese) == "今天的你\(chinese)")
    }

    @Test("A day's reason under the week's heads is the reason the key row gives that morning", arguments: [
        (FigureAgeLevel.child, DailyFigureAge.Reason.sleepLength, "sleptMore"), (.child, .nightHeart, "goodRest"), (.child, .movement, "movedMore"),
        (.child, .usual, "better"), (.middle, .usual, "usual"), (.middle, .travel, "travelling"), (.old, .sleepLength, "sleptLess"),
        (.old, .nightHeart, "poorRest"), (.old, .lateBedtime, "lateToBed"), (.old, .movement, "movedLess"), (.old, .strain, "hardNights"),
        (.old, .unwell, "unwell"), (.old, .usual, "worse"),
    ])
    func reasons(level: FigureAgeLevel, reason: DailyFigureAge.Reason, day: String) throws {
        // In Chinese the key row's words stand inside the day's sentence as they are; English turns them round ("Slept less", "you slept less").
        let cell: SceneKeyCell = SceneKeyCellTests.you(level, reason)
        let sentence: String = try Self.value("detail.figureAge.day.\(day) %@", .chinese)
        #expect(sentence.contains(Self.text.words(cell.value, .chinese)), "\(sentence)")
    }

    // MARK: The names

    @Test("A reading has one name on every screen", arguments: CatalogText.Language.allCases)
    func names(language: CatalogText.Language) throws {
        for (entry, name) in [("slope", "slope"), ("road", "road"), ("bodyAge", "bodyAge")] {
            #expect(try Self.value("home.entry.\(entry).label", language) == Self.value("home.notebook.name.\(name)", language), "\(entry)")
        }
        #expect(try Self.value("scene.key.hill.short", language) == Self.value("home.notebook.name.slope", language))
        #expect(try Self.value("scene.key.sky", language) == Self.value("home.entry.energy.label", language))
        #expect(try Self.value("scene.key.you.lastNight", language) == Self.value("home.notebook.name.figureAge", language))
        #expect(try Self.value("scene.notebook.button", language) == Self.value("home.notebook.title", language))
    }
}
