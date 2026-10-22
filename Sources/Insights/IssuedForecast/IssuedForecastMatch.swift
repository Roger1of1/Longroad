import Foundation

/// One matched forecast with its outcome and every method's band (LP3). Baselines use only responses recorded strictly before
/// `issuedAt`; `alwaysMid` is the decision baseline.
public struct IssuedForecastMatch: Sendable, Equatable, Codable {
    public let issueSlot: Int
    public let issuedAt: Date
    public let targetTime: Date
    public let responseID: String
    public let responseAt: Date
    public let observed: EnergyBand
    public let forecast: EnergyBand
    public let persistence: EnergyBand
    public let personalFrequency: EnergyBand
    public let clockTime: EnergyBand

    public init(
        issueSlot: Int, issuedAt: Date, targetTime: Date, responseID: String, responseAt: Date, observed: EnergyBand,
        forecast: EnergyBand, persistence: EnergyBand, personalFrequency: EnergyBand, clockTime: EnergyBand
    ) {
        self.issueSlot = issueSlot
        self.issuedAt = issuedAt
        self.targetTime = targetTime
        self.responseID = responseID
        self.responseAt = responseAt
        self.observed = observed
        self.forecast = forecast
        self.persistence = persistence
        self.personalFrequency = personalFrequency
        self.clockTime = clockTime
    }

    /// The always-mid decision baseline.
    public var alwaysMid: EnergyBand { .mid }
}
