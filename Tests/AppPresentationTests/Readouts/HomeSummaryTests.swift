import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// The classic Home's summary line (D-UI-14, in the words of D-UI-25): recovery, energy and steps from the readouts that have something
/// to say, nothing before the readouts are read once, while the entitlement is pending or when Home is locked. Its last part was the
/// place on the road in per cent until 25 December 2026; it is the steps now.
@Suite("Readouts: Home's summary line HomeSummary")
struct HomeSummaryTests {

    static let slope = SlopeReadout.State.reading(
        SlopeReadout(tier: .steady, milliseconds: 46, usualRange: 41...55, bandWord: .within, isSDNN: false)
    )
    static let weather = WeatherReadout.State.forecast(WeatherReadout(
        current: .clear, title: .until(.clear, ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(4))),
        remaining: ReadoutFixtures.hours(4), next: [], strip: [], stripEnd: ReadoutFixtures.now.addingTimeInterval(ReadoutFixtures.hours(8)),
        forecastAt: ReadoutFixtures.now
    ))
    static let road = RoadReadout.State.reading(RoadReadout(position: 0.624, steps: 6_240, byBedtime: 9_100))

    static func summary(
        access: HomeLayout.Access = .open, isLoaded: Bool = true, slope: SlopeReadout.State = slope,
        weather: WeatherReadout.State = weather, road: RoadReadout.State = road
    ) -> HomeSummary {
        HomeSummary.make(access: access, isLoaded: isLoaded, slope: slope, weather: weather, road: road)
    }

    @Test("All three readouts: the week's recovery, the energy now and today's steps, in that order")
    func allThree() {
        #expect(Self.summary() == HomeSummary(parts: [.recovery(.steady), .energy(.clear), .steps(6_240)]))
        let steep = SlopeReadout.State.reading(
            SlopeReadout(tier: .recover, milliseconds: 31, usualRange: 41...55, bandWord: .below, isSDNN: false)
        )
        #expect(Self.summary(slope: steep).parts.first == .recovery(.recover))
    }

    @Test("A part whose entry Notes does not list now (a focus session lists fewer) is left out, in the same order otherwise")
    func followsNotesEntries() {
        let summary = HomeSummary.make(
            access: .open, isLoaded: true, slope: Self.slope, weather: Self.weather, road: Self.road, entries: [.weather, .road]
        )
        #expect(summary == HomeSummary(parts: [.energy(.clear), .steps(6_240)]))
        let none = HomeSummary.make(access: .open, isLoaded: true, slope: Self.slope, weather: Self.weather, road: Self.road, entries: [])
        #expect(none.isEmpty)
    }

    @Test("A readout that waits leaves its part out; all three waiting is an empty line")
    func waitingReadoutsDropOut() {
        #expect(Self.summary(slope: .waiting(.lastNight)) == HomeSummary(parts: [.energy(.clear), .steps(6_240)]))
        #expect(Self.summary(weather: .waiting) == HomeSummary(parts: [.recovery(.steady), .steps(6_240)]))
        #expect(Self.summary(road: .waiting) == HomeSummary(parts: [.recovery(.steady), .energy(.clear)]))
        let none = Self.summary(slope: .waiting(.firstData), weather: .waiting, road: .waiting)
        #expect(none.isEmpty && none == .empty)
    }

    @Test("First run: the steps alone (recovery and energy wait for the first night)")
    func firstRun() {
        let first = RoadReadout.State.reading(RoadReadout(position: 0.12, steps: 1_200, byBedtime: nil))
        #expect(Self.summary(slope: .waiting(.firstData), weather: .waiting, road: first) == HomeSummary(parts: [.steps(1_200)]))
    }

    @Test("Empty until the readouts are read once, while the entitlement is pending, and when Home is locked")
    func emptyUntilAdmitted() {
        #expect(Self.summary(isLoaded: false).isEmpty)
        #expect(Self.summary(access: .pendingEntitlement).isEmpty)
        #expect(Self.summary(access: .locked).isEmpty)
        #expect(!Self.summary(access: .open).isEmpty)
    }
}
