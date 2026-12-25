import Foundation

/// No body age under 18 (AgeEngine 3.8.0, the plan of 24 December 2026, 4.2): the reference tables are adults', so "16" would say nothing,
/// and it is not a number to show a person of 21.
public enum BodyAgeFloor {

    /// `delta`, the whole years next to the real age, raised if needed so that the two together are not below
    /// `AgeParameters.Display.youngestBodyAge`. The real age counts in whole years (`UserProfileBuilder.ageYears`).
    ///
    /// Someone who is not yet that old has their own age for a floor: their number is never below 0, and is not raised above what the
    /// formula gives.
    public static func raised(_ delta: Int, ageYears: Double) -> Int {
        precondition(ageYears.isFinite && ageYears >= 0, "ageYears must be a finite number of years")
        let realAge = Int(ageYears.rounded(.down))
        return max(delta, min(AgeParameters.Display.youngestBodyAge, realAge) - realAge)
    }
}
