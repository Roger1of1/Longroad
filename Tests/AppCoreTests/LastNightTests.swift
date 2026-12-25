import Foundation
import Testing
@testable import AppCore

/// How long a settled night is "last night" (25 December 2026, D-UI-25). Pure: it runs on Linux too; what the picture and Home make of
/// it is in `SceneLastNightTests` and `HomeReadoutsModelTests`.
@Suite("Which night is last night")
struct LastNightTests {

    /// A main sleep that ended on 25 December 2026 at 07:00 in Seattle.
    private static let wake = Date(timeIntervalSince1970: 1_798_210_800)

    private static func holds(_ hours: Double) -> Bool {
        LastNight.holds(wake: wake, at: wake.addingTimeInterval(hours * 3_600))
    }

    @Test("For twenty hours after its main sleep ended: all day and past midnight, until three; not on the next morning, and not days later")
    func twentyHours() {
        #expect(LastNight.ends(wake: Self.wake) == Self.wake.addingTimeInterval(20 * 3_600))
        for hours in [0.0, 3, 12, 18, 20] {
            #expect(Self.holds(hours), "\(hours) h after waking")
        }
        for hours in [20.01, 21, 24, 35.5, 72] {
            #expect(!Self.holds(hours), "\(hours) h after waking")
        }
    }

    @Test("Someone who works at night and woke at half past three in the afternoon still has it at half past four in the morning")
    func nightWorker() {
        #expect(Self.holds(13))
    }
}
