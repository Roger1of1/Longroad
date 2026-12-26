import AppPresentation
import Foundation
import SceneEngine
import Testing
import VitalsCore

/// The forecast with the times its sentences give (`WeatherReadout.asSaid`; D-UI-25, 25 December 2026): to the quarter hour, each after the
/// one before, and the same on Details, on the Energy page and in Home's answer.
struct WeatherSaidTests {

    private struct NoForecast: Error {}

    private static let calendar: Calendar = SceneAnswerTests.calendar
    private static func at(_ hour: Int, _ minute: Int = 0) -> Date { SceneAnswerTests.at(hour, minute) }

    /// The forecast at 10:00 that starts clear and turns at `later`.
    private static func forecast(_ later: (Date, Weather)...) throws -> WeatherReadout {
        let snapshot: SceneSnapshot = ReadoutFixtures.snapshot(
            weather: .clear, timeline: later.map { WeatherTransition(at: $0.0, weather: $0.1) }, sketch: [], generatedAt: at(7)
        )
        guard case .forecast(let readout) = WeatherReadout.make(snapshot: snapshot, at: at(10), stripHours: 12) else {
            throw NoForecast()
        }
        return readout
    }

    @Test("Every change is said to the quarter hour; what is drawn and counted down keeps the minute")
    func quarterHours() throws {
        let exact = try Self.forecast((Self.at(14, 39), .cloudy), (Self.at(20, 23), .rain))
        let said = exact.asSaid(at: Self.at(10), calendar: Self.calendar)
        #expect(said.title == .until(.clear, Self.at(14, 45)))
        #expect(said.next == [
            WeatherReadout.Span(weather: .cloudy, start: Self.at(14, 45), end: Self.at(20, 30)),
            WeatherReadout.Span(weather: .rain, start: Self.at(20, 30), end: nil),
        ])
        #expect(said.strip.map(\.weather) == exact.strip.map(\.weather))
        #expect(said.strip.map(\.end) == [Self.at(14, 45), Self.at(20, 30), Self.at(22)])
        #expect(said.remaining == exact.remaining && exact.remaining == (4 * 60 + 39) * 60)
        #expect(said.current == exact.current && said.stripEnd == exact.stripEnd && said.forecastAt == exact.forecastAt)
    }

    @Test("Two changes within one quarter hour are two times, the first of them still to come")
    func inOrder() throws {
        let said = try Self.forecast((Self.at(10, 4), .rain), (Self.at(10, 16), .cloudy)).asSaid(at: Self.at(10), calendar: Self.calendar)
        #expect(said.title == .until(.clear, Self.at(10, 15)))
        #expect(said.next.map(\.start) == [Self.at(10, 15), Self.at(10, 30)])
        #expect(said.next.map(\.end) == [Self.at(10, 30), nil])
        #expect(said.strip.prefix(2).map(\.end) == [Self.at(10, 15), Self.at(10, 30)])
    }

    @Test("A day that does not turn again has no time to say")
    func restOfDay() throws {
        let exact = try Self.forecast()
        #expect(exact.asSaid(at: Self.at(10), calendar: Self.calendar) == exact)
    }

    /// Home's headline about the sky, the card and the page's sky speak of the same change: one time for it, whichever is read first.
    @Test("Home's sentence about the sky and the page's sky give the same times", arguments: [
        [(14, 39), (20, 23)], [(10, 4), (10, 16)], [(10, 52), (11, 1)],
    ])
    func sameAsHome(changes: [(Int, Int)]) throws {
        let first: Date = Self.at(changes[0].0, changes[0].1)
        let second: Date = Self.at(changes[1].0, changes[1].1)
        let forecast: WeatherReadout = try Self.forecast((first, .cloudy), (second, .rain))
        let times: [Date] = forecast.asSaid(at: Self.at(10), calendar: Self.calendar).next.map(\.start)
        let answer: SceneAnswer = SceneAnswerTests.sky(.clear, (first, .cloudy), (second, .rain))
        #expect(answer.sentence.values == [.time(times[0])])
        let stretches: [EnergyPage.Stretch] = EnergyPage.stretches(.forecast(forecast), at: Self.at(10), calendar: Self.calendar)
        #expect(stretches.map(\.from) == [nil, times[0], times[1]])
    }
}
