import Foundation

/// The week's recovery beside the person's usual (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, section
/// 3.13 (e)). One rule for everyone who prints it: the Home Screen widget ("Recovery 12% below usual"), Home's answer to a touch on the
/// hill and the Recovery page.
extension ReadinessSummary {

    /// How far the last seven nights stand from the person's usual, as a share of it: -0.12 is 12% below, 0.09 is 9% above.
    ///
    /// The mean of the week's nights (`rolling7LnRMSSD`) against the middle of the usual band, which is the mean of the 28 nights before
    /// last night (ModelEngine's `SWCBand`). Both are means of ln rMSSD, so this is the ratio of the two in milliseconds, less one.
    /// `bandFallback`: the band to go by while the report has none yet (before `InsightsService.afterSettlement`), as in
    /// `SlopeReadout.make`. nil without the week's mean or without a band.
    public func shareOffUsual(bandFallback: ClosedRange<Double>? = nil) -> Double? {
        guard let week = rolling7LnRMSSD, let band = band ?? bandFallback else { return nil }
        let usual: Double = (band.lowerBound + band.upperBound) / 2
        let share: Double = exp(week - usual) - 1
        return share.isFinite ? share : nil
    }

    /// `shareOffUsual` in whole per cent, rounded as every surface prints it: -12 is 12% below.
    public func percentOffUsual(bandFallback: ClosedRange<Double>? = nil) -> Int? {
        shareOffUsual(bandFallback: bandFallback).map { Int(($0 * 100).rounded()) }
    }

    /// Fewer whole per cent than this off the usual, to either side, is a week "as usual": no number is printed for it.
    public static let leastPercentOffUsual = 5
}
