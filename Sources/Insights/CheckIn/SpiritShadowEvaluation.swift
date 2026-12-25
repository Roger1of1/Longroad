import Foundation

/// LP4 Step C evidence (31 October 2026; design `docs/plans/2026-10-22-lp4-scene-axes-design.md`, 30 October addendum): would the
/// spirit Step C draws — an earlier energy answer still valid, else the prediction from the body — have matched the energy the person
/// then reported? Each explicit energy answer is paired with the shadow reading its own check-in recorded when it opened
/// (`CheckInExposure.shadowSpirit`) and with the morning-tier spirit the figure actually wore then (`CheckInExposure.spirit`, the
/// comparator), on the same pairs. Descriptive only: nothing is fitted and nothing in the app changes; Roger reads it before Step C.
/// Pure and deterministic; independent of input order.
///
/// Rules, fixed here (`version`) before any stored answer is read:
///
/// 1. **Answers**: stored check-ins with an explicit energy answer 1…5 to the energy question version 1 (`question`; a check-in that
///    did not record its question was asked version 1), the one asked while these pairs were gathered. Others are counted
///    (`notCovered`), those to version 2 of 25 December 2026 among them: the same scale in other words is not pooled with the first.
/// 2. **Bands** (LP4-D5): 1 drained, 2 low, 3 steady, 4–5 high, on the ordinal scale high 0, steady 1, low 2, drained 3. Error =
///    shown − answered in band steps (positive: the picture showed less energy than the person reported); the ordinal error is its
///    absolute value.
/// 3. **Recorded**: the check-in's exposure holds a shadow reading. Check-ins stored before it was recorded, the line-art and locked
///    pictures (no snapshot drawn) and snapshots written without the current-energy inputs have none (`notRecorded`).
/// 4. **No look-ahead** (a guard; the app takes the reading at the opening, before the answer exists): the check-in opened at or before
///    its answer, and a reported reading's answer was observed at or before the opening and strictly before this answer. A pair failing
///    either is excluded (`lookAhead`; 0 expected).
/// 5. **Corrections** (LP4-D15, `correctionWindow` 5 minutes): an answer followed by a newer one at most 5 minutes later is dropped, and
///    so is a pair whose reported reading is an answer at most 5 minutes older than this one (the corrected answer itself)
///    (`corrections`).
/// 6. **Rules version**: only readings made under the newest policy rules version present are pooled (`ShadowSpirit.rulesVersion`);
///    the rest are counted (`otherRules`).
/// 7. **Comparator**: the morning-tier vector the figure wore; a pair whose worn vector is none of the four is excluded
///    (`noComparator`), so every group compares the shadow with the comparator on identical pairs.
/// 8. **Groups**: by the reading's source — `reported`, `predicted`, `unknown` (the picture would draw the Steady vector, LP4-D6, so it
///    is scored as Steady) — and two pooled ones: `stepC` (every pair, the band Step C would draw) and `bodyPrediction` (every pair
///    whose reading recorded the body's prediction, scored by that prediction whatever the source). Per group, for the shadow and for
///    the comparator: pairs, exact matches, Σ|error|, Σ error, and the 4 × 4 table of shown band by answered band.
/// 9. **Readable**: a group with at least `readableMinimumPairs` (20) pairs. Below it, the counts are the record.
///
/// Rules are applied in order (1, 3, 4, 5, 6, 7): an excluded answer is counted under the first rule that excludes it.
public enum SpiritShadowEvaluation {

    /// The rules of the type comment. Any change to them is a new version.
    public static let version = "lp4-spirit-shadow 1.0.0"
    /// Rule 1: the energy question whose answers are read.
    public static let question = CheckInQuestion(id: "checkIn.energy", version: 1)
    /// Rule 5: LP4-D15's correction window (SceneEngine `SceneConstants.Scene.CurrentEnergy.correctionWindow`; AppPresentationTests
    /// compare the two).
    public static let correctionWindow: TimeInterval = 5 * 60
    /// Rule 9.
    public static let readableMinimumPairs = 20

    public typealias Band = CheckInExposure.Spirit

    /// Rule 8's groups, in report order.
    public enum Group: String, Sendable, CaseIterable {
        case reported
        case predicted
        case unknown
        case stepC
        case bodyPrediction
    }

    /// One predictor's agreement with the answers over a set of pairs (rule 8). Integer sums, so the record is exact.
    public struct Score: Sendable, Equatable {
        public private(set) var pairs = 0
        public private(set) var exactMatches = 0
        /// Σ |shown − answered| in band steps.
        public private(set) var absoluteErrorSum = 0
        /// Σ (shown − answered) in band steps.
        public private(set) var signedErrorSum = 0
        /// `confusion[shown.depth][answered.depth]`.
        public private(set) var confusion: [[Int]] = Array(repeating: Array(repeating: 0, count: 4), count: 4)

        public init() {}

        mutating func add(shown: Band, answered: Band) {
            let error = shown.depth - answered.depth
            pairs += 1
            if error == 0 { exactMatches += 1 }
            absoluteErrorSum += abs(error)
            signedErrorSum += error
            confusion[shown.depth][answered.depth] += 1
        }

        /// Pairs where `shown` was shown and `answered` answered.
        public func count(shown: Band, answered: Band) -> Int {
            confusion[shown.depth][answered.depth]
        }

        public var exactMatchRate: Double? { pairs == 0 ? nil : Double(exactMatches) / Double(pairs) }
        /// The mean ordinal error (band steps).
        public var meanAbsoluteError: Double? { pairs == 0 ? nil : Double(absoluteErrorSum) / Double(pairs) }
        /// The mean signed error: positive = the picture showed less energy than answered.
        public var meanSignedError: Double? { pairs == 0 ? nil : Double(signedErrorSum) / Double(pairs) }
    }

    /// A group's shadow score and the comparator's on the same pairs.
    public struct GroupResult: Sendable, Equatable {
        public let group: Group
        public internal(set) var shadow = Score()
        public internal(set) var comparator = Score()

        public var pairs: Int { shadow.pairs }
        /// Rule 9.
        public var isReadable: Bool { pairs >= SpiritShadowEvaluation.readableMinimumPairs }
    }

    public struct Report: Sendable, Equatable {
        public let version: String
        /// Check-ins read.
        public let checkIns: Int
        /// Explicit energy answers (rule 1, covered ones).
        public let answers: Int
        /// Energy answers to another question version, or outside 1…5 (rule 1).
        public let notCovered: Int
        /// Rule 3.
        public let notRecorded: Int
        /// Rule 4.
        public let lookAhead: Int
        /// Rule 5.
        public let corrections: Int
        /// Rule 6.
        public let otherRules: Int
        /// Rule 7.
        public let noComparator: Int
        /// The pooled rules version (rule 6); nil when no answer recorded a reading.
        public let rulesVersion: Int?
        /// Every group of rule 8, in `Group.allCases` order.
        public let groups: [GroupResult]

        public func result(_ group: Group) -> GroupResult {
            groups.first { $0.group == group } ?? GroupResult(group: group)
        }

        /// The pairs evaluated (the `stepC` group holds every one).
        public var pairs: Int { result(.stepC).pairs }
    }

    /// The report over `checkIns` (any order; feeling-only check-ins are read and skipped).
    public static func evaluate(_ checkIns: [FeelCheckIn]) -> Report {
        let sorted = checkIns.sorted { lhs, rhs in
            lhs.recordedAt != rhs.recordedAt ? lhs.recordedAt < rhs.recordedAt : lhs.id < rhs.id
        }
        let withEnergy = sorted.filter { $0.energy != nil }
        let covered = withEnergy.filter(isCovered)
        let rulesVersion = covered.compactMap { $0.exposure?.shadowSpirit?.rulesVersion }.max()

        var notRecorded = 0
        var lookAhead = 0
        var corrections = 0
        var otherRules = 0
        var noComparator = 0
        var groups = Group.allCases.map { GroupResult(group: $0) }
        func add(_ group: Group, shown: Band, answered: Band, worn: Band) {
            guard let index = Group.allCases.firstIndex(of: group) else { return }
            groups[index].shadow.add(shown: shown, answered: answered)
            groups[index].comparator.add(shown: worn, answered: answered)
        }

        for (index, checkIn) in covered.enumerated() {
            guard let exposure = checkIn.exposure, let shadow = exposure.shadowSpirit else {
                notRecorded += 1
                continue
            }
            guard !readsAhead(shadow, exposure: exposure, answeredAt: checkIn.recordedAt) else {
                lookAhead += 1
                continue
            }
            let next = covered.index(after: index)
            let corrected = next < covered.endIndex
                && covered[next].recordedAt.timeIntervalSince(checkIn.recordedAt) <= correctionWindow
            guard !corrected, !readsCorrection(shadow, answeredAt: checkIn.recordedAt) else {
                corrections += 1
                continue
            }
            guard shadow.rulesVersion == rulesVersion else {
                otherRules += 1
                continue
            }
            guard let worn = exposure.spirit else {
                noComparator += 1
                continue
            }
            guard let energy = checkIn.energy, let answered = Band(energy: energy) else { continue }
            let group: Group = switch shadow.source {
            case .reported: .reported
            case .predicted: .predicted
            case .unknown: .unknown
            }
            add(group, shown: shadow.drawnBand, answered: answered, worn: worn)
            add(.stepC, shown: shadow.drawnBand, answered: answered, worn: worn)
            if let body = shadow.bodyPrediction {
                add(.bodyPrediction, shown: body, answered: answered, worn: worn)
            }
        }
        return Report(
            version: version, checkIns: checkIns.count, answers: covered.count, notCovered: withEnergy.count - covered.count,
            notRecorded: notRecorded, lookAhead: lookAhead, corrections: corrections, otherRules: otherRules,
            noComparator: noComparator, rulesVersion: rulesVersion, groups: groups
        )
    }

    /// Rule 1: an answer 1…5 to the covered question (or to an unrecorded one, which was version 1).
    static func isCovered(_ checkIn: FeelCheckIn) -> Bool {
        guard let energy = checkIn.energy, Band(energy: energy) != nil else { return false }
        return checkIn.energyQuestion.map { $0 == question } ?? true
    }

    /// Rule 4: the reading could know something from after the opening, or this answer itself.
    static func readsAhead(_ shadow: CheckInExposure.ShadowSpirit, exposure: CheckInExposure, answeredAt: Date) -> Bool {
        if exposure.shownAt > answeredAt { return true }
        guard shadow.source == .reported else { return false }
        guard let observedAt = shadow.observedAt else { return true }
        return observedAt > exposure.shownAt || observedAt >= answeredAt
    }

    /// Rule 5, second half: a reported reading of an answer at most `correctionWindow` older than this one.
    static func readsCorrection(_ shadow: CheckInExposure.ShadowSpirit, answeredAt: Date) -> Bool {
        guard shadow.source == .reported, let observedAt = shadow.observedAt else { return false }
        return answeredAt.timeIntervalSince(observedAt) <= correctionWindow
    }
}
