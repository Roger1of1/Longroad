import AgeEngine
import Foundation
import Insights
import Testing
@testable import Ingestion

/// The weeks a series of body ages joins (AgeEngine 3.8.0): one formula's. The chart, the report's trend and the wellness export's monthly
/// body age all read this series (`SeriesInputsAssembler.weeklyBodyAge`).
@Suite("The weekly body-age series")
struct BodyAgeWeeksTests {

    private struct Settlement: BodyAgeSettled, Equatable {
        let settledAt: Date
        let ageWeekIndex: Int
        let ageIsCalibrating: Bool
        let ageDisplayDelta: Int?
        let ageEngineVersion: String

        /// Settled on day `day` after the start of week 100.
        init(day: Int, _ delta: Int?, version: String = AgeEngine.version, isCalibrating: Bool = false) {
            settledAt = Date(timeIntervalSince1970: 1_780_000_000 + Double(day) * 86_400)
            ageWeekIndex = 100 + day / 7
            ageIsCalibrating = isCalibrating
            ageDisplayDelta = delta
            ageEngineVersion = version
        }
    }

    private func numbers(_ settlements: [Settlement]) -> [Int?] {
        BodyAgeWeeks.charted(settlements).map(\.ageDisplayDelta)
    }

    @Test("Weeks of an older formula are left out, whichever of its versions they carry and also with none; the new weeks join in order")
    func onlyTheFormulaInForce() {
        let old = [Settlement(day: 0, -1, version: ""), Settlement(day: 7, -1, version: "3.6.0"), Settlement(day: 14, 0, version: "3.7.1")]
        let new = [Settlement(day: 21, -3, version: "3.8.0"), Settlement(day: 28, -3, version: "3.8.1"), Settlement(day: 35, -4)]
        #expect(BodyAgeWeeks.charted(old).isEmpty)
        #expect(BodyAgeWeeks.charted(old + new) == new)
        #expect(BodyAgeWeeks.charted((old + new).reversed()) == new, "whatever the order they come in")
    }

    @Test("The week the update arrives in shows the new number, whenever in the week it was settled")
    func theWeekOfTheUpdate() {
        let monday = Settlement(day: 21, -1, version: "3.7.1")
        let thursday = Settlement(day: 24, -3)
        #expect(numbers([monday, thursday]) == [-3])
        // A row of the old formula settled later in that week (a second device, an import) does not take the week from the new one.
        #expect(numbers([Settlement(day: 26, -1, version: "3.7.1"), thursday]) == [-3])
    }

    @Test("What is left out for its formula: the older weeks with a number, except the week of the update, which has its new one")
    func leftOut() {
        let old = [Settlement(day: 0, -1, version: ""), Settlement(day: 7, nil, version: "3.7.0"), Settlement(day: 14, 0, version: "3.7.1")]
        let update = [Settlement(day: 21, -1, version: "3.7.1"), Settlement(day: 24, -3)]
        #expect(BodyAgeWeeks.leftOut(old + update).map(\.ageWeekIndex) == [100, 102])
        #expect(BodyAgeWeeks.leftOut(update).isEmpty)
        #expect(BodyAgeWeeks.leftOut([Settlement(day: 0, -3), Settlement(day: 7, -3)]).isEmpty, "someone who has only had this formula")
    }

    /// The chart says "From this formula on" on this day.
    @Test("The formula's first day: the first charted one, while an older week lies before it in the window")
    func formulaStart() {
        let today = LocalDay(dayNumber: 20_600)
        let window = today.adding(days: -84)...today
        func start(_ charted: [Int], leftOut: [Int]) -> LocalDay? {
            BodyAgeWeeks.formulaStart(
                charted: charted.map { today.adding(days: -$0) }, leftOut: leftOut.map { today.adding(days: -$0) }, days: window
            )
        }
        #expect(start([14, 7, 0], leftOut: [28, 21]) == today.adding(days: -14))
        #expect(start([14, 7, 0], leftOut: []) == nil, "nothing was left out")
        #expect(start([84, 77, 0], leftOut: [98, 91]) == nil, "the older weeks are out of the window")
        #expect(start([], leftOut: [28]) == nil, "no week of this formula yet")
    }

    @Test("Each week's last settlement counts; early numbers and weeks without a number are left out")
    func lastOfEachWeekWithANumber() {
        let settlements = [
            Settlement(day: 0, nil, isCalibrating: true), Settlement(day: 7, -2, isCalibrating: true),
            Settlement(day: 14, -2), Settlement(day: 20, -3), Settlement(day: 21, nil),
            Settlement(day: 28, -3), Settlement(day: 29, nil, isCalibrating: true),
        ]
        #expect(numbers(settlements) == [-3, -3])
        #expect(BodyAgeWeeks.charted(settlements).map(\.ageWeekIndex) == [102, 104])
        #expect(BodyAgeWeeks.charted([Settlement]()).isEmpty)
    }
}
