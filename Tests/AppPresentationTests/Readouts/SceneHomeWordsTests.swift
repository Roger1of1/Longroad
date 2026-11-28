import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// What the scene Home says (`SceneHomeWords`): the four annotations, from the readouts the classic Home reads. Since 28 November
/// 2026 (Roger, the UI text audit's L1) there is no why line under the verdict: the Recovery and Energy notes carry it.
@Suite("Scene Home words")
struct SceneHomeWordsTests {

    private static let now = Date(timeIntervalSince1970: 1_790_000_000)

    private static func weather(_ current: Weather, until end: Date? = now.addingTimeInterval(15_000)) -> WeatherReadout.State {
        .forecast(WeatherReadout(
            current: current, title: end.map { .until(current, $0) } ?? .restOfDay(current), remaining: end.map { $0.timeIntervalSince(now) },
            next: [], strip: [], stripEnd: now.addingTimeInterval(28_800), forecastAt: now
        ))
    }

    private static func slope(_ tier: StatusTier, ms: Double? = 46, band: SlopeReadout.BandWord? = .within) -> SlopeReadout.State {
        .reading(SlopeReadout(tier: tier, milliseconds: ms, usualRange: 41...55, bandWord: band, isSDNN: false))
    }

    private static let road: RoadReadout.State = .reading(RoadReadout(percent: 62, position: 0.62, steps: 6_240, context: .stepsOnly))
    private static let age: FigureAgeReadout.State = .reading(FigureAgeReadout(level: .old, reason: .usual))

    private static func make(
        slope: SlopeReadout.State, weather: WeatherReadout.State, entries: [HomeLayout.Entry] = HomeLayout.Entry.allCases
    ) -> SceneHomeWords {
        SceneHomeWords.make(slope: slope, weather: weather, road: road, figureAge: age, entries: entries)
    }

    @Test("Recovery's note follows the slope's tier; the Energy note holds the sky's title")
    func notesFollowTheReadouts() {
        let tiers: [(StatusTier, SceneHomeWords.Recovery)] = [
            (.go, .fullyRecovered), (.steady, .steady), (.care, .strained), (.recover, .underStrain),
        ]
        for (tier, recovery) in tiers {
            let words = Self.make(slope: Self.slope(tier), weather: Self.weather(.clear))
            #expect(words.annotations.first { $0.kind == .recovery }?.value == .recovery(recovery), "\(tier)")
        }
        let end = Self.now.addingTimeInterval(15_000)
        let clear = Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear)).annotations.first { $0.kind == .energy }
        #expect(clear?.value == .weather(.until(.clear, end)))
        let rest = Self.make(slope: Self.slope(.steady), weather: Self.weather(.rain, until: nil)).annotations.first { $0.kind == .energy }
        #expect(rest?.value == .weather(.restOfDay(.rain)))
    }

    @Test("A reading that is not there yet: its annotation says so")
    func missingParts() {
        let words = Self.make(slope: .waiting(.lastNight), weather: .waiting)
        #expect(words.annotations.first { $0.kind == .recovery }?.value == .pending)
        #expect(words.annotations.first { $0.kind == .energy }?.value == .pending)
    }

    @Test("The four annotations in order, each opening its entry, with their notes")
    func annotations() {
        let words = Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear))
        #expect(words.annotations.map(\.kind) == [.energy, .you, .recovery, .road])
        #expect(words.annotations.map { $0.kind.entry } == [.weather, .figureAge, .slope, .road])
        #expect(words.annotations[1].value == .age(.old))
        #expect(words.annotations[2].value == .recovery(.steady))
        #expect(words.annotations[3].value == .road(percent: 62))
    }

    @Test("Only the entries Home shows have an annotation; no age, no \"You, today\"")
    func entries() {
        let session = Self.make(slope: Self.slope(.steady), weather: Self.weather(.clear), entries: [.weather, .road])
        #expect(session.annotations.map(\.kind) == [.energy, .road])
        let noAge = SceneHomeWords.make(
            slope: Self.slope(.steady), weather: Self.weather(.clear), road: Self.road, figureAge: .waiting,
            entries: HomeLayout.Entry.allCases
        )
        #expect(!noAge.annotations.contains { $0.kind == .you })
    }
}
