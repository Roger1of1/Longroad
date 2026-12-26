import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// What a part of the picture says when it is touched (D-UI-25, 25 December 2026; the plan's 3.4 and 3.10 b; since D-UI-28 in the words its
/// page begins with): every state of the sky, the hill and the person, in both languages, from the catalogue itself.
struct SceneAnswerTests {

    /// One state, its answer, and the words it is read as.
    struct Case: Sendable, CustomTestStringConvertible {
        let state: String
        let answer: SceneAnswer
        let english: String
        let chinese: String
        let link: String
        let said: String?

        init(_ state: String, _ answer: SceneAnswer, _ english: String, _ chinese: String, link: String = "See why", said: String? = nil) {
            self.state = state
            self.answer = answer
            self.english = english
            self.chinese = chinese
            self.link = link
            self.said = said
        }

        var testDescription: String { state }
    }

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 9 October 2026 at `hour`:`minute` (UTC).
    static func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 9, hour: hour, minute: minute))!
    }

    // MARK: The states

    /// The sky at 10:00: `weather` now, `later` the changes after it.
    static func sky(_ weather: Weather?, _ later: (Date, Weather)..., spirit: SpiritReadout.State = .waiting) -> SceneAnswer {
        let snapshot: SceneSnapshot = ReadoutFixtures.snapshot(
            weather: weather, timeline: later.map { WeatherTransition(at: $0.0, weather: $0.1) }, sketch: weather == nil ? [.emptySky] : [],
            generatedAt: at(7)
        )
        return SceneAnswer.sky(WeatherReadout.make(snapshot: snapshot, at: at(10)), spirit: spirit, at: at(10), calendar: calendar)
    }

    static func hill(_ tier: StatusTier, percent: Int? = nil, bandPosition: Double = 0) -> SceneAnswer {
        let report: DailyReport = ReadoutFixtures.report(tier: tier, bandPosition: bandPosition)
        return SceneAnswer.hill(SlopeReadout.make(report: report, sceneIsDashed: false, firstRun: false), percent: percent)
    }

    static func you(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, slept: Double? = nil, usual: Double? = 7.6) -> SceneAnswer {
        SceneAnswer.you(
            .reading(FigureAgeReadout(level: level, reason: reason)), sleep: SleepAgainstUsual.make(sleptHours: slept, usualHours: usual)
        )
    }

    static func said(_ value: Int, heldBack: Bool = false, drawn: SpiritBand = .steady) -> SpiritReadout.State {
        .reading(SpiritReadout(band: drawn, source: .reported(value: value, observedAt: at(9, 5)), until: at(12, 5), heldBack: heldBack))
    }

    static let skies: [Case] = [
        Case(
            "clear until 14:40, then cloudy until 20:20", sky(.clear, (at(14, 40), .cloudy), (at(20, 20), .rain)),
            "Clear sky: high energy until about 2:45 PM", "天晴：精力充足，大约到 14:45", link: "Then medium until about 8:30 PM"
        ),
        Case(
            "cloudy until 15:00, then rain for good", sky(.cloudy, (at(15), .rain)),
            "Clouds: medium energy until about 3:00 PM", "多云：精力一般，大约到 15:00", link: "Then low for the rest of the day"
        ),
        Case(
            "rain until 11:55, then clear until 18:00", sky(.rain, (at(11, 55), .clear), (at(18), .cloudy)),
            "Rain: low energy until about 12:00 PM", "下雨：精力偏低，大约到 12:00", link: "Then high until about 6:00 PM"
        ),
        Case(
            "clear until noon, then rain until 17:10", sky(.clear, (at(12), .rain), (at(17, 10), .cloudy)),
            "Clear sky: high energy until about 12:00 PM", "天晴：精力充足，大约到 12:00", link: "Then low until about 5:15 PM"
        ),
        Case(
            "rain until noon, then cloudy for good", sky(.rain, (at(12), .cloudy)),
            "Rain: low energy until about 12:00 PM", "下雨：精力偏低，大约到 12:00", link: "Then medium for the rest of the day"
        ),
        Case(
            "cloudy until noon, then clear for good", sky(.cloudy, (at(12), .clear)),
            "Clouds: medium energy until about 12:00 PM", "多云：精力一般，大约到 12:00", link: "Then high for the rest of the day"
        ),
        Case("clear for good", sky(.clear), "Clear sky: high energy for the rest of the day", "天晴：接下来精力都充足"),
        Case("cloudy for good", sky(.cloudy), "Clouds: medium energy for the rest of the day", "多云：接下来精力都一般"),
        Case("rain for good", sky(.rain), "Rain: low energy for the rest of the day", "下雨：接下来精力都偏低"),
        Case("no forecast", sky(nil), "The sky fills in once last night's sleep is here", "等昨晚的睡眠到了，天空才画上"),
    ]

    static let hills: [Case] = [
        Case(
            "Good", hill(.go, percent: 9), "Downhill: your body is well rested", "下坡：身体歇得很好",
            link: "Recovery 9% above your usual, last 7 nights"
        ),
        Case(
            "Normal", hill(.steady, percent: 3), "Flat road: your body is rested as usual", "平路：身体歇得和平常一样",
            link: "Recovery about your usual, last 7 nights"
        ),
        Case(
            "Low", hill(.care, percent: -12), "Uphill: your body needs more rest", "上坡：身体需要多休息",
            link: "Recovery 12% below your usual, last 7 nights"
        ),
        Case(
            "Very low", hill(.recover, percent: -21), "Steep hill: your body needs a real rest", "陡坡：身体需要好好休息",
            link: "Recovery 21% below your usual, last 7 nights"
        ),
        Case(
            "Low, without the number", hill(.care), "Uphill: your body needs more rest", "上坡：身体需要多休息",
            link: "From your heartbeat while asleep, last 7 nights"
        ),
        Case(
            "last night missing", SceneAnswer.hill(.waiting(.lastNight), percent: nil), "The road is dashed until last night's sleep is here",
            "昨晚的睡眠还没到，路先画成虚线"
        ),
        Case(
            "the first days", SceneAnswer.hill(.waiting(.firstData), percent: nil),
            "The road is dashed while Longroad learns what's normal for you", "还在了解你平常的样子，路先画成虚线"
        ),
        Case(
            "no usual range yet", SceneAnswer.hill(.waiting(.notAssessed(.bandNotEstablished)), percent: nil),
            "The road is dashed while Longroad learns what's normal for you", "还在了解你平常的样子，路先画成虚线"
        ),
        Case(
            "travelling", SceneAnswer.hill(.waiting(.notAssessed(.travelNotAssessed)), percent: nil), "No recovery reading today, so the road is dashed",
            "今天没有恢复读数，路先画成虚线"
        ),
    ]

    static let people: [Case] = [
        Case(
            "child, slept longer", you(.child, .sleepLength, slept: 8.5), "You slept longer. You may feel like a kid today",
            "昨晚睡得多，今天可能觉得像个小孩", link: "8 h 30 asleep, usually 7 h 36"
        ),
        Case(
            "child, night heart", you(.child, .nightHeart, slept: 8.5), "You rested well. You may feel like a kid today",
            "昨晚歇得好，今天可能觉得像个小孩"
        ),
        Case(
            "child, moved more", you(.child, .movement), "You moved more yesterday. You may feel like a kid today", "昨天动得多，今天可能觉得像个小孩"
        ),
        Case(
            "child, no single reason", you(.child, .usual, slept: 8.5), "A bit better than usual. You may feel like a kid today",
            "比平常好一点，今天可能觉得像个小孩"
        ),
        Case(
            "middle, a night as long as usual", you(.middle, .usual, slept: 7.2), "You slept as usual. You're your usual self",
            "昨晚睡得和平常一样，你也和平常一样", link: "7 h 12 asleep, usually 7 h 36"
        ),
        Case(
            "middle, after a shorter night", you(.middle, .usual, slept: 7), "You're your usual self today", "今天的你和平常一样",
            link: "7 h asleep, usually 7 h 36"
        ),
        Case("middle, the night's length unknown", you(.middle, .usual), "You're your usual self today", "今天的你和平常一样"),
        Case("travelling", you(.middle, .travel, slept: 7.5), "You changed time zones. You look as usual for now", "你换了时区，这几天先按平常画"),
        Case(
            "old, slept less", you(.old, .sleepLength, slept: 5 + 50.0 / 60), "You slept less. You may feel old today",
            "昨晚睡得少，今天可能觉得有点老", link: "5 h 50 asleep, usually 7 h 36"
        ),
        Case(
            "old, night heart", you(.old, .nightHeart, slept: 6), "You rested poorly. You may feel old today",
            "昨晚没歇好，今天可能觉得有点老"
        ),
        Case(
            "old, late to bed", you(.old, .lateBedtime, slept: 6), "You went to bed late. You may feel old today", "昨晚睡得晚，今天可能觉得有点老"
        ),
        Case("old, moved less", you(.old, .movement), "You moved less yesterday. You may feel old today", "昨天动得少，今天可能觉得有点老"),
        Case("old, strain", you(.old, .strain), "A few hard nights. You may feel old today", "这几晚没歇好，今天可能觉得有点老"),
        Case("old, unwell", you(.old, .unwell), "You said you're not feeling well. Rest today", "你说身体不适，今天多休息"),
        Case(
            "old, no single reason", you(.old, .usual, slept: 6), "A bit worse than usual. You may feel old today",
            "比平常差一点，今天可能觉得有点老"
        ),
        Case("no level yet", SceneAnswer.you(.waiting, sleep: nil), "Waiting for last night's sleep", "在等昨晚的睡眠"),
    ]

    static let every: [Case] = skies + hills + people

    // MARK: The words

    @Test("Every state says its sentence, in both languages, and the line under it", arguments: every)
    func words(_ one: Case) {
        let text = CatalogText.shared
        #expect(text.words(one.answer.sentence, .english) == one.english)
        #expect(text.words(one.answer.sentence, .chinese) == one.chinese)
        #expect(text.words(one.answer.link, .english) == one.link)
        #expect(!text.words(one.answer.link, .chinese).contains("["), "the link is in the catalogue in Chinese too")
    }

    /// The rule of the whole pass: a word of the picture stands only beside what it means, in the same sentence.
    @Test("No picture word without its meaning", arguments: every, CatalogText.Language.allCases)
    func pictureWordsCarryTheirMeaning(_ one: Case, _ language: CatalogText.Language) {
        let words: String = CatalogText.shared.words(one.answer.sentence, language).lowercased()
        let pictured: [String: [String]] = language == .english
            ? ["clear sky": ["energy"], "clouds": ["energy"], "rain": ["energy"], "downhill": ["rest"], "flat road": ["rest"],
               "uphill": ["rest"], "steep hill": ["rest"], "dashed": ["sleep", "normal", "recover"], "the sky": ["sleep"]]
            : ["天晴": ["精力"], "多云": ["精力"], "下雨": ["精力"], "下坡": ["歇"], "平路": ["歇"], "上坡": ["休息"], "陡坡": ["休息"],
               "虚线": ["睡眠", "平常", "恢复"], "天空": ["睡眠"]]
        for (word, meanings) in pictured where words.contains(word) {
            #expect(meanings.contains(where: words.contains), "\(one.state): \"\(word)\" stands without its meaning in \"\(words)\"")
        }
        #expect(!words.contains("figure") && !words.contains("score") && !words.contains("hrv"), "\(words)")
    }

    @Test("Each part opens its own page")
    func pages() {
        #expect(Self.skies.allSatisfy { $0.answer.part == .sky && $0.answer.part.page == .weather })
        #expect(Self.hills.allSatisfy { $0.answer.part == .hill && $0.answer.part.page == .slope })
        #expect(Self.people.allSatisfy { $0.answer.part == .you && $0.answer.part.page == .figureAge })
    }

    // MARK: The times

    @Test("A change within the next minutes is said as a time still to come, and the one after it later still")
    func timesFollowEachOther() {
        // Both changes round to the same quarter hour, the first of them to one that is already over at 10:00.
        let answer = Self.sky(.clear, (Self.at(10, 5), .rain), (Self.at(10, 20), .cloudy))
        let text = CatalogText.shared
        #expect(text.words(answer.sentence, .english) == "Clear sky: high energy until about 10:15 AM")
        #expect(text.words(answer.link, .english) == "Then low until about 10:30 AM")
    }

    // MARK: The person's own answer

    /// The sky, the person's answer (1 to 5), and the line in each language; nil: none.
    static let ownWords: [(weather: Weather, value: Int, english: String?, chinese: String?)] = [
        (.clear, 1, "You said low at 9:05 AM", "你在 9:05 说精力偏低"),
        (.clear, 2, "You said low at 9:05 AM", "你在 9:05 说精力偏低"),
        (.clear, 3, "You said medium at 9:05 AM", "你在 9:05 说精力一般"),
        (.rain, 5, "You said high at 9:05 AM", "你在 9:05 说精力充足"),
        (.clear, 5, nil, nil), (.clear, 4, nil, nil), (.cloudy, 3, nil, nil), (.rain, 2, nil, nil), (.rain, 1, nil, nil),
    ]

    @Test("What the person said shows only where it is another word than the sky's", arguments: ownWords)
    func saidDiffers(weather: Weather, value: Int, english: String?, chinese: String?) {
        let answer = Self.sky(weather, spirit: Self.said(value))
        #expect(answer.said.map { CatalogText.shared.words($0, .english) } == english)
        #expect(answer.said.map { CatalogText.shared.words($0, .chinese) } == chinese)
    }

    @Test("Without a forecast their answer is all there is to say, so its line stands whatever it is", arguments: [
        (1, "You said low at 9:05 AM"), (2, "You said low at 9:05 AM"), (3, "You said medium at 9:05 AM"), (4, "You said high at 9:05 AM"),
        (5, "You said high at 9:05 AM"),
    ])
    func saidWithoutAForecast(value: Int, line: String) {
        let answer = Self.sky(nil, spirit: Self.said(value))
        #expect(CatalogText.shared.words(answer.sentence, .english) == "The sky fills in once last night's sleep is here")
        #expect(answer.said.map { CatalogText.shared.words($0, .english) } == line)
        #expect(Self.sky(nil, spirit: .unknown(lastAnswerAt: Self.at(6))).said == nil, "an answer that has run out is not said")
    }

    @Test("On a day of strain the line keeps the word the person chose, not the one he is drawn at")
    func saidOnAStrainDay() {
        let answer = Self.sky(.rain, spirit: Self.said(5, heldBack: true, drawn: .low))
        #expect(answer.said.map { CatalogText.shared.words($0, .english) } == "You said high at 9:05 AM")
    }

    @Test("An estimate is not something the person said")
    func estimatesAreNotSaid() {
        let estimate = SpiritReadout.State.reading(
            SpiritReadout(band: .drained, source: .estimated(lastAnswerAt: Self.at(6)), until: nil, heldBack: false)
        )
        #expect(Self.sky(.clear, spirit: estimate).said == nil)
        #expect(Self.sky(.clear, spirit: .unknown(lastAnswerAt: Self.at(6))).said == nil)
    }

    // MARK: The week beside the usual

    /// The hill, where the week's mean stands in the usual range (`bandPosition`: beyond 1 is out of it), its per cent off the usual
    /// (`ReadinessSummary.percentOffUsual`), and the line.
    static let weeks: [(tier: StatusTier, bandPosition: Double, percent: Int, link: String)] = [
        (.go, 1.4, 5, "Recovery 5% above your usual, last 7 nights"), (.go, 1.4, 12, "Recovery 12% above your usual, last 7 nights"),
        (.care, -1.4, -5, "Recovery 5% below your usual, last 7 nights"),
        (.steady, 0, 0, "Recovery about your usual, last 7 nights"), (.steady, 0.5, 4, "Recovery about your usual, last 7 nights"),
        (.steady, -0.5, -4, "Recovery about your usual, last 7 nights"),
        // Inside the usual range a number still says "as usual".
        (.steady, 0.8, 8, "Recovery 8% above your usual, last 7 nights"),
        (.steady, -0.8, -8, "Recovery 8% below your usual, last 7 nights"),
    ]
    /// The number would say something else than the hill, or there is none.
    static let otherWeeks: [(tier: StatusTier, bandPosition: Double, percent: Int?)] = [
        (.go, 0.9, 4), (.go, -0.2, -2), (.care, -0.9, -3), (.care, 0.4, 6), (.recover, 0.1, 1), (.recover, 1.2, 11),
        (.steady, -1.3, -14), (.steady, 1.3, 14), (.care, -1.4, nil), (.steady, 0, nil),
    ]

    @Test("The week in percent of the person's usual, from five percent up; under it, as usual", arguments: weeks)
    func weekFacts(tier: StatusTier, bandPosition: Double, percent: Int, link: String) {
        let answer = Self.hill(tier, percent: percent, bandPosition: bandPosition)
        #expect(CatalogText.shared.words(answer.link, .english) == link)
    }

    @Test("A held hill, a hill steep for one night, or no number: the line says what the hill reads", arguments: otherWeeks)
    func weekWithoutItsNumber(tier: StatusTier, bandPosition: Double, percent: Int?) {
        let answer = Self.hill(tier, percent: percent, bandPosition: bandPosition)
        #expect(CatalogText.shared.words(answer.link, .english) == "From your heartbeat while asleep, last 7 nights")
    }

    @Test("In Chinese the week's numbers stand in their own places")
    func weekInChinese() {
        func words(_ tier: StatusTier, _ percent: Int?) -> String { CatalogText.shared.words(Self.hill(tier, percent: percent).link, .chinese) }
        #expect(words(.care, -12) == "恢复比平常低 12%，最近 7 晚")
        #expect(words(.go, 9) == "恢复比平常高 9%，最近 7 晚")
        #expect(words(.steady, 1) == "恢复和平常差不多，最近 7 晚")
        #expect(words(.steady, nil) == "看的是最近 7 晚睡着时的心跳")
    }

    // MARK: Last night beside the usual

    @Test("Both numbers or none, and none that contradicts the sentence")
    func sleepFacts() {
        #expect(Self.you(.old, .sleepLength, slept: 5, usual: nil).fact == nil, "no usual yet")
        #expect(Self.you(.old, .sleepLength, slept: nil).fact == nil, "no night's length")
        #expect(Self.you(.old, .sleepLength, slept: 8).fact == nil, "you slept less, 8 h against a usual 7 h 36")
        #expect(Self.you(.child, .sleepLength, slept: 7).fact == nil, "you slept longer, 7 h against a usual 7 h 36")
        #expect(Self.you(.old, .sleepLength, slept: 7.6).fact == nil, "the same length is not less")
        #expect(Self.you(.old, .sleepLength, slept: 7.1).fact == nil, "30 minutes less is as usual on every other morning")
        #expect(Self.you(.old, .sleepLength, slept: 7.05).fact != nil && Self.you(.child, .sleepLength, slept: 8.15).fact != nil)
        #expect(Self.you(.child, .sleepLength, slept: 8.1).fact == nil, "and so is 30 minutes more")
        #expect(Self.you(.middle, .usual, slept: 9).fact != nil, "on an ordinary day the two simply stand side by side")
    }

    // MARK: A day without a sentence of its own

    /// What answers on a day, what is known of the person and of the sky, and the words Home then says by itself; nil: none.
    struct Wordless: Sendable, CustomTestStringConvertible {
        let day: String
        let parts: [ScenePart]
        let person: FigureAgeReadout.State
        let sky: WeatherReadout.State
        let words: String?

        init(
            _ day: String, _ parts: [ScenePart] = ScenePart.allCases, person: FigureAgeReadout.State = .waiting,
            sky: WeatherReadout.State = .waiting, words: String?
        ) {
            self.day = day
            self.parts = parts
            self.person = person
            self.sky = sky
            self.words = words
        }

        var testDescription: String { day }
    }

    static let shortNight = FigureAgeReadout.State.reading(FigureAgeReadout(level: .old, reason: .sleepLength))
    static let clearSky: WeatherReadout.State = WeatherReadout.make(
        snapshot: ReadoutFixtures.snapshot(
            weather: .clear, timeline: [WeatherTransition(at: at(14, 40), weather: .cloudy)], sketch: [], generatedAt: at(7)
        ),
        at: at(10)
    )

    static let wordlessDays: [Wordless] = [
        Wordless("the first weeks, after a short night", person: shortNight, sky: clearSky, words: "You slept less. You may feel old today"),
        Wordless("the person is known, the sky is not", person: shortNight, words: "You slept less. You may feel old today"),
        Wordless(
            "the first own picture: nothing to compare the person with yet", sky: clearSky, words: "Clear sky: high energy until about 2:45 PM"
        ),
        Wordless(
            "body age is off, so the person does not answer", [.sky, .hill], person: shortNight, sky: clearSky,
            words: "Clear sky: high energy until about 2:45 PM"
        ),
        Wordless("neither the person nor the sky is known", words: "The road is dashed while Longroad learns what's normal for you"),
        Wordless(
            "body age is off and the sky is empty", [.sky, .hill], person: shortNight, words: "The road is dashed while Longroad learns what's normal for you"
        ),
        Wordless("nothing answers yet: the readings are not in", [], person: shortNight, sky: clearSky, words: nil),
    ]

    /// Until later on 25 December 2026 the scene Home stood without a word on these days. For somebody new that is every ordinary day:
    /// the walk and the bedtime open 42 days after the first scored night.
    @Test("A day without a sentence is told by the person, else by the sky, else by the hill, in the words of their answers", arguments: wordlessDays)
    func wordlessDay(_ day: Wordless) {
        let answer: SceneAnswer? = SceneAnswer.speaker(among: day.parts, person: day.person, sky: day.sky).map { part in
            switch part {
            case .sky: .sky(day.sky, spirit: .waiting, at: Self.at(10), calendar: Self.calendar)
            case .hill: .hill(.waiting(.firstData), percent: nil)
            case .you: .you(day.person, sleep: nil)
            }
        }
        #expect(answer.map { CatalogText.shared.words($0.sentence, .english) } == day.words)
    }

    @Test("Lengths of time as a sentence says them", arguments: [
        (350, "5 h 50", "5 小时 50 分"), (303, "5 h 03", "5 小时 03 分"), (480, "8 h", "8 小时"), (45, "45 min", "45 分钟"),
    ])
    func durations(minutes: Int, english: String, chinese: String) throws {
        let line = CatalogLine.duration(DurationParts(hours: minutes / 60, minutes: minutes % 60))
        #expect(CatalogText.shared.words(line, .english) == english)
        #expect(CatalogText.shared.words(line, .chinese) == chinese)
    }
}
