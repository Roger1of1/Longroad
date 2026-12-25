import AgeEngine
import Foundation
import Insights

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
        lastOfEachWeek(settlements, byTheFormulaInForce: true)
    }

    /// The weeks with a number that `charted` has no week for because an older formula made them, by ascending week.
    static func leftOut<Settlement: BodyAgeSettled>(_ settlements: [Settlement]) -> [Settlement] {
        let charted: Set<Int> = Set(charted(settlements).map(\.ageWeekIndex))
        return lastOfEachWeek(settlements, byTheFormulaInForce: false).filter { !charted.contains($0.ageWeekIndex) }
    }

    /// The first charted day when weeks that were left out come before it in `days`: the chart then says that its line begins with this
    /// formula (`SeriesInputs.bodyAgeFormulaStart`). nil for anyone who has only had the formula in force, and once the older weeks are out
    /// of the window.
    static func formulaStart(charted: [LocalDay], leftOut: [LocalDay], days: ClosedRange<LocalDay>) -> LocalDay? {
        guard let start = charted.min(), leftOut.contains(where: { days.contains($0) && $0 < start }) else { return nil }
        return start
    }

    private static func lastOfEachWeek<Settlement: BodyAgeSettled>(
        _ settlements: [Settlement], byTheFormulaInForce: Bool
    ) -> [Settlement] {
        var byWeek: [Int: Settlement] = [:]
        for settlement in settlements.sorted(by: { $0.settledAt < $1.settledAt }) {
            guard !settlement.ageIsCalibrating, settlement.ageDisplayDelta != nil,
                  AgeEngine.usesCurrentFormula(settlement.ageEngineVersion) == byTheFormulaInForce else { continue }
            byWeek[settlement.ageWeekIndex] = settlement
        }
        return byWeek.keys.sorted().compactMap { byWeek[$0] }
    }
}
