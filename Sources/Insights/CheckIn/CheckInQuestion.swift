import Foundation

/// A check-in question as it was asked: a stable id and the version of its wording and scale (LP6 protocol section 11, LP2 item 1;
/// 31 October 2026). Stored with each check-in (`FeelCheckIn.feelQuestion`, `.energyQuestion`). A changed wording, scale or set of
/// answer labels is a new version; a different question is a new id. Ids and versions are never reused.
public struct CheckInQuestion: Sendable, Equatable, Codable, Hashable {
    /// For example "checkIn.energy".
    public let id: String
    /// 1 for the first wording.
    public let version: Int

    public init(id: String, version: Int) {
        self.id = id
        self.version = version
    }
}
