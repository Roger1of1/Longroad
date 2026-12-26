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

        var testDescription: String { "\(now), \(later.map { "\($0.1)" })" }
    }

    static let days: [Day] = [
        Day(
            now: .clear, later: [(at(16, 55), .cloudy), (at(20, 30), .rain)],
            words: PageWords("High energy now", "Until about 5:00 PM", "Do the hardest thing before 5:00 PM."),
            easy: "Take it easy today. If something matters, do it before 5:00 PM."
        ),
        Day(
            now: .cloudy, later: [(at(11, 30), .clear), (at(20, 30), .rain)],
            words: PageWords("Medium energy now", "Until about 11:30 AM", "Save the hardest thing for after 11:30 AM."),
            easy: "Take it easy today. If something matters, do it after 11:30 AM."
        ),
        Day(
            now: .cloudy, later: [(at(17, 15), .rain)],
            words: PageWords("Medium energy now", "Until about 5:15 PM", "Do what matters before 5:15 PM, then keep it light."),
            easy: "Take it easy today. If something matters, do it before 5:15 PM."
        ),
        Day(
            now: .rain, later: [(at(12, 15), .cloudy)],
            words: PageWords("Low energy now", "Until about 12:15 PM", "Keep to easy tasks until about 12:15 PM, or rest."),
            easy: "Keep to easy tasks until about 12:15 PM, or rest."
        ),
        Day(
            now: .rain, later: [(at(12), .clear), (at(18), .cloudy)],
            words: PageWords("Low energy now", "Until about 12:00 PM", "Save the hardest thing for after 12:00 PM."),
            easy: "Take it easy today. If something matters, do it after 12:00 PM."
        ),
        Day(
            now: .clear, later: [], words: PageWords("High energy now", "For the rest of the day", "Do the hardest thing now."),
            easy: "Take it easy today. If something matters, do it now."
        ),
        Day(
            now: .cloudy, later: [], words: PageWords("Medium energy now", "For the rest of the day", "Do what matters first, then keep it light."),
            easy: "Take it easy today. If something matters, do it now."
        ),
        Day(
            now: .rain, later: [], words: PageWords("Low energy now", "For the rest of the day", "Keep to easy tasks, or rest."),
            easy: "Keep to easy tasks, or rest."
        ),
    ]

    @Test("By what comes next, and on an easy day only what matters is placed", arguments: days)
    func words(_ day: Day) {
        let answer = Self.answer(day.now, day.later)
        #expect(PageWords(answer, .english) == day.words)
        #expect(PageWords.isWholeInChinese(answer))
        for reason in [DayCall.Reason.hardNight, .hardDays, .hardNights, .lowRecovery] {
            let easy = Self.answer(day.now, day.later, call: .easy(reason))
            #expect(easy.advice.map { CatalogText.shared.words($0, .english) } == day.easy)
            #expect(PageWords.isWholeInChinese(easy))
        }
        #expect(Self.answer(day.now, day.later, call: .easy(.unwell)).advice == CatalogLine("detail.advice.unwell"))
        #expect(Self.answer(day.now, day.later, call: .bedEarlier(minutes: 40)).advice == DayCall.bedEarlier(minutes: 40).sentence)
    }

    @Test("The headline has the word Home's answer has, and the same time", arguments: days)
    func homeSaysTheSame(_ day: Day) {
        let text = CatalogText.shared
        let home: String = text.words(
            SceneAnswer.sky(Self.forecast(day.now, day.later), spirit: .waiting, at: Self.at(10), calendar: SceneAnswerTests.calendar).sentence, .english
        )
        let words: [Substring] = day.words.headline.split(separator: " ")
        #expect(home.lowercased().contains("\(words[0]) energy".lowercased()))
        #expect(home.lowercased().hasSuffix((day.words.line ?? "").lowercased()))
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
            == PageWords("Medium energy now", "From your answer at 9:05 AM", "Do what matters first, then keep it light."))
        #expect(PageWords(Self.answer(nil, spirit: Self.said(1, .drained)), .english)
            == PageWords("Low energy now", "From your answer at 9:05 AM", "Keep to easy tasks, or rest."))
        #expect(PageWords.isWholeInChinese(Self.answer(nil, spirit: Self.said(5, .high))))
    }

    @Test("Nothing known: what is missing, and the one thing that fills it in", arguments: [SpiritReadout.State.waiting, .unknown(lastAnswerAt: nil)])
    func unknown(_ spirit: SpiritReadout.State) {
        #expect(PageWords(Self.answer(nil, spirit: spirit), .english) == PageWords(
            "Your energy isn't known yet", "It needs last night's sleep, or your answer to “How do you feel?”.",
            "Answer “How do you feel?” to fill this in."
        ))
    }

    @Test("An answer that has run out says so")
    func expired() {
        let answer = Self.answer(nil, spirit: .unknown(lastAnswerAt: Self.at(6)))
        #expect(answer.line.map { CatalogText.shared.words($0, .english) } == "Your answer from 6:00 AM has run out, and last night's sleep isn't in yet.")
        #expect(PageWords.isWholeInChinese(answer))
    }

    // MARK: The header and the sleep it comes from

    @Test("The header: now and the next two changes, each from the time the sentences give")
    func stretches() {
        let sky: WeatherReadout.State = Self.forecast(.cloudy, [(Self.at(11, 28), .clear), (Self.at(20, 26), .rain), (Self.at(22), .cloudy)])
        let stretches = EnergyPage.stretches(sky, at: Self.at(10), calendar: SceneAnswerTests.calendar)
        #expect(stretches.map(\.weather) == [.cloudy, .clear, .rain] && stretches.map(\.energy) == [.medium, .high, .low])
        #expect(stretches.map(\.from) == [nil, Self.at(11, 30), Self.at(20, 30)])
        #expect(EnergyPage.stretches(Self.forecast(.clear), at: Self.at(10), calendar: SceneAnswerTests.calendar).map(\.from) == [nil])
        #expect(EnergyPage.stretches(.waiting, at: Self.at(10), calendar: SceneAnswerTests.calendar).isEmpty)
    }

    @Test("The bar of last night's sleep ends a little past the longer of the two nights")
    func meter() throws {
        let short = try #require(SleepAgainstUsual.make(sleptHours: 5 + 50.0 / 60, usualHours: 7.6))
        #expect(abs(short.meter.usual - 1 / 1.12) < 1e-9 && abs(short.meter.slept - 350.0 / 456 / 1.12) < 1e-9)
        let long = try #require(SleepAgainstUsual.make(sleptHours: 9, usualHours: 7.6))
        #expect(abs(long.meter.slept - 1 / 1.12) < 1e-9 && long.meter.usual < long.meter.slept)
    }
}
