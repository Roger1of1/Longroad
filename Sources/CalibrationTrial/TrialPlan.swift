import Foundation

/// What a run of the analysis is told: the committed allocation seed, the evaluation block, D_dev and, for the final analysis, the
/// values the interim amendment fixed (section 9 step 2). Read from a manifest (`TrialManifest`) by the command.
public struct TrialPlan: Sendable, Equatable {

    /// One evaluation block (section 4, LP6-Q10): blocks are analysed separately and never pooled. A record belongs to the block
    /// when its SceneEngine version is listed and it was issued in [start, end); an answer when it was given in [start, end).
    public struct Block: Sendable, Equatable {
        public let id: String
        public let sceneVersions: Set<String>
        public let start: Date?
        public let end: Date?

        public init(id: String, sceneVersions: Set<String>, start: Date? = nil, end: Date? = nil) {
            self.id = id
            self.sceneVersions = sceneVersions
            self.start = start
            self.end = end
        }

        func contains(_ date: Date) -> Bool {
            if let start, date < start { return false }
            if let end, date >= end { return false }
            return true
        }

        func contains(_ record: TrialRecord) -> Bool {
            sceneVersions.contains(record.sceneVersion) && contains(record.issuedAt)
        }
    }

    /// The interim amendment's values (section 9 step 2): without them the final analysis does not run.
    public struct Lock: Sendable, Equatable {
        /// The commit that holds the locked analysis code (section 9 "Lock").
        public let commit: String
        /// The selected λ (one of the five).
        public let lambda: Double
        /// The divergent-share level of section 13 (share of matched forecasts with F0-display ≠ F0-fixed).
        public let divergentShareLevel: Double
        /// The confirmation size of section 12: participants contributing final-evaluation data, overall and held out.
        public let targetParticipants: Int
        public let targetHeldOut: Int?
        /// Δ* (printed; the rule does not use it).
        public let declaredEffect: Double?

        public init(
            commit: String, lambda: Double, divergentShareLevel: Double, targetParticipants: Int, targetHeldOut: Int? = nil,
            declaredEffect: Double? = nil
        ) {
            self.commit = commit
            self.lambda = lambda
            self.divergentShareLevel = divergentShareLevel
            self.targetParticipants = targetParticipants
            self.targetHeldOut = targetHeldOut
            self.declaredEffect = declaredEffect
        }

        /// The candidate id of the locked λ; nil when λ is not one of the five.
        public var candidateID: String? {
            TrialConstants.candidates.first { $0.lambda == lambda }?.id
        }
    }

    /// The seed committed with the accepted protocol (section 9), as bytes.
    public let allocationSeed: [UInt8]
    public let block: Block
    /// D_dev when the plan names it; nil → first enrolment + 8 weeks (LP6-Q5).
    public let developmentCutoff: Date?
    /// Data observed or issued at or after this instant are ignored; nil → one second after the latest record or answer.
    public let asOf: Date?
    public let lock: Lock?

    public init(allocationSeed: [UInt8], block: Block, developmentCutoff: Date? = nil, asOf: Date? = nil, lock: Lock? = nil) {
        self.allocationSeed = allocationSeed
        self.block = block
        self.developmentCutoff = developmentCutoff
        self.asOf = asOf
        self.lock = lock
    }
}
