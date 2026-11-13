import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// What the scene Home says (`SceneHomeWords`): the why line's two parts and the four annotations, from the readouts the classic
/// Home reads.
@Suite("Scene Home words")
struct SceneHomeWordsTests {

    private static let now = Date(timeIntervalSince1970: 1_790_000_000)
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }()

    private static func weather(_ current: Weather, until end: Date? = now.addingTimeInterval(15_000)) -> WeatherReadout.State {
        .forecast(WeatherReadout(
            current: current, title: end.map { .until(current, $0) } ?? .restOfDay(current), remaining: end.map { $0.timeIntervalSince(now) },
            next: [], strip: [], stripEnd: now.addingTimeInterval(28_800), forecastAt: now
        ))
    }

    private static func slope(_ tier: StatusTier, ms: Double? = 46, band: SlopeReadout.BandWord? = .within) -> SlopeReadout.State {
        .reading(SlopeReadout(tier: tier, milliseconds: ms, usualRange: 41...55, bandWord: band, isSDNN: false, confidenceMarks: 2))
    }

    private static let road: RoadReadout.State = .reading(RoadReadout(percent: 62, position: 0.62, steps: 6_240, context: .stepsOnly))
    private static let age: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .old, reason: .usual))

    private static func make(
        slope: SlopeReadout.State, weather: WeatherReadout.State, entries: [HomeLayout.Entry] = HomeLayout.Entry.allCases
    ) -> SceneHomeWords {
        SceneHomeWords.make(
            slope: slope, weather: weather, road: road, figureAge: age, entries: entries, now: now, calendar: calendar
        )
    }

    @Test("Recovery's lead follows the slope's tier, the energy clause the sky")
    func why() {
        #expect(Self.make(slope: Self.slope(.go), weather: Self.weather(.clear)).why.recovery == .fullyRecovered)
        #expect(Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear)).why.recovery == .steady)
        #expect(Self.make(slope: Self.slope(.care), weather: Self.weather(.clear)).why.recovery == .strained)
        #expect(Self.make(slope: Self.slope(.recover), weather: Self.weather(.clear)).why.recovery == .underStrain)
        let clear = Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear)).why.energy
        #expect(clear == .clearUntil(Self.now.addingTimeInterval(15_000)))
        #expect(Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear, until: nil)).why.energy == .clear)
        #expect(Self.make(slope: Self.slope(.steady), weather: Self.weather(.rain)).why.energy == .low)
    }

    @Test("Cloudy is fading through the afternoon between noon and 6 PM, fading at other hours")
    func cloudy() {
        let noon = Self.calendar.date(bySettingHour: 14, minute: 0, second: 0, of: Self.now) ?? Self.now
        let night = Self.calendar.date(bySettingHour: 22, minute: 0, second: 0, of: Self.now) ?? Self.now
        let state = Self.weather(.cloudy)
        guard case .forecast(let readout) = state else { return }
        #expect(SceneHomeWords.energy(readout, now: noon, calendar: Self.calendar) == .fading(afternoon: true))
        #expect(SceneHomeWords.energy(readout, now: night, calendar: Self.calendar) == .fading(afternoon: false))
    }

    @Test("A part with no reading is left out of the why line; its annotation says it is not there yet")
    func missingParts() {
        let words = Self.make(slope: .waiting(.lastNight), weather: .waiting)
        #expect(words.why.isEmpty)
        #expect(words.annotations.first { $0.kind == .recovery }?.value == .pending)
        #expect(words.annotations.first { $0.kind == .energy }?.value == .pending)
    }

    @Test("The four annotations in order, each opening its entry, with their notes")
    func annotations() {
        let words = Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear))
        #expect(words.annotations.map(\.kind) == [.energy, .you, .recovery, .road])
        #expect(words.annotations.map { $0.kind.entry } == [.weather, .figureAge, .slope, .road])
        #expect(words.annotations[0].note == .focusLeft(15_000))
        #expect(words.annotations[1].value == .age(.old) && words.annotations[1].note == nil)
        #expect(words.annotations[2].note == .milliseconds(46, .within))
        #expect(words.annotations[3].value == .road(percent: 62) && words.annotations[3].note == .steps(6_240))
        #expect(Self.make(slope: Self.slope(.steady), weather: Self.weather(.cloudy)).annotations[0].note == .lightWork)
        #expect(Self.make(slope: Self.slope(.steady), weather: Self.weather(.rain)).annotations[0].note == .restOrEasy)
    }

    @Test("Only the entries Home shows have an annotation; no age, no \"You, today\"")
    func entries() {
        let session = Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear), entries: [.weather, .road])
        #expect(session.annotations.map(\.kind) == [.energy, .road])
        let noAge = SceneHomeWords.make(
            slope: Self.slope(.steady), weather: Self.weather(.clear), road: Self.road, figureAge: .waiting,
            entries: HomeLayout.Entry.allCases, now: Self.now, calendar: Self.calendar
        )
        #expect(!noAge.annotations.contains { $0.kind == .you })
    }
}
