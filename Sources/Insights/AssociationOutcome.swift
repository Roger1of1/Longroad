import Foundation

/// 关联的结局。rawValue 是契约。
public enum AssociationOutcome: String, Sendable, Codable, CaseIterable {
    case nextNightHRV
    case nextNightSleepingHeartRate
    case nextNightSleepDuration
    case nextMorningFeel
}
