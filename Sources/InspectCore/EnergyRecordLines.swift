import Foundation
import Insights

/// Section 6d, LP2 part: coverage of the typed energy record (31 October 2026; LP6 protocol section 11, LP2 items 1 and 3): how
/// many check-ins carry their questions (id and version), the surface they were answered on, the exposure (the sky and spirit Home
/// showed when the check-in opened), the context (research EV-2: steps and a recent workout), and labels that link back to their
/// check-in. Counts only: no answer is compared with what was shown (that is the trial's locked exposure analysis).
enum EnergyRecordLines {

    /// Counts over the stored check-ins (pure; `lines` formats it).
    struct Summary: Equatable {
        var checkIns = 0
        var withEnergy = 0
        var feelQuestionRecorded = 0
        var energyQuestionRecorded = 0
        /// "<id> v<version>" → check-ins asked it (energy question).
        var energyQuestions: [String: Int] = [:]
        /// Surface → energy answers.
        var surfaces: [CheckInEntry: Int] = [:]
        /// Energy answers with an exposure.
        var exposed = 0
        var skies: [CheckInExposure.Sky?: Int] = [:]
        var spirits: [CheckInExposure.Spirit?: Int] = [:]
        /// Exposures taken from a drawn snapshot (else the line-art picture).
        var fromSnapshot = 0
        /// Seconds from the check-in's opening to the answer, over exposed energy answers, ascending.
        var openToAnswer: [TimeInterval] = []
        /// Energy answers with a context (research EV-2), with the steps read, with the workouts read, and with a workout ended
        /// in the 90 minutes before.
        var withContext = 0
        var stepsRead = 0
        var workoutsRead = 0
        var afterWorkout = 0
    }

    static func summary(_ checkIns: [FeelCheckIn]) -> Summary {
        var summary = Summary()
        for checkIn in checkIns {
            summary.checkIns += 1
            if checkIn.feelQuestion != nil { summary.feelQuestionRecorded += 1 }
            if let question = checkIn.energyQuestion {
                summary.energyQuestionRecorded += 1
                summary.energyQuestions["\(question.id) v\(question.version)", default: 0] += 1
            }
            guard checkIn.energy != nil else { continue }
            summary.withEnergy += 1
            summary.surfaces[checkIn.entry, default: 0] += 1
            if let context = checkIn.context {
                summary.withContext += 1
                if context.stepsBefore != nil { summary.stepsRead += 1 }
                if context.workoutsRead { summary.workoutsRead += 1 }
                if context.minutesSinceWorkoutEnd != nil { summary.afterWorkout += 1 }
            }
            guard let exposure = checkIn.exposure else { continue }
            summary.exposed += 1
            summary.skies[exposure.sky, default: 0] += 1
            summary.spirits[exposure.spirit, default: 0] += 1
            if exposure.snapshotGeneratedAt != nil { summary.fromSnapshot += 1 }
            summary.openToAnswer.append(checkIn.recordedAt.timeIntervalSince(exposure.shownAt))
        }
        summary.openToAnswer.sort()
        return summary
    }

    static func lines(_ dataset: InspectDataset) -> [String] {
        var lines = ["#### LP2: the typed energy record (question, surface, exposure)", ""]
        let summary = summary(dataset.feelCheckIns)
        guard summary.checkIns > 0 else { return lines + ["No check-ins in the store yet."] }
        lines.append(
            "Check-ins \(summary.checkIns), \(summary.withEnergy) with an energy answer. Questions recorded: feel "
                + "\(summary.feelQuestionRecorded), energy \(summary.energyQuestionRecorded)"
                + (summary.energyQuestions.isEmpty ? "" : " (" + Self.counts(summary.energyQuestions) + ")")
                + "; the rest were stored before 31 October 2026 (not recorded, asked version 1)."
        )
        guard summary.withEnergy > 0 else { return lines }
        let surfaces = CheckInEntry.allCases.map { "\($0.rawValue) \(summary.surfaces[$0] ?? 0)" }
        lines.append("Energy answers by surface: " + surfaces.joined(separator: ", ") + ".")
        lines.append("Exposure recorded for \(summary.exposed) of \(summary.withEnergy) energy answers (earlier ones: not recorded).")
        if summary.exposed > 0 {
            let skyOrder: [CheckInExposure.Sky?] = CheckInExposure.Sky.allCases.map { $0 } + [nil]
            let skies: [String] = skyOrder.map { sky in "\(sky?.rawValue ?? "blank") \(summary.skies[sky] ?? 0)" }
            let spirits = CheckInExposure.Spirit.allCases.map { "\($0.rawValue) \(summary.spirits[$0] ?? 0)" }
                + ((summary.spirits[nil] ?? 0) > 0 ? ["unknown vector \(summary.spirits[nil] ?? 0)"] : [])
            lines.append("Sky shown: " + skies.joined(separator: ", ") + ". Spirit worn: " + spirits.joined(separator: ", ") + ".")
            let median: TimeInterval = summary.openToAnswer[summary.openToAnswer.count / 2]
            let longest: TimeInterval = summary.openToAnswer.last ?? median
            lines.append(
                "From a drawn snapshot \(summary.fromSnapshot), line art \(summary.exposed - summary.fromSnapshot); opening to answer: "
                    + "median \(InspectFormat.number(median, 0)) s, longest \(InspectFormat.number(longest, 0)) s."
            )
        }
        lines.append(
            "Context recorded for \(summary.withContext) of \(summary.withEnergy) energy answers (research EV-2; earlier ones: not "
                + "recorded): steps read \(summary.stepsRead), workouts read \(summary.workoutsRead), a workout ended in the 90 minutes "
                + "before \(summary.afterWorkout)."
        )
        lines.append(
            "Check-in labels linked to their check-in: \(dataset.linkedCheckInLabelCount) of \(dataset.forecastCheckInLabelCount)."
        )
        return lines
    }

    /// "a 3, b 1", by key.
    private static func counts(_ values: [String: Int]) -> String {
        values.sorted { $0.key < $1.key }.map { "\($0.key) ×\($0.value)" }.joined(separator: ", ")
    }
}
