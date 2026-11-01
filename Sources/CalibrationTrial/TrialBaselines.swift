import Foundation

/// The baselines of section 4, each made at issue time from answers available then (never the matched answer, never later data).
///
/// - B-mid: always mid.
/// - B-freq: the person's most frequent band among training responses, add-one smoothing, ties → mid. **Interpretation:** the
///   training responses are C1's: the cleaned answers available before the record's weekly estimation cutoff, all of them, not
///   only matched ones. The cutoff is the one the record's C1 entries store (Monday 00:00 in the device's zone), so a week with a
///   daylight-saving change trains both on the same answers, accepted by the rule offline recomputation applies
///   (`TrialRecord.estimationCutoff`: at or before the issue and within three hours of Monday 00:00 under the issue-time offset);
///   otherwise, and for a record without entries, Monday 00:00 under the issue-time offset. A tie between any bands gives mid.
/// - B-clock: the same, among those training responses in the target's clock slot (target under the issue-time offset, each
///   answer under its own offset); none in that slot → B-freq.
/// - B-persist: the band of the latest answer with availableAt ≤ issuedAt and answer time ≥ issuedAt − 6 h, cleaned among the
///   answers available by the issue time; none → mid.
struct TrialBaselines {

    struct Prediction: Sendable, Equatable {
        let frequency: TrialBand
        let clock: TrialBand
        let persistence: TrialBand
        /// Age of the B-persist answer at issue; nil when B-persist fell back to mid.
        let persistenceAge: TimeInterval?
        /// B-clock had no training response in the slot and used B-freq.
        let clockFellBack: Bool
    }

    private let answers: [TrialAnswer]
    private var training: [Date: [TrialAnswer]] = [:]

    init(answers: [TrialAnswer]) {
        self.answers = answers
    }

    mutating func predict(for record: TrialRecord) -> Prediction {
        let cutoff = record.estimationCutoff
        let trained: [TrialAnswer]
        if let known = training[cutoff] {
            trained = known
        } else {
            trained = TrialMatching.clean(answers) { $0.availableAt < cutoff }.kept
            training[cutoff] = trained
        }
        let frequency = Self.mode(trained.compactMap(\.band))
        let slot = TrialCalendar.slot(record.targetTime, offset: record.timezoneOffset)
        let inSlot = trained.filter { TrialCalendar.slot($0.observedAt, offset: $0.timezoneOffset) == slot }.compactMap(\.band)
        let clock = inSlot.isEmpty ? frequency : Self.mode(inSlot)

        let known = TrialMatching.clean(answers) { $0.availableAt <= record.issuedAt }.kept
        let earliest = record.issuedAt.addingTimeInterval(-TrialConstants.persistenceLookBack)
        let latest = known.last { $0.observedAt >= earliest && $0.observedAt <= record.issuedAt }
        return Prediction(
            frequency: frequency, clock: clock, persistence: latest?.band ?? .mid,
            persistenceAge: latest.map { record.issuedAt.timeIntervalSince($0.observedAt) }, clockFellBack: inSlot.isEmpty
        )
    }

    /// The most frequent band with add-one smoothing; a tie between any bands → mid (so no data → mid).
    static func mode(_ bands: [TrialBand]) -> TrialBand {
        var counts = [1, 1, 1]
        for band in bands { counts[band.rawValue] += 1 }
        let best = counts.max() ?? 0
        let leaders = TrialBand.allCases.filter { counts[$0.rawValue] == best }
        return leaders.count == 1 ? leaders[0] : .mid
    }
}
