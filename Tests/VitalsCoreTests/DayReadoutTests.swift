import Foundation
import Testing
@testable import VitalsCore

/// The day's numbers as the picture carries them (25 December 2026, D-UI-25): each one there or left out, never an empty value.
@Suite("The day's numbers beside the usual ones")
struct DayReadoutTests {

    @Test("Nothing to carry is no readout; a number each is enough for one")
    func nothingIsNothing() throws {
        #expect(DayReadout() == nil)
        #expect(DayReadout(night: nil, recoveryPercent: nil, walkSteps: nil, isAgeRepeated: false) == nil)
        #expect(DayReadout(recoveryPercent: -12)?.recoveryPercent == -12)
        #expect(DayReadout(isAgeRepeated: true)?.isAgeRepeated == true)
        let night = try #require(NightHours(asleepHours: 5.8, usualHours: 7.6))
        let ordinary = try #require(DayReadout(night: night))
        #expect(ordinary.isAgeRepeated == nil, "an ordinary day's picture says nothing about the age")
    }

    @Test("Only what is known is written, and it reads back")
    func encoding() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let night = try #require(NightHours(asleepHours: 7.5, usualHours: 7.6))
        let short = try #require(DayReadout(night: night))
        #expect(String(decoding: try encoder.encode(short), as: UTF8.self) == #"{"night":{"asleepMinutes":450,"usualMinutes":456}}"#)
        let steps = try #require(WalkSteps(typical: 5_780, goal: 8_000))
        let full = try #require(DayReadout(night: night, recoveryPercent: -12, walkSteps: steps, isAgeRepeated: true))
        for readout in [short, full] {
            #expect(try JSONDecoder().decode(DayReadout.self, from: encoder.encode(readout)) == readout)
        }
    }
}
