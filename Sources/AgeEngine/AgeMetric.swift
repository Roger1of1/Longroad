import Foundation

/// The four slow measures that enter the baseline age centre (spec 6.3, the hazard-ratio table).
///
/// The order of `allCases` is the output order of `BaselineAgeCalculator.contributions` and the stable order for the UI and for
/// storage; don't reorder it. Steps and sleep duration feed only the microlives (spec 6.6, Task 5), not this list.
///
/// Systolic blood pressure (`"systolicBP"`) was a fifth case until AgeEngine 3.6.0. Since 3.7.0 (Roger, 2 November 2026; wellness
/// wording audit F6) it no longer enters body age and the case is gone; estimates and lag states stored by earlier versions still
/// carry it, and their decoders skip it (`retiredRawValues`).
public enum AgeMetric: String, Sendable, Equatable, Codable, CaseIterable {
    /// VO2 max, mL/kg/min (Apple's estimate, 60-day mean).
    case vo2Max
    /// Sleeping resting heart rate, bpm (WHOOP's nightly definition).
    case sleepRHR
    /// Sleep regularity index (SRI), 0–100 points.
    case sleepRegularity
    /// Walking speed, m/s (measured by iPhone).
    case walkingSpeed

    /// Raw values of metrics that earlier engine versions wrote and this one no longer knows. `BaselineAgeEstimate` and
    /// `DisplayLagState` skip them when decoding, so `_ageWeekly` and `_ageLag` rows, `ageWeekly` events and backups from those
    /// versions still decode; any other unknown raw value still fails to decode.
    /// - `"systolicBP"`: systolic blood pressure from cuff readings, AgeEngine 3.0.0–3.6.0.
    static let retiredRawValues: Set<String> = ["systolicBP"]
}

/// Encodes `[AgeMetric: V]` as a keyed container (a JSON object) rather than an alternating array, so the stored form is readable
/// and its keys sort.
extension AgeMetric: CodingKeyRepresentable {}
