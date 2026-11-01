import Foundation
import VitalsCore
@testable import ModelEngine

/// The discrete outcomes of a replay, as text that does not depend on the platform's math library (TS-4, 1 November 2026).
///
/// `EngineFingerprint` hashes doubles, so its values differ between Darwin's libm and glibc in the last place and carry one
/// pinned value per platform (`PlatformFingerprint`). What a user sees is decided from those doubles by thresholds. This summary
/// keeps only the decisions, by day index, so one pinned value must hold on macOS and Linux alike: a last-place difference that
/// flips a decision fails on both platforms.
///
/// Covered, one line per outcome with the days it holds (`a-b` is a run of days; a line with no day is left out):
/// - the active layers; the context labels after the engine's relabelling (R1, R3); the acute verdict (other than `none`), the
///   acute yellow flag, the confirmation layer's red and its withheld gate (the alert colours); the SWC band position and the
///   sustained band (other than `within`; `none` = no sustained band yet). With the yellow and red flags the band positions make
///   the status tier (`AgeEngine.StatusItem.tier`), so the tier is covered without linking AgeEngine;
/// - the Kiviniemi trigger, the features being recalibrated and the degradation keys;
/// - each long-term finding (key, day, direction, MDC and MCID flags, method, kind) and each behaviour finding (key, weeks);
/// - the δ reselection (day, chosen grid value and reason per key: a grid value is a literal, so it prints the same everywhere);
/// - from the snapshot: the relabels, the first scored day, the last calibration, long-term and behaviour evaluation days and
///   the hardware-change days.
///
/// Not covered: the doubles themselves (levels, z, statistics, thresholds), which are what the per-platform fingerprints pin.
enum EngineDecisions {

    static func summary(_ result: EngineFingerprint.Result) -> [String] {
        let outputs = result.outputs
        var lines: [String] = []
        func add(_ name: String, _ holds: (DailyEngineOutput) -> Bool) {
            let days = outputs.filter(holds).map(\.dayIndex)
            if !days.isEmpty { lines.append("\(name): \(runs(days))") }
        }
        add("layer.acuteRules") { $0.activeLayers.acuteRules }
        add("layer.acuteCUSUM") { $0.activeLayers.acuteCUSUM }
        add("layer.longTerm") { $0.activeLayers.longTerm }
        add("layer.behavior") { $0.activeLayers.behavior }
        add("layer.swcBand") { $0.activeLayers.swcBand }
        for label in ContextLabel.allCases.sorted(by: { $0.rawValue < $1.rawValue }) {
            add("label.\(label.rawValue)") { $0.labels.contains(label) }
        }
        for verdict in [AcuteVerdict.exogenousSingleNight, .illnessCandidate, .hotNight] {
            add("acute.\(verdict.rawValue)") { $0.acute == verdict }
        }
        add("yellow") { $0.acuteIsYellow }
        add("red") { $0.cusumIsRed }
        add("gateWithheld") { $0.cusumGateWithheld }
        for band in [BandPosition.above, .below, .unavailable] {
            add("band.\(band.rawValue)") { $0.band == band }
        }
        add("sustained.none") { $0.sustainedBand == nil }
        for band in [BandPosition.above, .below, .unavailable] {
            add("sustained.\(band.rawValue)") { $0.sustainedBand == band }
        }
        add("kiviniemi") { $0.kiviniemiTrigger }
        for key in FeatureKey.allCases {
            add("recalibrating.\(key.rawValue)") { $0.recalibratingFeatures?.contains(key) == true }
        }
        for key in Set(outputs.flatMap { $0.degradations.map(\.key) }).sorted() {
            add("degradation.\(key)") { $0.degradations.contains { $0.key == key } }
        }
        for output in outputs {
            for finding in output.longTermFindings.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                lines.append(
                    "longTerm.\(finding.key.rawValue)@\(output.dayIndex): evaluated \(finding.evaluatedAtDay), "
                        + "\(finding.isImprovement ? "improvement" : "decline"), MDC \(finding.exceedsMDC), MCID \(finding.exceedsMCID), "
                        + "method \(finding.method?.rawValue ?? "-"), kind \(finding.kind?.rawValue ?? "-")"
                )
            }
        }
        let behavior = Set(outputs.flatMap { $0.behaviorFindings.map { "\($0.key.rawValue) \($0.weeks)w" } })
        for name in behavior.sorted() {
            add("behavior.\(name)") { $0.behaviorFindings.contains { "\($0.key.rawValue) \($0.weeks)w" == name } }
        }
        for output in outputs {
            guard let reselection = output.discountReselection else { continue }
            let choices = reselection.choices.sorted { $0.key.rawValue < $1.key.rawValue }
                .map { "\($0.key.rawValue)=\($0.value.chosen) \($0.value.reason.rawValue)" }
            lines.append("reselection@\(output.dayIndex) (day \(reselection.dayIndex)): \(choices.joined(separator: ", "))")
        }
        let snapshot = result.snapshot
        let relabels = snapshot.relabels.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value.rawValue)" }
        lines.append("snapshot.relabels: \(relabels.isEmpty ? "-" : relabels.joined(separator: ", "))")
        lines.append(
            "snapshot.days: firstScored \(text(snapshot.firstScoredDay)), lastCalibration \(text(snapshot.lastCalibrationDay)), "
                + "lastLongTermEval \(text(snapshot.lastLongTermEvalDay)), lastBehaviorEvalWeek \(text(snapshot.lastBehaviorEvalWeek)), "
                + "hardwareChanges \(snapshot.hardwareChangeDays.map { $0.map(String.init).joined(separator: " ") } ?? "-")"
        )
        return lines
    }

    private static func text(_ value: Int?) -> String {
        value.map(String.init) ?? "-"
    }

    /// Ascending day indices as runs: `[3, 4, 5, 9]` → `3-5,9`.
    static func runs(_ days: [Int]) -> String {
        var parts: [String] = []
        var index = days.startIndex
        while index < days.endIndex {
            var end = index
            while end + 1 < days.endIndex, days[end + 1] == days[end] + 1 { end += 1 }
            parts.append(end == index ? "\(days[index])" : "\(days[index])-\(days[end])")
            index = end + 1
        }
        return parts.joined(separator: ",")
    }
}
