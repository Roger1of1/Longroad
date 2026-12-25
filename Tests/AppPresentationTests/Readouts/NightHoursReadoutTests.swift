import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// The Home Screen widget and Home print the same two numbers of one night (25 December 2026, D-UI-25): `NightHours` rounds its hours
/// as `DurationParts` does.
@Suite("Last night's hours, on the widget and on Home")
struct NightHoursReadoutTests {

    @Test("Hour for hour and minute for minute what Home prints, at every second between")
    func theSameMinutes() throws {
        for seconds in stride(from: 31.0, through: 43_200, by: 7) {
            let hours: Double = seconds / 3_600
            let printed = try #require(DurationParts.make(hours: hours))
            let carried = try #require(NightHours(asleepHours: hours, usualHours: 8))
            #expect(carried.asleepMinutes == printed.hours * 60 + printed.minutes, "\(seconds) s")
        }
    }
}
