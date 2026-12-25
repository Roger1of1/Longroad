import Foundation
import ModelEngine
import Testing
@testable import AgeEngine

/// The fitness reference of AgeEngine 3.8.0: the FRIEND registry's treadmill medians (Kaminsky 2015, Table 3), checked against the paper on
/// 24 December 2026 (docs/research/2026-12-24-fitness-reference-check.md).
@Suite("FRIEND: the fitness reference")
struct FriendNormsTests {

    private typealias Norms = AgeParameters.Norms

    @Test("Table values, cell by cell (treadmill, 50th percentile, mL/kg/min), anchored at the middle of each decade")
    func tableValues() {
        let rows = Norms.friend
        #expect(rows.map(\.anchorAge) == [25, 35, 45, 55, 65, 75])
        #expect(rows.map(\.male) == [48.0, 42.4, 37.8, 32.6, 28.2, 24.4])
        #expect(rows.map(\.female) == [37.6, 30.2, 26.7, 23.4, 20.0, 18.3])
    }

    @Test("Every anchor gives its table value exactly, for both sexes")
    func everyAnchorReturnsTableValueExactly() {
        for row in Norms.friend {
            #expect(Norms.vo2Max(sex: .male, ageYears: row.anchorAge) == row.male, "\(row.anchorAge)")
            #expect(Norms.vo2Max(sex: .female, ageYears: row.anchorAge) == row.female, "\(row.anchorAge)")
        }
    }

    @Test("Linear between the anchors: men 40 = 40.10, 36 = 41.94, 70 = 26.30; women 30 = 33.90, 40 = 28.45, 60 = 21.70 (the preregistration)")
    func interpolation() {
        let expected: [(sex: Sex, age: Double, value: Double)] = [
            (.male, 40, 40.10), (.male, 36, 41.94), (.male, 70, 26.30),
            (.female, 30, 33.90), (.female, 40, 28.45), (.female, 60, 21.70),
        ]
        for row in expected {
            let value = Norms.vo2Max(sex: row.sex, ageYears: row.age)
            #expect(isApproximatelyEqual(value, row.value, tolerance: 1e-12), "\(row.sex) \(row.age): \(value)")
        }
    }

    @Test("Flat outside the anchors: the 20s' value below 25, the 70s' above 75")
    func flatOutsideTheAnchors() {
        for age in [0.0, 18, 24.99] {
            #expect(Norms.vo2Max(sex: .male, ageYears: age) == 48.0)
            #expect(Norms.vo2Max(sex: .female, ageYears: age) == 37.6)
        }
        for age in [75.01, 90, 110] {
            #expect(Norms.vo2Max(sex: .male, ageYears: age) == 24.4)
            #expect(Norms.vo2Max(sex: .female, ageYears: age) == 18.3)
        }
    }

    @Test("Men above women at every age, and falling with age: strictly from 25 to 75, never rising")
    func orderedBySexAndAge() {
        for sex in Sex.allCases {
            var previous = Norms.vo2Max(sex: sex, ageYears: 0)
            for age in stride(from: 1.0, through: 100, by: 1) {
                let current = Norms.vo2Max(sex: sex, ageYears: age)
                #expect(current <= previous, "\(sex) \(age)")
                if age > 25, age <= 75 { #expect(current < previous, "\(sex) \(age)") }
                previous = current
            }
        }
        for age in stride(from: 20.0, through: 90, by: 1) {
            #expect(Norms.vo2Max(sex: .male, ageYears: age) > Norms.vo2Max(sex: .female, ageYears: age), "\(age)")
        }
    }

    /// Why the reference changed: the HUNT means are of Norwegian adults who are fitter at every age, so the typical wearer read older.
    @Test("The registry's medians lie 5 to 12 mL/kg/min below the HUNT means at every anchor")
    func belowTheOldReference() {
        for (friend, hunt) in zip(Norms.friend, Norms.Legacy.hunt) {
            #expect(friend.anchorAge == hunt.anchorAge)
            #expect((5.0...12.0).contains(hunt.male - friend.male), "\(friend.anchorAge)")
            #expect((5.0...12.0).contains(hunt.female - friend.female), "\(friend.anchorAge)")
        }
    }
}
