import Foundation

/// 有没有可指名的原因（R-P7-29：没有就说「没有明显原因」，不编）。
public enum DriverVerdict: String, Sendable, Codable, CaseIterable {
    case contributors
    case noClearDriver
}
