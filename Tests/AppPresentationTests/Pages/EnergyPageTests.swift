import AppPresentation
import Foundation
import SceneEngine
import Testing
import VitalsCore

/// The page behind a tap on the sky, state by state (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2). It is ten o'clock in every one.
struct EnergyPageTests {

    private static func at(_ hour: Int, _ minute: Int = 0) -> Date { SceneAnswerTests.at(hour, minute) }

    private static func forecast(_ now: Weather?, _ later: [(Date, Weather)] = []) -> WeatherReadout.State {
        let timeline: [WeatherTransition] = later.map { WeatherTransition(at: $0.0, weather: $0.1) }
        let snapshot: SceneSnapshot = ReadoutFixtures.snapshot(
            weather: now, timeline: timeline, sketch: now == nil ? [.emptySky] : [], generatedAt: at(7)
        )
        return WeatherReadout.make(snapshot: snapshot, at: at(10))
    }

    private static func answer(
        _ now: Weather?, _ later: [(Date, Weather)] = [], spirit: SpiritReadout.State = .waiting, call: DayCall = .open
    ) -> PageAnswer {
        EnergyPage.answer(sky: forecast(now, later), spirit: spirit, call: call, at: at(10), calendar: SceneAnswerTests.calendar)
    }

    struct Day: Sendable, CustomTestStringConvertible {
        let now: Weather
        let later: [(Date, Weather)]
        let words: PageWords
        let easy: String
        /// The line on its card in Details.
        let card: String

        var testDescription: String { "\(now), \(later.map { "\($0.1)" })" }
    }

    static let days: [Day] = [
        Day(
            now: .clear, later: [(at(16, 55), .cloudy), (at(20, 30), .rain)],
            words: PageWords("High energy now", nil, "Do the hardest thing before 5:00 PM."),
            easy: "Your body still needs rest today. If something matters, do it before 5:00 PM.", card: "Medium from about 5:00 PM"
        ),
        Day(
            now: .cloudy, later: [(at(11, 30), .clear), (at(20, 30), .rain)],
            words: PageWords("Medium energy now", nil, "Do the hardest thing after 11:30 AM."),
            easy: "Your body still needs rest today. If something matters, do it after 11:30 AM.", card: "High from about 11:30 AM"
        ),
        Day(
            now: .cloudy, later: [(at(17, 15), .rain)],
            words: PageWords("Medium energy now", nil, "Do what matters before 5:15 PM, then take it easy."),
            easy: "Your body still needs rest today. If something matters, do it before 5:15 PM.", card: "Low from about 5:15 PM"
        ),
        Day(
            now: .rain, later: [(at(12, 15), .cloudy)],
            words: PageWords("Low energy now", nil, "Keep to easy tasks until about 12:15 PM, or rest."),
            easy: "Keep to easy tasks until about 12:15 PM, or rest.", card: "Medium from about 12:15 PM"
        ),
        Day(
            now: .rain, later: [(at(12), .clear), (at(18), .cloudy)],
            words: PageWords("Low energy now", nil, "Do the hardest thing after 12:00 PM."),
            easy: "Your body still needs rest today. If something matters, do it after 12:00 PM.", card: "High from about 12:00 PM"
        ),
        Day(
            now: .clear, later: [], words: PageWords("High energy now", nil, "Do the hardest thing now."),
            easy: "Your body still needs rest today. If something matters, do it now.", card: "For the rest of the day"
        ),
        Day(
            now: .cloudy, later: [], words: PageWords("Medium energy now", nil, "Do what matters first, then take it easy."),
            easy: "Your body still needs rest today. If something matters, do it now.", card: "For the rest of the day"
        ),
        Day(
            now: .rain, later: [], words: PageWords("Low energy now", nil, "Keep to easy tasks, or rest."),
            easy: "Keep to easy tasks, or rest.", card: "For the rest of the day"
        ),
    ]

    @Test("By what comes next, and on an easy day only what matters is placed", arguments: days)
    func words(_ day: Day) {
        let answer = Self.answer(day.now, day.later)
        #expect(PageWords(answer, .english) == day.words)
        #expect(PageWords.isWholeInChinese(answer))
        for reason in DayCall.Reason.allCases where reason != .unwell {
            let easy = Self.answer(day.now, day.later, call: .easy(reason))
            #expect(easy.advice.map { CatalogText.shared.words($0, .english) } == day.easy)
            #expect(PageWords.isWholeInChinese(easy))
        }
        #expect(Self.answer(day.now, day.later, call: .easy(.unwell)).advice == CatalogLine("detail.advice.unwell"))
        for bedtime in [DayCall.bedEarlier(minutes: 40), .bed(by: Self.at(22, 45)), .bedNow(after: Self.at(22, 45))] {
            #expect(Self.answer(day.now, day.later, call: bedtime).advice == bedtime.sentence)
        }
        #expect(Self.answer(day.now, day.later, call: .evening) == answer, "the hour alone changes nothing: the forecast knows what is left")
    }

    /// Nothing stands under the headline (25 December 2026: "Until about 11:30 AM" stood three times on the page), so the header and the box
    /// carry the time, and it is one time.
    @Test("When the energy turns is in the header, and the box says the same time", arguments: days)
    func oneTime(_ day: Day) throws {
        let sky: WeatherReadout.State = Self.forecast(day.now, day.later)
        let stretches: [EnergyPage.Stretch] = EnergyPage.stretches(sky, at: Self.at(10), calendar: SceneAnswerTests.calendar)
        #expect(stretches.count == day.later.count + 1)
        guard stretches.count > 1 else { return }
        let from: Date = try #require(stretches[1].from)
        let clock: String = CatalogText.shared.words(CatalogLine("home.energy.until \(CatalogLine.text)", .time(from)), .english)
            .replacingOccurrences(of: "Until about ", with: "")
        #expect(day.easy.contains(clock) && (day.words.advice ?? "").contains(clock))
    }

    private static func card(_ sky: WeatherReadout.State, _ spirit: SpiritReadout.State = .waiting) -> CatalogLine? {
        EnergyPage.cardLine(sky: sky, spirit: spirit, at: at(10), calendar: SceneAnswerTests.calendar)
    }

    @Test("Its card in Details: what comes next, and when", arguments: days)
    func card(_ day: Day) throws {
        let line: CatalogLine = try #require(Self.card(Self.forecast(day.now, day.later), Self.said(1, .drained)), "the forecast goes before an answer")
        #expect(CatalogText.shared.words(line, .english) == day.card)
        #expect(!CatalogText.shared.words(line, .chinese).contains("%"))
    }

    @Test("The card names the next level with the word that will then stand on it", arguments: CatalogText.Language.allCases)
    func cardWords(language: CatalogText.Language) throws {
        let levels: [(Weather, String)] = [(.clear, "clear"), (.cloudy, "cloudy"), (.rain, "rain")]
        for (weather, key) in levels {
            let line: CatalogLine = try #require(Self.card(Self.forecast(weather == .clear ? .rain : .clear, [(Self.at(17), weather)])))
            let level: String = CatalogText.shared.words(CatalogLine("detail.weather.word.\(key)"), language)
            #expect(CatalogText.shared.words(line, language).contains(level), "\(key)")
        }
    }

    // MARK: Without a forecast

    private static func said(_ value: Int, _ band: SpiritBand) -> SpiritReadout.State {
        .reading(SpiritReadout(band: band, source: .reported(value: value, observedAt: at(9, 5)), until: at(12, 5), heldBack: false))
    }

    @Test("What the person said counts while it lasts")
    func ownAnswer() {
        #expect(PageWords(Self.answer(nil, spirit: Self.said(5, .high)), .english)
            == PageWords("High energy now", "From your answer at 9:05 AM", "Do the hardest thing now."))
        #expect(PageWords(Self.answer(nil, spirit: Self.said(3, .steady)), .english)
            == PageWords("Medium energy now", "From your answer at 9:05 AM", "Do what matters first, then take it easy."))
        #expect(PageWords(Self.answer(nil, spirit: Self.said(1, .drained)), .english)
            == PageWords("Low energy now", "From your answer at 9:05 AM", "Keep to easy tasks, or rest."))
        #expect(PageWords.isWholeInChinese(Self.answer(nil, spirit: Self.said(5, .high))))
        #expect(Self.card(Self.forecast(nil), Self.said(5, .high)).map { CatalogText.shared.words($0, .english) } == "From your answer at 9:05 AM")
        #expect(Self.card(.waiting) == nil && Self.card(.waiting, .unknown(lastAnswerAt: Self.at(6))) == nil)
    }

    @Test("Nothing known: what is missing, and the one thing that fills it in", arguments: [SpiritReadout.State.waiting, .unknown(lastAnswerAt: nil)])
    func unknown(_ spirit: SpiritReadout.State) {
        #expect(PageWords(Self.answer(nil, spirit: spirit), .english) == PageWords(
            "We can't tell your energy yet", "We need last night's sleep, or your own answer.",
            "Tap “How do you feel?”, and it shows here."
        ))
    }

    /// Their own mark that they are unwell comes before the box that asks; the button stays, since the line still asks, and there the mark is
    /// taken back.
    @Test("Nothing known on a day they said they are unwell: rest, and the button all the same")
    func unknownAndUnwell() {
        for spirit in [SpiritReadout.State.waiting, .unknown(lastAnswerAt: Self.at(6))] {
            let answer = Self.answer(nil, spirit: spirit, call: .easy(.unwell))
            #expect(answer.advice.map { CatalogText.shared.words($0, .english) } == "You said you're not feeling well. Rest today.")
            #expect(answer.line == Self.answer(nil, spirit: spirit).line && EnergyPage.asksForAnswer(sky: Self.forecast(nil), spirit: spirit))
        }
    }

    /// The first two readers looked for "How do you feel?" on the page (25 December 2026). The button stands under the box that asks for it,
    /// and under no other.
    @Test("The page offers the check-in where its box asks for an answer, and nowhere else")
    func checkIn() {
        let ask = CatalogLine("detail.energy.do.answer")
        for sky in [nil, Weather.clear, .cloudy, .rain] {
            for spirit in [SpiritReadout.State.waiting, .unknown(lastAnswerAt: nil), .unknown(lastAnswerAt: Self.at(6)), Self.said(3, .steady)] {
                let asks: Bool = EnergyPage.asksForAnswer(sky: Self.forecast(sky), spirit: spirit)
                #expect(asks == (Self.answer(sky, spirit: spirit).advice == ask), "\(String(describing: sky)), \(spirit)")
            }
        }
        #expect(EnergyPage.asksForAnswer(sky: .waiting, spirit: .waiting) && !EnergyPage.asksForAnswer(sky: .waiting, spirit: Self.said(1, .drained)))
    }

    @Test("An answer from too long ago says so")
    func expired() {
        let answer = Self.answer(nil, spirit: .unknown(lastAnswerAt: Self.at(6)))
        #expect(answer.line.map { CatalogText.shared.words($0, .english) } == "Your answer from 6:00 AM is too old, and last night's sleep isn't here yet.")
        #expect(PageWords.isWholeInChinese(answer))
    }

    // MARK: What it is

    @Test("That it is a guess, and what it rests on as far as that is known")
    func whatItIs() {
        let slept = DurationParts(hours: 7, minutes: 30)
        let sky: WeatherReadout.State = Self.forecast(.cloudy)
        func words(_ slept: DurationParts?, _ woke: Date?, _ language: CatalogText.Language = .english) -> String? {
            EnergyPage.whatItIs(sky: sky, spirit: .waiting, slept: slept, awakeSince: woke).map { CatalogText.shared.words($0, language) }
        }
        #expect(words(slept, Self.at(6, 40)) == "This is our best guess for your energy. You slept 7h\u{00A0}30m and have been awake since 6:40 AM.")
        #expect(words(slept, nil) == "This is our best guess for your energy. You slept 7h\u{00A0}30m.")
        #expect(words(nil, Self.at(6, 40)) == "This is our best guess for your energy. You've been awake since 6:40 AM.")
        #expect(words(nil, nil) == "This is our best guess for your energy.")
        #expect(words(slept, nil, .chinese) == "这是对你精力的估计：你睡了 7\u{00A0}小时\u{00A0}30\u{00A0}分。" && words(nil, nil, .chinese) == "这是对你精力的估计。")
        #expect(words(slept, Self.at(6, 40), .chinese)?.hasPrefix("这是对你精力的估计：你睡了 7\u{00A0}小时\u{00A0}30\u{00A0}分，") == true)
    }

    @Test("Without a forecast nothing is called a guess: with an answer, what last night's sleep adds; else the line has said it")
    func noForecast() {
        func words(_ spirit: SpiritReadout.State) -> String? {
            EnergyPage.whatItIs(sky: Self.forecast(nil), spirit: spirit, slept: DurationParts(hours: 7, minutes: 30), awakeSince: Self.at(6, 40))
                .map { CatalogText.shared.words($0, .english) }
        }
        #expect(words(Self.said(3, .steady)) == "When last night's sleep arrives, the rest of the day shows here too.")
        #expect(words(.waiting) == nil && words(.unknown(lastAnswerAt: Self.at(6))) == nil)
    }

    // MARK: The header

    @Test("The header: now and the next two changes, each from the time the sentences give")
    func stretches() {
        let sky: WeatherReadout.State = Self.forecast(.cloudy, [(Self.at(11, 28), .clear), (Self.at(20, 26), .rain), (Self.at(22), .cloudy)])
        let stretches = EnergyPage.stretches(sky, at: Self.at(10), calendar: SceneAnswerTests.calendar)
        #expect(stretches.map(\.weather) == [.cloudy, .clear, .rain] && stretches.map(\.energy) == [.medium, .high, .low])
        #expect(stretches.map(\.from) == [nil, Self.at(11, 30), Self.at(20, 30)])
        #expect(EnergyPage.stretches(Self.forecast(.clear), at: Self.at(10), calendar: SceneAnswerTests.calendar).map(\.from) == [nil])
        #expect(EnergyPage.stretches(.waiting, at: Self.at(10), calendar: SceneAnswerTests.calendar).isEmpty)
    }
}
