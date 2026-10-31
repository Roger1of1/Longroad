import Foundation
import Insights
import SceneEngine

/// Section 6d, LP6 part: what the issued records hold for the bounded personal-calibration trial
/// (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 11 and 14). Operations only: record coverage, issue triggers,
/// how often F0-display and F0-fixed differ at issue (known before any outcome), whether every stored F0 band and C1 entry
/// recomputes bit for bit from the stored data, and each C1 candidate's weekly δ trajectory and fallbacks. No candidate is scored
/// against outcomes here: the trial's analysis does that once, on locked data (sections 9 and 12; an N-of-1 report is for
/// operations and stability only).
enum ShadowForecastLines {

    /// Counts and checks over the stored records (pure; the lines below only format it).
    struct Summary: Equatable {
        var records = 0
        var withInputs = 0
        var withReference = 0
        var withShadow = 0
        /// Trigger name → records ("not recorded" for records written before LP6).
        var triggers: [String: Int] = [:]
        /// Records with F0-fixed whose F0-display band differs from it.
        var divergent = 0
        var displayChecked = 0
        var displayReproduced = 0
        var referenceChecked = 0
        var referenceReproduced = 0
        var entriesChecked = 0
        var entriesReproduced = 0
        /// The records (ids) whose stored values did not recompute.
        var mismatched: [String] = []
        var candidates: [Candidate] = []
    }

    /// One C1 candidate's stored entries.
    struct Candidate: Equatable {
        let id: String
        var entries = 0
        var fallbacks = 0
        /// Entries whose band differs from the record's F0-fixed band.
        var differFromFixed = 0
        /// One estimate per week (estimation cutoff), ascending by cutoff; fallback entries are not estimates.
        var weeks: [Week] = []
    }

    /// A week's estimate as stored in the entries.
    struct Week: Equatable {
        let cutoff: Date
        let steps: Int
        let trainingCount: Int
        let pairsWithoutInputs: Int
    }

    static let notRecorded = "not recorded"

    /// An energy response as C1's neutral answer (check-ins are stored when answered: available at their own time).
    static func response(_ response: EnergyResponse) -> PersonalOffsetCalibration.Response {
        PersonalOffsetCalibration.Response(
            id: response.id, observedAt: response.recordedAt, availableAt: response.recordedAt, energy: response.energy
        )
    }

    static func summary(records: [IssuedForecast], responses: [EnergyResponse]) -> Summary {
        let answers = responses.map { Self.response($0) }
        var summary = Summary()
        var candidates: [String: Candidate] = [:]
        var weekly: [Date: (reference: ForecastParameters, estimates: [PersonalOffsetCalibration.Estimate])] = [:]
        for record in records {
            summary.records += 1
            summary.triggers[record.issueTrigger ?? notRecorded, default: 0] += 1
            var reproduced = true
            if record.forecastInputs != nil {
                summary.withInputs += 1
                summary.displayChecked += 1
                if record.recomputedWeather == record.predictedWeather { summary.displayReproduced += 1 } else { reproduced = false }
            }
            if let reference = record.referenceForecast {
                summary.withReference += 1
                if reference.band != record.predictedBand { summary.divergent += 1 }
                if record.forecastInputs != nil {
                    summary.referenceChecked += 1
                    // Weather and band exactly, R(target) within a tolerance: the stored instants' JSON round trip moves it by ulps.
                    if record.reproducesReferenceForecast == true { summary.referenceReproduced += 1 } else { reproduced = false }
                }
            }
            if let entries = record.shadowForecasts {
                summary.withShadow += 1
                let expected = recomputed(record, entries: entries, records: records, answers: answers, weekly: &weekly)
                for (index, entry) in entries.enumerated() {
                    summary.entriesChecked += 1
                    if let expected, index < expected.count, expected[index] == entry {
                        summary.entriesReproduced += 1
                    } else {
                        reproduced = false
                    }
                    tally(entry, fixed: record.referenceForecast?.band, into: &candidates)
                }
            }
            if !reproduced { summary.mismatched.append(record.recordID) }
        }
        let order = SceneConstants.Forecast.PersonalOffset.candidates.map(\.id)
        summary.candidates = candidates.values.sorted { lhs, rhs in
            (order.firstIndex(of: lhs.id) ?? order.count, lhs.id) < (order.firstIndex(of: rhs.id) ?? order.count, rhs.id)
        }
        return summary
    }

    /// The block `record` should hold, recomputed from the stored data: the fallback entries when the stored block fell back, else
    /// the week's estimates (computed once per cutoff and reference) applied to the record's inputs. The week's cutoff is the one
    /// the entries store when it is that week's Monday 00:00 (`PersonalOffsetCalibration.estimationCutoff(of:)`: the device takes
    /// it in its zone, which the record does not name).
    private static func recomputed(
        _ record: IssuedForecast, entries: [IssuedForecast.ShadowForecast], records: [IssuedForecast],
        answers: [PersonalOffsetCalibration.Response],
        weekly: inout [Date: (reference: ForecastParameters, estimates: [PersonalOffsetCalibration.Estimate])]
    ) -> [IssuedForecast.ShadowForecast]? {
        guard let inputs = record.forecastInputs, let reference = record.referenceForecast,
              let cutoff = PersonalOffsetCalibration.estimationCutoff(of: record) else { return nil }
        if let reason = entries.lazy.compactMap({ $0.auxiliary.personalOffset?.fallback }).first {
            return PersonalOffsetCalibration.fallbackShadowForecasts(reference: reference, cutoff: cutoff, reason: reason)
        }
        let estimates: [PersonalOffsetCalibration.Estimate]
        if let known = weekly[cutoff], known.reference == reference.parameters {
            estimates = known.estimates
        } else {
            estimates = PersonalOffsetCalibration.estimates(
                records: records, responses: answers, cutoff: cutoff, reference: reference.parameters
            )
            weekly[cutoff] = (reference.parameters, estimates)
        }
        return PersonalOffsetCalibration.shadowForecasts(
            inputs: inputs, targetTime: record.targetTime, reference: reference.parameters, estimates: estimates
        )
    }

    private static func tally(_ entry: IssuedForecast.ShadowForecast, fixed: ForecastRatingBand?, into candidates: inout [String: Candidate]) {
        var candidate = candidates[entry.candidateID] ?? Candidate(id: entry.candidateID)
        candidate.entries += 1
        if let fixed, entry.band != fixed { candidate.differFromFixed += 1 }
        if let details = entry.auxiliary.personalOffset {
            if details.fallback != nil {
                candidate.fallbacks += 1
            } else if !candidate.weeks.contains(where: { $0.cutoff == details.estimationCutoff }) {
                candidate.weeks.append(Week(
                    cutoff: details.estimationCutoff, steps: details.deltaSteps, trainingCount: details.trainingCount,
                    pairsWithoutInputs: details.pairsWithoutInputs
                ))
                candidate.weeks.sort { $0.cutoff < $1.cutoff }
            }
        }
        candidates[entry.candidateID] = candidate
    }

    static func lines(records: [IssuedForecast], responses: [EnergyResponse], offset: TimeInterval) -> [String] {
        var lines = ["#### LP6: issue-time inputs, F0-fixed and the C1 shadow (operations only, no outcome scores)", ""]
        let summary = summary(records: records, responses: responses)
        guard summary.records > 0 else { return lines + ["No issued forecasts recorded yet."] }
        lines.append(
            "Records \(summary.records): with issue-time inputs \(summary.withInputs), with F0-fixed \(summary.withReference), "
                + "with a shadow block \(summary.withShadow) (earlier records: not recorded)."
        )
        let triggers = summary.triggers.sorted { lhs, rhs in (-lhs.value, lhs.key) < (-rhs.value, rhs.key) }
        lines.append("Issue triggers: " + triggers.map { "\($0.key) \($0.value)" }.joined(separator: ", ") + ".")
        if summary.withReference > 0 {
            lines.append(
                "F0-display ≠ F0-fixed at issue: \(summary.divergent) of \(summary.withReference) "
                    + "(\(InspectFormat.percent(Double(summary.divergent) / Double(summary.withReference))))."
            )
        }
        lines.append(
            "Recomputed from the stored data, bit for bit (F0-fixed's R(target) within 1e-9): F0-display \(summary.displayReproduced) / \(summary.displayChecked), "
                + "F0-fixed \(summary.referenceReproduced) / \(summary.referenceChecked), "
                + "C1 entries \(summary.entriesReproduced) / \(summary.entriesChecked)."
        )
        if !summary.mismatched.isEmpty {
            lines.append("⚠ Not reproduced: " + summary.mismatched.prefix(10).joined(separator: ", ")
                + (summary.mismatched.count > 10 ? " and \(summary.mismatched.count - 10) more." : "."))
        }
        guard !summary.candidates.isEmpty else { return lines }
        lines.append("")
        var table = MarkdownTable([
            "Candidate", "Entries", "Fallbacks", "Band ≠ F0-fixed", "Weeks", "δ changes", "Weeks at a grid edge", "Latest δ",
            "Latest training pairs", "Pairs without inputs",
        ])
        let edges: Set<Int> = [SceneConstants.Forecast.PersonalOffset.deltaSteps.lowerBound, SceneConstants.Forecast.PersonalOffset.deltaSteps.upperBound]
        for candidate in summary.candidates {
            let steps = candidate.weeks.map(\.steps)
            let changes = zip(steps, steps.dropFirst()).filter { $0 != $1 }.count
            let latest = candidate.weeks.last
            table.append([
                candidate.id, "\(candidate.entries)", "\(candidate.fallbacks)", "\(candidate.differFromFixed)", "\(steps.count)",
                "\(changes)", "\(steps.filter { edges.contains($0) }.count)",
                latest.map { InspectFormat.signed(PersonalOffsetCalibration.delta(steps: $0.steps), 2) } ?? "—",
                latest.map { "\($0.trainingCount)" } ?? "—", latest.map { "\($0.pairsWithoutInputs)" } ?? "—",
            ])
        }
        lines.append(table.render())
        if let latest = summary.candidates.compactMap({ $0.weeks.last?.cutoff }).max() {
            lines.append("")
            lines.append("Latest estimation cutoff \(InspectFormat.timestamp(latest, offset: offset)) (Monday 00:00 local at issue).")
        }
        return lines
    }
}
