import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// Home's summary line (D-UI-14): the slope, the sky and today's road from the readouts that have something to say, nothing
/// before the readouts are read once, while the entitlement is pending or when Home is locked.
@Suite("Readouts: Home's summary line HomeSummary")
struct HomeSummaryTests {

    static let slope = SlopeReadout.State.reading(
        SlopeReadout(tier: .steady, milliseconds: 46, usualRange: 41...55, bandWord: .within, isSDNN: false, confidenceMarks: 2)
    )
    static let weather = WeatherReadout.State.forecast(WeatherReadout(
        current: .clear, title: .until(.clear, ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(4))),
        remaining: ReadoutFixtures.hours(4), next: [], strip: [], stripEnd: ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(8)),
        forecastAt: ReadoutFixtures.now
    ))
    static let road = RoadReadout.State.reading(RoadReadout(percent: 62, position: 0.624, steps: 6_240, context: .slept(hours: 7)))

    static func summary(
        access: HomeLayout.Access = .open, isLoaded: Bool = true, slope: SlopeReadout.State = slope,
        weather: WeatherReadout.State = weather, road: RoadReadout.State = road
    ) -> HomeSummary {
        HomeSummary.make(access: access, isLoaded: isLoaded, slope: slope, weather: weather, road: road)
    }

    @Test("All three readouts: the slope (the picture's slope, not the tier word), the sky now and today's road, in that order")
    func allThree() {
        #expect(Self.summary() == HomeSummary(parts: [.slope(.gentle), .sky(.clear), .road(percent: 62)]))
        let steep = SlopeReadout.State.reading(
            SlopeReadout(tier: .recover, milliseconds: 31, usualRange: 41...55, bandWord: .below, isSDNN: false, confidenceMarks: 3)
        )
        #expect(Self.summary(slope: steep).parts.first == .slope(.steep))
    }

    @Test("A part whose entry Notes does not list now (a focus session lists fewer) is left out, in the same order otherwise")
    func followsNotesEntries() {
        let summary = HomeSummary.make(
            access: .open, isLoaded: true, slope: Self.slope, weather: Self.weather, road: Self.road, entries: [.weather, .road]
        )
        #expect(summary == HomeSummary(parts: [.sky(.clear), .road(percent: 62)]))
        let none = HomeSummary.make(access: .open, isLoaded: true, slope: Self.slope, weather: Self.weather, road: Self.road, entries: [])
        #expect(none.isEmpty)
    }

    @Test("A readout that waits leaves its part out; all three waiting is an empty line")
    func waitingReadoutsDropOut() {
        #expect(Self.summary(slope: .waiting(.lastNight)) == HomeSummary(parts: [.sky(.clear), .road(percent: 62)]))
        #expect(Self.summary(weather: .waiting) == HomeSummary(parts: [.slope(.gentle), .road(percent: 62)]))
        #expect(Self.summary(road: .waiting) == HomeSummary(parts: [.slope(.gentle), .sky(.clear)]))
        let none = Self.summary(slope: .waiting(.firstData), weather: .waiting, road: .waiting)
        #expect(none.isEmpty && none == .empty)
    }

    @Test("First run: steps only, so the road alone (the slope waits for the first night)")
    func firstRun() {
        let first = RoadReadout.State.reading(RoadReadout(percent: 12, position: 0.12, steps: 1_200, context: .stepsOnly))
        #expect(Self.summary(slope: .waiting(.firstData), weather: .waiting, road: first) == HomeSummary(parts: [.road(percent: 12)]))
    }

    @Test("Empty until the readouts are read once, while the entitlement is pending, and when Home is locked")
    func emptyUntilAdmitted() {
        #expect(Self.summary(isLoaded: false).isEmpty)
        #expect(Self.summary(access: .pendingEntitlement).isEmpty)
        #expect(Self.summary(access: .locked).isEmpty)
        #expect(!Self.summary(access: .open).isEmpty)
    }
}
