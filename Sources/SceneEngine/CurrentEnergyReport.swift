import Foundation

/// One explicit current-energy answer as the scene sees it (LP4 design §4.1, §5.1). AppCore builds it from a stored check-in's
/// explicit energy answer (the same field LP2 writes as an `.energy` forecast label and LP3 reads as an `EnergyResponse`); the feel
/// answer, session ratings and anything wearable-derived are never reports (LP4-D1).
public struct CurrentEnergyReport: Sendable, Equatable, Codable, Hashable {
    /// The answer, 1…5 (higher = more energy). Values outside 1…5 are ignored by `CurrentEnergyPolicy`.
    public let value: Int
    /// When the person answered.
    public let observedAt: Date
    /// When the app had the answer. Equal to `observedAt` for in-app check-ins; later for a delayed surface. A report is never used
    /// before it was available, and a late arrival never extends its validity (that counts from `observedAt`).
    public let availableAt: Date
    /// The surface it came from (`CheckInEntry` raw value in production); opaque to the engine.
    public let surface: String
    /// The energy question's version. The LP4-D5 band mapping covers `SceneConstants.Scene.CurrentEnergy.questionVersions`.
    public let questionVersion: Int
    /// A stable record id (the check-in id in production): the tie-break when two reports share `observedAt`.
    public let recordID: String

    public init(value: Int, observedAt: Date, availableAt: Date, surface: String, questionVersion: Int, recordID: String) {
        self.value = value
        self.observedAt = observedAt
        self.availableAt = availableAt
        self.surface = surface
        self.questionVersion = questionVersion
        self.recordID = recordID
    }

    /// The band of the answer (LP4-D5), or nil when the value or the question version is not covered by the mapping.
    public var band: SpiritBand? {
        guard SceneConstants.Scene.CurrentEnergy.questionVersions.contains(questionVersion) else { return nil }
        return SpiritBand(energy: value)
    }

    /// Sort order of the policy (LP4 design §4.3 rule 5): by `observedAt`, then `recordID`; the remaining fields only make the order
    /// total, so that the policy's result never depends on the order of its input.
    static func isEarlier(_ lhs: CurrentEnergyReport, _ rhs: CurrentEnergyReport) -> Bool {
        if lhs.observedAt != rhs.observedAt { return lhs.observedAt < rhs.observedAt }
        if lhs.recordID != rhs.recordID { return lhs.recordID < rhs.recordID }
        if lhs.availableAt != rhs.availableAt { return lhs.availableAt < rhs.availableAt }
        if lhs.value != rhs.value { return lhs.value < rhs.value }
        if lhs.questionVersion != rhs.questionVersion { return lhs.questionVersion < rhs.questionVersion }
        return lhs.surface < rhs.surface
    }
}
