import Foundation
import Testing
import VitalsCore

/// The steps behind a walk's length, as they are printed (25 December 2026, D-UI-25).
@Suite("A typical day's steps beside the goal")
struct WalkStepsTests {

    @Test("A typical day to the hundred, under the goal")
    func hundreds() throws {
        let steps = try #require(WalkSteps(typical: 5_849, goal: 8_000))
        #expect(steps.typical == 5_800 && steps.goal == 8_000)
        #expect(WalkSteps(typical: 5_850, goal: 8_000)?.typical == 5_900)
        #expect(WalkSteps(typical: 5_849, goal: 6_000)?.goal == 6_000)
    }

    @Test("None where the typical day reaches the goal, as it is printed, or is no number of steps")
    func none() {
        #expect(WalkSteps(typical: 7_960, goal: 8_000) == nil, "\"8,000 steps a day, goal 8,000\" explains no walk")
        #expect(WalkSteps(typical: 9_000, goal: 8_000) == nil)
        for typical: Double in [0, -100, 40, .nan, .infinity] {
            #expect(WalkSteps(typical: typical, goal: 8_000) == nil)
        }
        #expect(WalkSteps(typical: 5_800, goal: .nan) == nil)
        #expect(WalkSteps(typical: 5_800, goal: .infinity) == nil)
    }

    @Test("Stored under two names")
    func encoding() throws {
        let steps = try #require(WalkSteps(typical: 5_800, goal: 8_000))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let text: String = String(decoding: try encoder.encode(steps), as: UTF8.self)
        #expect(text == #"{"goal":8000,"typical":5800}"#)
        #expect(try JSONDecoder().decode(WalkSteps.self, from: Data(text.utf8)) == steps)
    }
}
