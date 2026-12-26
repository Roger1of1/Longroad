import AppPresentation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// One reading, one word (D-UI-25; the plan's 2.1): the sentence a part of the picture has, the card in Details, its week and its page say the
/// same word for the same reading on the same day. The sentence's words come from the code that draws them (`SceneAnswer`). The classic Home
/// and Details read the entries named here (`ReadoutText`, `HomeSummaryLine`), which are the app target's and not built on Linux, so their
/// entries are compared by name. Home's row of cells was compared here too, until it went (D-UI-29, 25 December 2026).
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

    @Test("Recovery has one word a day: the card and its week, the page's tiers and the line at the sheet's edge", arguments: [
        Hill(tier: .go, card: "go", line: "good", english: "Good", chinese: "很好"),
        Hill(tier: .steady, card: "steady", line: "normal", english: "Normal", chinese: "正常"),
        Hill(tier: .care, card: "care", line: "low", english: "Low", chinese: "偏低"),
        Hill(tier: .recover, card: "recover", line: "veryLow", english: "Very low", chinese: "很低"),
    ])
    func recovery(_ hill: Hill) throws {
        for (language, word) in [(CatalogText.Language.english, hill.english), (.chinese, hill.chinese)] {
            #expect(try Self.value("home.notebook.recovery.\(hill.card)", language) == word)
        }
        #expect(try Self.value("scene.summary.recovery.\(hill.line)", .english) == "\(hill.english) recovery")
        #expect(try Self.value("scene.summary.recovery.\(hill.line)", .chinese) == "恢复\(hill.chinese)")

        // What the word means is one sentence too (D-UI-28): the road's own answer ends with the page's headline. Until then the answer had
        // the word in it ("your recovery is low"), and the page began with the word alone.
        for language in CatalogText.Language.allCases {
            let headline: String = Self.text.words(RecoveryPage.headline(hill.tier), language)
            let answer: String = Self.text.words(SceneAnswerTests.hill(hill.tier).sentence, language)
            #expect(Self.inside(answer).hasSuffix(Self.inside(headline)), "\(answer) / \(headline)")
        }
    }

    struct Dashed: Sendable, CustomTestStringConvertible {
        let wait: SlopeReadout.Wait
        /// The end of the entry of the card's and the page's title ("home.slope.wait.learning").
        let title: String
        /// What the answer and the title have in common, in each language.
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
        let sentence: CatalogLine = SceneAnswer.hill(.waiting(dashed.wait)).sentence
        for (language, word) in [(CatalogText.Language.english, dashed.english), (.chinese, dashed.chinese)] {
            let title: String = Self.inside(try Self.value("home.slope.wait.\(dashed.title)", language))
            let answer: String = Self.inside(Self.text.words(sentence, language))
            #expect(title.contains(word) && answer.contains(word), "\(title) / \(answer)")
        }
    }

    // MARK: Energy

    struct Sky: Sendable, CustomTestStringConvertible {
        /// The end of the entries' names: by the sky ("home.weather.until.clear %@") and by the energy ("home.energy.band.high").
        let sky: String
        let energy: String
        let english: String
        let chinese: String

        var testDescription: String { english }
    }

    @Test("Energy has one word: the answer, the card's and the page's sentences, the forecast's stretches and the noted answer", arguments: [
        Sky(sky: "clear", energy: "high", english: "High", chinese: "充足"),
        Sky(sky: "cloudy", energy: "medium", english: "Medium", chinese: "一般"),
        Sky(sky: "rain", energy: "low", english: "Low", chinese: "偏低"),
    ])
    func energy(_ sky: Sky) throws {
        for (language, word) in [(CatalogText.Language.english, sky.english), (.chinese, sky.chinese)] {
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

    /// The answer says how the person may feel, and the pictures and the lists how they look: another verb, the same look (D-UI-28). Until then
    /// the answer said the look itself ("You look old today").
    @Test("How the person looks is named alike: the classic Home's entry, the week's days and the answer", arguments: [
        (FigureAgeLevel.child, "child", "like a kid", "像个小孩"), (.middle, "middle", "your usual self", "和平常一样"), (.old, "old", "old", "老"),
    ])
    func person(level: FigureAgeLevel, name: String, english: String, chinese: String) throws {
        let answer: SceneAnswer = SceneAnswerTests.you(level, .usual)
        for (language, word) in [(CatalogText.Language.english, english), (.chinese, chinese)] {
            let look: String = try Self.value("home.figureAge.look.\(name)", language)
            #expect(Self.inside(look).contains(word), "\(look)")
            #expect(try Self.value("home.figureAge.\(name)", language) == (language == .english ? "\(look) today" : "今天\(look)"))
            let said: String = Self.inside(Self.text.words(answer.sentence, language))
            #expect(said.contains(word), "\(said)")
        }
    }

    // MARK: The names

    @Test("A reading has one name on every screen", arguments: CatalogText.Language.allCases)
    func names(language: CatalogText.Language) throws {
        for (entry, name) in [("slope", "slope"), ("road", "road"), ("bodyAge", "bodyAge")] {
            #expect(try Self.value("home.entry.\(entry).label", language) == Self.value("home.notebook.name.\(name)", language), "\(entry)")
        }
        #expect(try Self.value("scene.notebook.button", language) == Self.value("home.notebook.title", language))
        // Details' cards say the time a reading covers after its name.
        for (card, name) in [("energy", "energy"), ("slope %lld", "slope"), ("road", "road"), ("bodyAge", "bodyAge")] {
            let words: String = try Self.value("home.notebook.card.\(card)", language)
            let expected: String = try Self.value("home.notebook.name.\(name)", language)
            #expect(words.hasPrefix("\(expected)\(language == .english ? "," : "，")"), "\(words)")
        }
    }
}
