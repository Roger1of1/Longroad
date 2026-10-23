import Foundation

/// One explicit energy answer, the declared outcome of an issued forecast (LP3 preregistration section 3). Only the check-in's
/// explicit `energy` field counts: the feeling, the `energy ?? feel` forecast-label fallback, and session ratings are not outcomes.
public struct EnergyResponse: Sendable, Equatable, Codable {
    /// The check-in id (`feel.<seconds>`).
    public let id: String
    public let recordedAt: Date
    /// The check-in's own fixed UTC offset (local clock and local day).
    public let timezoneOffset: TimeInterval
    /// 1…5.
    public let energy: Int

    public init(id: String, recordedAt: Date, timezoneOffset: TimeInterval, energy: Int) {
        self.id = id
        self.recordedAt = recordedAt
        self.timezoneOffset = timezoneOffset
        self.energy = energy
    }

    /// The explicit energy answer of a check-in; nil when the check-in has no energy answer.
    public init?(checkIn: FeelCheckIn) {
        guard let energy = checkIn.energy else { return nil }
        self.init(id: checkIn.id, recordedAt: checkIn.recordedAt, timezoneOffset: checkIn.timezoneOffset, energy: energy)
    }

    /// `EnergyBand(energy:)`; nil outside 1…5.
    public var band: EnergyBand? { EnergyBand(energy: energy) }
}
