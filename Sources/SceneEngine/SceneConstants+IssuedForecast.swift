import Foundation

extension SceneConstants.Forecast {

    // MARK: - LP3 issued forecasts (docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md)

    /// Pilot choices locked by the LP3 preregistration before any comparison. They are not validated defaults; changing one needs a
    /// new dated preregistration. Every record stores the horizon and window it was issued with, so later evaluations read them
    /// from the record rather than from here.
    public enum Issued {
        /// Target time = issue time + 60 minutes (research protocol, algorithm combinations section 8).
        public static let horizon: TimeInterval = 60 * 60
        /// A response within +/-15 minutes (inclusive) of the target time can be the outcome (research protocol section 8).
        public static let responseWindow: TimeInterval = 15 * 60
        /// At most one record per 30-minute issue slot (slot = floor(Unix seconds / 1,800)); the first snapshot write in a slot wins.
        public static let issueInterval: TimeInterval = 30 * 60
    }
}
