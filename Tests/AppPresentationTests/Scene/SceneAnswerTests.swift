import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// What a part of the picture says by itself: Home's headline on a day without a sentence of its own, in the words its page begins with
/// (D-UI-25 and D-UI-28, 25 December 2026): every state of the sky, the hill and the person, in both languages, from the catalogue itself.
///
/// Until later that day a touch on Home was answered with it, and with a fact under it (D-UI-29); what stands beside the usual is the pages'
/// to say now (`RecoveryPageTests`, `YouPageTests`, `EnergyPageTests`).
struct SceneAnswerTests {

    /// One state, its sentence, and the words it is read as.
    struct Case: Sendable, CustomTestStringConvertible {
        let state: String
        let answer: SceneAnswer
        let english: String
        let chinese: String

        init(_ state: String, _ answer: SceneAnswer, _ english: String, _ chinese: String) {
            self.state = state
            self.answer = answer
            self.english = english
            self.chinese = chinese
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
    static func sky(_ weather: Weather?, _ later: (Date, Weather)...) -> SceneAnswer {
        let snapshot: SceneSnapshot = ReadoutFixtures.snapshot(
            weather: weather, timeline: later.map { WeatherTransition(at: $0.0, weather: $0.1) }, sketch: weather == nil ? [.emptySky] : [],
            generatedAt: at(7)
        )
        return SceneAnswer.sky(WeatherReadout.make(snapshot: snapshot, at: at(10)), at: at(10), calendar: calendar)
    }

    static func hill(_ tier: StatusTier) -> SceneAnswer {
        SceneAnswer.hill(SlopeReadout.make(report: ReadoutFixtures.report(tier: tier), sceneIsDashed: false, firstRun: false))
    }

    static func you(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, slept: Double? = nil) -> SceneAnswer {
        SceneAnswer.you(
            .reading(FigureAgeReadout(level: level, reason: reason)), sleep: SleepAgainstUsual.make(sleptHours: slept, usualHours: 7.6)
        )
    }

    static let skies: [Case] = [
        Case(
            "clear until 14:40, then cloudy until 20:20", sky(.clear, (at(14, 40), .cloudy), (at(20, 20), .rain)),
            "Clear sky: high energy until about 2:45 PM", "天晴：精力充足，大约到 14:45"
        ),
        Case(
            "cloudy until 15:00, then rain for good", sky(.cloudy, (at(15), .rain)),
            "Clouds: medium energy until about 3:00 PM", "多云：精力一般，大约到 15:00"
        ),
        Case(
            "rain until 11:55, then clear until 18:00", sky(.rain, (at(11, 55), .clear), (at(18), .cloudy)),
            "Rain: low energy until about 12:00 PM", "下雨：精力偏低，大约到 12:00"
        ),
        Case(
            "clear until noon, then rain until 17:10", sky(.clear, (at(12), .rain), (at(17, 10), .cloudy)),
            "Clear sky: high energy until about 12:00 PM", "天晴：精力充足，大约到 12:00"
        ),
        Case(
            "rain until noon, then cloudy for good", sky(.rain, (at(12), .cloudy)),
            "Rain: low energy until about 12:00 PM", "下雨：精力偏低，大约到 12:00"
        ),
        Case(
            "cloudy until noon, then clear for good", sky(.cloudy, (at(12), .clear)),
            "Clouds: medium energy until about 12:00 PM", "多云：精力一般，大约到 12:00"
        ),
        Case("clear for good", sky(.clear), "Clear sky: high energy for the rest of the day", "天晴：接下来精力都充足"),
        Case("cloudy for good", sky(.cloudy), "Clouds: medium energy for the rest of the day", "多云：接下来精力都一般"),
        Case("rain for good", sky(.rain), "Rain: low energy for the rest of the day", "下雨：接下来精力都偏低"),
        Case("no forecast", sky(nil), "The sky fills in once last night's sleep is here", "等昨晚的睡眠到了，天空才画上"),
    ]

    static let hills: [Case] = [
        Case("Good", hill(.go), "Downhill: your body is well rested", "下坡：身体歇得很好"),
        Case("Normal", hill(.steady), "Flat road: your body is rested as usual", "平路：身体歇得和平常一样"),
        Case("Low", hill(.care), "Uphill: your body needs more rest", "上坡：身体需要多休息"),
        Case("Very low", hill(.recover), "Steep hill: your body needs a real rest", "陡坡：身体需要好好休息"),
        Case(
            "last night missing", SceneAnswer.hill(.waiting(.lastNight)), "The road is dashed until last night's sleep is here",
            "昨晚的睡眠还没到，路先画成虚线"
        ),
        Case(
            "the first days", SceneAnswer.hill(.waiting(.firstData)), "The road is dashed while Longroad learns what's normal for you",
            "还在了解你平常的样子，路先画成虚线"
        ),
        Case(
            "no usual range yet", SceneAnswer.hill(.waiting(.notAssessed(.bandNotEstablished))),
            "The road is dashed while Longroad learns what's normal for you", "还在了解你平常的样子，路先画成虚线"
        ),
        Case(
            "travelling", SceneAnswer.hill(.waiting(.notAssessed(.travelNotAssessed))), "No recovery reading today, so the road is dashed",
            "今天没有恢复读数，路先画成虚线"
        ),
    ]

    static let people: [Case] = [
        Case(
            "child, slept longer", you(.child, .sleepLength, slept: 8.5), "You slept longer. You may feel like a kid today",
            "昨晚睡得多，今天可能觉得像个小孩"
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
            "昨晚睡得和平常一样，你也和平常一样"
        ),
        Case("middle, after a shorter night", you(.middle, .usual, slept: 7), "You're your usual self today", "今天的你和平常一样"),
        Case("middle, the night's length unknown", you(.middle, .usual), "You're your usual self today", "今天的你和平常一样"),
        Case("travelling", you(.middle, .travel, slept: 7.5), "You changed time zones. You look as usual for now", "你换了时区，这几天先按平常画"),
        Case(
            "old, slept less", you(.old, .sleepLength, slept: 5 + 50.0 / 60), "You slept less. You may feel old today",
            "昨晚睡得少，今天可能觉得有点老"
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

    @Test("Every state says its sentence, in both languages", arguments: every)
    func words(_ one: Case) {
        #expect(CatalogText.shared.words(one.answer.sentence, .english) == one.english)
        #expect(CatalogText.shared.words(one.answer.sentence, .chinese) == one.chinese)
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

    // MARK: The times

    @Test("A change within the next minutes is said as a time still to come")
    func timesToCome() {
        // 10:05 rounds to a quarter hour that is already over at 10:00.
        let answer = Self.sky(.clear, (Self.at(10, 5), .rain), (Self.at(10, 20), .cloudy))
        #expect(CatalogText.shared.words(answer.sentence, .english) == "Clear sky: high energy until about 10:15 AM")
    }

    // MARK: Last night beside the usual

    /// The line under the person's sentence on the page You today.
    @Test("Both hours or none, and none that contradicts the sentence")
    func hoursBearTheSentenceOut() {
        func line(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason, _ slept: Double?, usual: Double? = 7.6) -> CatalogLine? {
            let person: FigureAgeReadout.State = .reading(FigureAgeReadout(level: level, reason: reason))
            let sleep: SleepAgainstUsual? = SleepAgainstUsual.make(sleptHours: slept, usualHours: usual)
            return YouPage.answer(person: person, mark: .off, sleep: sleep, bedtime: nil, steps: nil, call: .open, isEvening: false).line
        }
        #expect(line(.old, .sleepLength, 5, usual: nil) == nil && line(.old, .sleepLength, nil) == nil, "half of the pair says nothing")
        #expect(line(.old, .sleepLength, 8) == nil, "you slept less, 8h against a usual 7h 36m")
        #expect(line(.child, .sleepLength, 7) == nil, "you slept longer, 7h against a usual 7h 36m")
        #expect(line(.old, .sleepLength, 7.6) == nil, "the same length is not less")
        #expect(line(.old, .sleepLength, 7.1) == nil && line(.child, .sleepLength, 8.1) == nil, "30 minutes are as usual on every other morning")
        #expect(line(.old, .sleepLength, 7.05) != nil && line(.child, .sleepLength, 8.15) != nil)
        #expect(line(.middle, .usual, 9) != nil, "on an ordinary day the two simply stand side by side")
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
    @Test("A day without a sentence is told by the person, else by the sky, else by the hill, in their own sentences", arguments: wordlessDays)
    func wordlessDay(_ day: Wordless) {
        let answer: SceneAnswer? = SceneAnswer.speaker(among: day.parts, person: day.person, sky: day.sky).map { part in
            switch part {
            case .sky: .sky(day.sky, at: Self.at(10), calendar: Self.calendar)
            case .hill: .hill(.waiting(.firstData))
            case .you: .you(day.person, sleep: nil)
            }
        }
        #expect(answer.map { CatalogText.shared.words($0.sentence, .english) } == day.words)
    }

    /// The spaces inside are no-break spaces: no line ends in the middle of a length.
    @Test("Lengths of time as every page says them", arguments: [
        (350, "5h\u{00A0}50m", "5\u{00A0}小时\u{00A0}50\u{00A0}分"), (425, "7h\u{00A0}5m", "7\u{00A0}小时\u{00A0}5\u{00A0}分"),
        (420, "7h", "7\u{00A0}小时"), (45, "45\u{00A0}min", "45\u{00A0}分钟"),
    ])
    func durations(minutes: Int, english: String, chinese: String) throws {
        let line = CatalogLine.duration(DurationParts(hours: minutes / 60, minutes: minutes % 60))
        #expect(CatalogText.shared.words(line, .english) == english)
        #expect(CatalogText.shared.words(line, .chinese) == chinese)
    }
}
