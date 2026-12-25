import Foundation
import Testing
@testable import AgeEngine

/// No body age under 18 (AgeEngine 3.8.0). That the floor reaches the number shown, and not the lag state, is in `WeeklyAgeUpdaterTests`.
@Suite("BodyAgeFloor")
struct BodyAgeFloorTests {

    @Test("Real age and number together are never under 18: the number is raised just enough, and no other number is touched")
    func raisedToEighteen() {
        let rows: [(age: Double, delta: Int, shown: Int)] = [
            (25, -5, -5), (25, -7, -7), (25, -8, -7), (25, -10, -7),
            (21, -3, -3), (21, -5, -3), (20, -5, -2), (19, -1, -1), (19, -2, -1),
            (18, -5, 0), (18, 0, 0), (18, 4, 4), (28, -10, -10), (40, -10, -10), (75, -10, -10), (20, 3, 3),
        ]
        for row in rows {
            let shown = BodyAgeFloor.raised(row.delta, ageYears: row.age)
            #expect(shown == row.shown, "\(row)")
            #expect(Int(row.age) + shown >= 18)
        }
    }

    @Test("Someone under 18 has their own age for a floor: never below 0, and an older number stays as it is")
    func underEighteen() {
        for age in [0.0, 13, 16, 17] {
            #expect(BodyAgeFloor.raised(-4, ageYears: age) == 0, "\(age)")
            #expect(BodyAgeFloor.raised(0, ageYears: age) == 0, "\(age)")
            #expect(BodyAgeFloor.raised(3, ageYears: age) == 3, "\(age)")
        }
    }

    @Test("The real age counts in whole years, as the app shows it: 20.9 is 20")
    func wholeYears() {
        #expect(BodyAgeFloor.raised(-5, ageYears: 20.9) == -2)
        #expect(BodyAgeFloor.raised(-5, ageYears: 21) == -3)
    }
}
