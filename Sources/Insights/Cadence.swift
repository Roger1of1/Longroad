import Foundation

/// 采样节奏。
public enum Cadence: String, Sendable, Codable, CaseIterable {
    case nightly
    case daily
    case weekly
    case sparse
}
