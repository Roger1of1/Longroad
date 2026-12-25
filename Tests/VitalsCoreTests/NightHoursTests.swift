import Foundation
import Testing
@testable import VitalsCore

/// Last night's hours beside the usual night (25 December 2026, D-UI-25): both or neither, in whole minutes.
@Suite("Last night's hours beside the usual night")
struct NightHoursTests {

    @Test("Both or neither: nothing without the one or the other, nor from a number that is no time asleep")
    func bothOrNeither() throws {
        let night = try #require(NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
        #expect(night.asleepMinutes == 350 && night.usualMinutes == 456)
        #expect(NightHours(asleepHours: nil, usualHours: 7.6) == nil)
        #expect(NightHours(asleepHours: 5.8, usualHours: nil) == nil)
        for broken in [0, -1, 0.004, 25, .nan, .infinity, -.infinity] {
            #expect(NightHours(asleepHours: broken, usualHours: 7.6) == nil, "\(broken)")
            #expect(NightHours(asleepHours: 5.8, usualHours: broken) == nil, "\(broken)")
        }
    }

    @Test("Whole minutes, so a mean that moves by seconds makes no new picture; the encoding holds the two numbers and reads back")
    func wholeMinutes() throws {
        let night = try #require(NightHours(asleepHours: 7.5, usualHours: 7.6))
        #expect(night == NightHours(asleepHours: 7.5 + 20.0 / 3_600, usualHours: 7.6 - 20.0 / 3_600))
        #expect(night != NightHours(asleepHours: 7.5, usualHours: 7.65))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(night)
        #expect(String(decoding: data, as: UTF8.self) == #"{"asleepMinutes":450,"usualMinutes":456}"#)
        #expect(try JSONDecoder().decode(NightHours.self, from: data) == night)
    }
}
