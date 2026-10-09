import Foundation

/// 夜间通道（`NightCoverage.channelsPresent`）。rawValue 是契约。
public enum NightChannel: String, Sendable, Codable, CaseIterable {
    case restingHeartRate
    case hrv
    case respiratoryRate
    case skinTemperature
    case bloodOxygen
}
