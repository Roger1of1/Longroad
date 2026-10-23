import Foundation

/// The scored part of one issued forecast, in neutral terms (LP3). lr-inspect (InspectCore `IssuedForecastLines.prediction`) maps
/// SceneEngine's stored `IssuedForecast` records into these (Insights does not depend on SceneEngine). The prediction is the band
/// saved at issue time, never a reconstruction.
public struct IssuedPrediction: Sendable, Equatable, Codable {
    /// The 30-minute issue slot; evaluation keeps one prediction per slot (the earliest issued).
    public let issueSlot: Int
    public let issuedAt: Date
    public let targetTime: Date
    /// Half-width of the response window around `targetTime`, seconds, as declared in the record.
    public let responseWindow: TimeInterval
    public let predicted: EnergyBand
    /// The issue-time fixed UTC offset (the clock-time baseline's bin of the target).
    public let timezoneOffset: TimeInterval

    public init(
        issueSlot: Int, issuedAt: Date, targetTime: Date, responseWindow: TimeInterval, predicted: EnergyBand, timezoneOffset: TimeInterval
    ) {
        self.issueSlot = issueSlot
        self.issuedAt = issuedAt
        self.targetTime = targetTime
        self.responseWindow = responseWindow
        self.predicted = predicted
        self.timezoneOffset = timezoneOffset
    }

    /// The response window has closed by `date` (target + window < date): the prediction takes part in matching.
    public func isClosed(at date: Date) -> Bool {
        targetTime.addingTimeInterval(responseWindow) < date
    }

    /// `response` can be this prediction's outcome: within ±window of the target (inclusive) and strictly after issue.
    public func admits(_ response: EnergyResponse) -> Bool {
        abs(response.recordedAt.timeIntervalSince(targetTime)) <= responseWindow && response.recordedAt > issuedAt
    }
}
