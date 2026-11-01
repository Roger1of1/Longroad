import Foundation

/// The neutral inputs of the LP6 analysis. The analysis reads only these; `TrialAdapters` builds them from the stored issued-forecast
/// records (SceneEngine) and check-ins (Insights), so a change to those payloads or to where records are stored is an edit there.

/// Three ordered bands (R-P7-32): energy 1–2 low, 3 mid, 4–5 high; rain low, cloudy mid, clear high.
public enum TrialBand: Int, Sendable, Equatable, Hashable, Comparable, CaseIterable, Codable {
    case low = 0
    case mid = 1
    case high = 2

    /// The band of an explicit energy answer; nil outside 1…5.
    public init?(energy: Int) {
        switch energy {
        case 1, 2: self = .low
        case 3: self = .mid
        case 4, 5: self = .high
        default: return nil
        }
    }

    /// |self − other| ∈ {0, 1, 2}.
    public func error(to other: TrialBand) -> Int { abs(rawValue - other.rawValue) }

    public static func < (lhs: TrialBand, rhs: TrialBand) -> Bool { lhs.rawValue < rhs.rawValue }

    public var name: String {
        switch self {
        case .low: "low"
        case .mid: "mid"
        case .high: "high"
        }
    }
}

/// What the person could see when answering (section 3 "Exposure"; LP2 item 3). Known before the outcome.
public enum TrialExposure: Sendable, Equatable, Hashable {
    /// The sky was on screen, showing this band.
    case sky(TrialBand)
    /// No sky was visible (for example a notification answer).
    case noSky
}

/// One explicit energy answer (the outcome, section 3).
public struct TrialAnswer: Sendable, Equatable {
    /// The check-in id.
    public let id: String
    public let observedAt: Date
    /// When the app held the answer (a check-in is stored when answered).
    public let availableAt: Date
    /// The answer's own fixed UTC offset (its local calendar day and clock slot).
    public let timezoneOffset: TimeInterval
    /// 1…5; other values are dropped.
    public let energy: Int
    /// Entry surface (app check-in, widget, notification, Live Activity); nil when not recorded.
    public let surface: String?
    /// The displayed sky at answer time; nil when not recorded.
    public let exposure: TrialExposure?
    /// The energy question's id and version; nil when not recorded.
    public let question: String?

    public init(
        id: String, observedAt: Date, availableAt: Date, timezoneOffset: TimeInterval, energy: Int, surface: String? = nil,
        exposure: TrialExposure? = nil, question: String? = nil
    ) {
        self.id = id
        self.observedAt = observedAt
        self.availableAt = availableAt
        self.timezoneOffset = timezoneOffset
        self.energy = energy
        self.surface = surface
        self.exposure = exposure
        self.question = question
    }

    public var band: TrialBand? { TrialBand(energy: energy) }
}

/// One stored C1 entry of a record's shadow block (section 6), as saved at issue time. The analysis scores it as stored.
public struct TrialEntry: Sendable, Equatable {
    public let candidateID: String
    public let lambda: Double
    public let band: TrialBand
    /// k, with δ = k · 0.02.
    public let deltaSteps: Int
    /// The week's estimation cutoff.
    public let cutoff: Date
    public let trainingCount: Int
    /// The fallback reason (δ = 0 and the F0-fixed band); nil when δ was estimated.
    public let fallback: String?
    /// The candidate implementation's version.
    public let version: String

    public init(
        candidateID: String, lambda: Double, band: TrialBand, deltaSteps: Int, cutoff: Date, trainingCount: Int, fallback: String?,
        version: String
    ) {
        self.candidateID = candidateID
        self.lambda = lambda
        self.band = band
        self.deltaSteps = deltaSteps
        self.cutoff = cutoff
        self.trainingCount = trainingCount
        self.fallback = fallback
        self.version = version
    }
}

/// One issued forecast (LP3 record with its LP6 fields).
public struct TrialRecord: Sendable, Equatable {
    public let id: String
    public let issuedAt: Date
    public let targetTime: Date
    public let horizon: TimeInterval
    /// The issue-time fixed UTC offset.
    public let timezoneOffset: TimeInterval
    /// The SceneEngine version that issued it (the trajectory lock, section 4).
    public let sceneVersion: String
    /// F0-display: the band the person was shown for the target.
    public let display: TrialBand
    /// F0-fixed; nil in records written before LP6.
    public let fixed: TrialBand?
    /// The record kept its issue-time forecast inputs.
    public let hasInputs: Bool
    /// The shadow block; nil when none was written.
    public let entries: [TrialEntry]?
    /// "whoop" or "appleWatch"; nil when unknown.
    public let nightSource: String?
    /// Ties between records with the same issue time go to the smaller key (the canonical encoding, as on the device).
    public let tieKey: [UInt8]

    public init(
        id: String, issuedAt: Date, targetTime: Date, horizon: TimeInterval, timezoneOffset: TimeInterval, sceneVersion: String,
        display: TrialBand, fixed: TrialBand?, hasInputs: Bool, entries: [TrialEntry]?, nightSource: String?, tieKey: [UInt8] = []
    ) {
        self.id = id
        self.issuedAt = issuedAt
        self.targetTime = targetTime
        self.horizon = horizon
        self.timezoneOffset = timezoneOffset
        self.sceneVersion = sceneVersion
        self.display = display
        self.fixed = fixed
        self.hasInputs = hasInputs
        self.entries = entries
        self.nightSource = nightSource
        self.tieKey = tieKey
    }

    /// The stored entry of `candidateID`, if any.
    public func entry(_ candidateID: String) -> TrialEntry? {
        entries?.first { $0.candidateID == candidateID }
    }

    /// The weekly cutoff its C1 entries were estimated at, by the rule offline recomputation reads it back with
    /// (`TrialAdapters.acceptedCutoff`, the device's rule): the cutoff the entries store when it is at or before the issue and
    /// within three hours of Monday 00:00 under the issue-time offset, else that Monday 00:00, also for a record without entries.
    /// All five entries store the same cutoff; this reads the first, as offline recomputation does (B-freq and B-clock, which no λ
    /// owns), and `estimationCutoff(of:)` a given entry's (the locked λ's stability weeks). The analysis never reads a stored
    /// cutoff unchecked: one after the issue would train the baselines on later answers.
    var estimationCutoff: Date { estimationCutoff(of: entries?.first) }

    /// `estimationCutoff` from `entry`'s stored cutoff (nil: Monday 00:00 under the issue-time offset).
    func estimationCutoff(of entry: TrialEntry?) -> Date {
        TrialAdapters.acceptedCutoff(stored: entry?.cutoff, issuedAt: issuedAt, timezoneOffset: timezoneOffset)
    }
}

/// One run of the production four-parameter calibrator (comparator divergence, section 7).
public struct TrialCalibratorRun: Sendable, Equatable {
    public let ranAt: Date
    /// The run changed at least one parameter.
    public let moved: Bool

    public init(ranAt: Date, moved: Bool) {
        self.ranAt = ranAt
        self.moved = moved
    }
}

/// One participant's data, as read from a copied store or an export.
public struct TrialParticipantData: Sendable, Equatable {
    /// The study id given at enrolment (section 9).
    public let studyID: String
    public let enrolledAt: Date
    public let records: [TrialRecord]
    public let answers: [TrialAnswer]
    public let calibratorRuns: [TrialCalibratorRun]
    /// When each stored issued-forecast record and check-in that could not be decoded was recorded (the event table's time; section
    /// 14). The development report counts them by period.
    public let decodingFailureTimes: [Date]
    /// Where the data came from (printed; never used in a computation).
    public let source: String

    public init(
        studyID: String, enrolledAt: Date, records: [TrialRecord], answers: [TrialAnswer], calibratorRuns: [TrialCalibratorRun] = [],
        decodingFailureTimes: [Date] = [], source: String = ""
    ) {
        self.studyID = studyID
        self.enrolledAt = enrolledAt
        self.records = records
        self.answers = answers
        self.calibratorRuns = calibratorRuns
        self.decodingFailureTimes = decodingFailureTimes
        self.source = source
    }

    /// Stored issued-forecast records and check-ins that could not be decoded, over the whole history.
    public var decodingFailures: Int { decodingFailureTimes.count }
}
