import AgeEngine
import Foundation

/// What the weekly body-age series reads of a stored settlement.
protocol BodyAgeSettled {
    var settledAt: Date { get }
    var ageWeekIndex: Int { get }
    var ageIsCalibrating: Bool { get }
    var ageDisplayDelta: Int? { get }
    /// The AgeEngine version the settlement was made with; empty in rows from before it was stored.
    var ageEngineVersion: String { get }
}

/// Which weeks a series of body ages may join (AgeEngine 3.8.0; the plan of 24 December 2026, 4.6). A pure function, so that the rule is
/// tested on Linux; `SeriesInputsAssembler` gives it the stored settlements.
enum BodyAgeWeeks {

    /// The last settlement of each age week that shows a number, by ascending week. Early numbers and weeks without one are left out, and so
    /// are the weeks of an older formula (`AgeEngine.usesCurrentFormula`): the step from one formula to the next is not a change in the
    /// person. Their rows stay in the store as they were written.
    static func charted<Settlement: BodyAgeSettled>(_ settlements: [Settlement]) -> [Settlement] {
        var byWeek: [Int: Settlement] = [:]
        for settlement in settlements.sorted(by: { $0.settledAt < $1.settledAt })
        where !settlement.ageIsCalibrating && settlement.ageDisplayDelta != nil && AgeEngine.usesCurrentFormula(settlement.ageEngineVersion) {
            byWeek[settlement.ageWeekIndex] = settlement
        }
        return byWeek.keys.sorted().compactMap { byWeek[$0] }
    }
}
