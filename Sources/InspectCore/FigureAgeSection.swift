import Foundation
import Ingestion
import Insights
import ModelEngine
import VitalsCore

/// Section 17, "The figure's daily age in shadow" (design note `docs/plans/2026-11-10-figure-daily-age-design.md`, rule A, adopted
/// by Roger on 10 November 2026 together with "a real-data check on Roger's own store before any UI", the note's question 10).
/// It replays a copied store through the shipped rule (`Insights.DailyFigureAge`, production parameters) over section 3's replay:
/// each row's output (`DailyFigureAge.Night(output:)`, the night's own labels as the engine had them, as the app's settlement and
/// the replay lab read them) becomes a morning, and the rule runs forward over the whole store. For the last 90 days it prints a
/// strip of the levels (one character a day), the count of each level, the change rate, the run lengths, how each level was decided
/// and why, and per day the score's parts (heart, sleep length, bedtime, steps) and the cycle adjustment, so a child's or an old
/// day can be traced to its night. Beside it, the levels the phone recorded at its own settlements (`FigureAgeShadow` events,
/// written by builds from 10 November 2026 on): where the replay differs, the data changed after that morning. It prints no
/// physiological value: dates, levels, ranks and parts in SDs of the person's own normal. Shadow only: nothing here reaches the app.
///
/// **Running it on Roger's store** (`docs/field-validation.md`, item 82; the store-copy procedure is `tools/README.md`, "Real-data check",
/// and item 0c):
/// 1. The iPhone on a cable to the Mac, unlocked, Developer Mode on; Longroad swiped out of the app switcher (so the copied `-wal`
///    matches the main file).
/// 2. `tools/pull-device-store.sh` (it copies the App Group's `VitalsStore/` and the settings plist into a new local directory and
///    prints it; `-d <device>` picks the iPhone, `-o <empty directory>` the target).
/// 3. `swift run -c release lr-inspect <the printed directory> > report.md`, then `sed -n '/^## 17\. /,$p' report.md` for this
///    section alone. A store whose engine never ran needs `--sex male|female --age <years>`.
/// 4. `rm -rf <the printed directory> report.md` afterwards: both hold health data. Nothing is uploaded, and nothing of it is
///    committed.
enum FigureAgeSection {

    static let title = "## 17. The figure's daily age in shadow (rule A)"

    /// The window printed day by day: the last 90 rows (one row a day; a gap between cycles is placeholder rows).
    static let windowDays = 90

    typealias Age = DailyFigureAge

    /// One row in the window: its day, the morning the rule read, its outcome (nil: no level) and the phone's record (nil: none).
    struct Day: Equatable {
        let row: Int
        let inputs: Age.Inputs?
        let outcome: Age.Outcome?
        let recorded: FigureAgeShadow?

        /// Whether the phone's record and the replay give the same level (nil without a record, and for a record the week strip
        /// wrote after the fact: it was decided from the stored outputs of a later moment, so it would agree with the replay by
        /// construction and say nothing about what the phone decided that morning).
        var agrees: Bool? {
            guard let recorded, !recorded.isBackfilled else { return nil }
            return recorded.level == outcome?.level
        }

        /// A record the week strip's backfill wrote (phase 2, `FigureAgeShadow.backfilled`).
        var isBackfilled: Bool { recorded?.isBackfilled == true }
    }

    struct Evaluation: Equatable {
        /// Rows in the store, and the outcomes of all of them (by row).
        let rowCount: Int
        let levelledRows: Int
        let wholeStore: [FigureAgeLevel: Int]
        /// The window, oldest first.
        let days: [Day]
        /// The phone's records over the whole store, and those whose cycle is not a row of the replay.
        let recordedCount: Int
        let recordedOutsideRows: Int

        var levelled: [Day] { days.filter { $0.outcome != nil } }

        func count(_ level: FigureAgeLevel) -> Int { days.filter { $0.outcome?.level == level }.count }

        /// Consecutive days both with a level, those whose level differs, and those that jump straight between child and old.
        var transitions: (pairs: Int, changes: Int, jumps: Int) {
            var pairs = 0
            var changes = 0
            var jumps = 0
            for (earlier, later) in zip(days, days.dropFirst()) {
                guard let a = earlier.outcome?.level, let b = later.outcome?.level else { continue }
                pairs += 1
                if a != b { changes += 1 }
                if Set([a, b]) == [.child, .old] { jumps += 1 }
            }
            return (pairs, changes, jumps)
        }

        /// The runs of one level over consecutive days with a level (a day without one ends a run), oldest first.
        var runs: [(level: FigureAgeLevel, first: Int, length: Int)] {
            var result: [(level: FigureAgeLevel, first: Int, length: Int)] = []
            var previous: Day?
            for day in days {
                guard let level = day.outcome?.level else {
                    previous = nil
                    continue
                }
                if let last = result.last, let previousLevel = previous?.outcome?.level, previousLevel == level,
                   last.first + last.length == day.row {
                    result[result.count - 1].length += 1
                } else {
                    result.append((level, day.row, 1))
                }
                previous = day
            }
            return result
        }
    }

    // MARK: - Evaluation

    /// The rule over every row of `outputs` (row t's output is `outputs[t]`), the last `windowDays` rows in detail, and the phone's
    /// records matched to rows by cycle.
    static func evaluate(rows: [FeatureRow], outputs: [DailyEngineOutput], recorded: [FigureAgeShadow]) -> Evaluation {
        let count: Int = min(rows.count, outputs.count)
        let nights: [Age.Night] = (0..<count).map { t in
            var night = Age.Night(output: outputs[t])
            night.day = t
            return night
        }
        let mornings: [Age.Morning] = Age.mornings(nights)
        let outcomes: [Age.Outcome] = Age.outcomes(mornings)
        let inputsByRow: [Int: Age.Inputs] = Dictionary(mornings.map { ($0.day, $0.inputs) }, uniquingKeysWith: { first, _ in first })
        let outcomeByRow: [Int: Age.Outcome] = Dictionary(outcomes.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        var rowOfCycle: [CycleID: Int] = [:]
        for t in 0..<count where rowOfCycle[rows[t].cycleID] == nil {
            rowOfCycle[rows[t].cycleID] = t
        }
        var recordByRow: [Int: FigureAgeShadow] = [:]
        var outside = 0
        for record in FigureAgeShadow.uniqueRecords(recorded) {
            if let t = rowOfCycle[record.cycleID] {
                if recordByRow[t] == nil { recordByRow[t] = record }
            } else {
                outside += 1
            }
        }
        var whole: [FigureAgeLevel: Int] = [:]
        for outcome in outcomes { whole[outcome.level, default: 0] += 1 }
        let window: Range<Int> = max(0, count - windowDays)..<count
        let days: [Day] = window.map { t in
            Day(row: t, inputs: inputsByRow[t], outcome: outcomeByRow[t], recorded: recordByRow[t])
        }
        return Evaluation(
            rowCount: count, levelledRows: outcomes.count, wholeStore: whole, days: days,
            recordedCount: FigureAgeShadow.uniqueRecords(recorded).count, recordedOutsideRows: outside
        )
    }

    // MARK: - Rendering

    static func render(_ analysis: InspectAnalysis) -> String {
        render(rows: analysis.rows, outputs: analysis.outputs, recorded: analysis.dataset.figureAgeShadows)
    }

    /// The section for section 3's rows and replay (`outputs` nil: no replay).
    static func render(rows: [FeatureRow], outputs: [DailyEngineOutput]?, recorded: [FigureAgeShadow]) -> String {
        var lines: [String] = introLines
        guard !rows.isEmpty else {
            lines.append("No nights in the store.")
            return lines.joined(separator: "\n")
        }
        guard let outputs else {
            lines.append("Skipped: no profile, so no replay (as in section 3), and the rule reads the engine's outputs. Give `--sex` and `--age`.")
            return lines.joined(separator: "\n")
        }
        let evaluation = evaluate(rows: rows, outputs: outputs, recorded: recorded)
        return (lines + bodyLines(evaluation, rows: rows)).joined(separator: "\n")
    }

    static var introLines: [String] {
        let what: String = "Shadow only (`DailyFigureAge` \(Age.version); design note `docs/plans/2026-11-10-figure-daily-age-design.md`, "
            + "rule A, adopted on 10 November 2026): each morning's level from last night's heart (0.45), last night's sleep (0.35) "
            + "and yesterday's steps (0.20), each against your own normal, ranked among your own scored days of the previous 56 "
            + "(at least 21; a fixed cut before): the best quarter a child's day, the hardest quarter an old-timer's day, the rest a "
            + "grown-up's day. An acute yellow night or a red night in the last seven, or \"feeling unwell\", make the day old; travel "
            + "makes it a grown-up's day. Replayed over section 3's rows. "
        let read: String = "How to read it: nothing here is shown in the app yet. The parts are the score's weighted pieces in SDs of "
            + "your own normal (positive is a better day than usual); the rank is today's place among your own days. Roger's check "
            + "(question 10 of the note): do the child's and old days feel right, and does the level change about as often as it "
            + "should (about half the mornings in the lab)?"
        return [title, "", what + read, ""]
    }

    static func bodyLines(_ evaluation: Evaluation, rows: [FeatureRow]) -> [String] {
        var lines: [String] = []
        guard let firstDay = evaluation.days.first, let lastDay = evaluation.days.last else {
            lines.append("No rows replayed.")
            return lines
        }
        let span: String = "\(night(firstDay.row, in: rows)) to \(night(lastDay.row, in: rows))"
        lines.append(
            "The last \(evaluation.days.count) days, \(span), oldest first, a space every seven days: C child, M grown-up (middle), "
                + "O old-timer, - no level (no night or sleep reading). Below it the phone's own records: = the same level, x a "
                + "different one, b written later for the week strip (not compared), . none."
        )
        lines.append("")
        lines.append("```")
        lines.append(strip(evaluation.days) { day in levelCharacter(day.outcome?.level) })
        lines.append(strip(evaluation.days) { day in
            switch day.agrees {
            case .some(true): "="
            case .some(false): "x"
            case .none: day.isBackfilled ? "b" : "."
            }
        })
        lines.append("```")
        lines.append("")
        lines.append(contentsOf: summaryLines(evaluation, rows: rows))
        lines.append("")
        lines.append(dayTable(evaluation, rows: rows).render())
        return lines
    }

    /// One character a day, a space after every seventh.
    static func strip(_ days: [Day], _ character: (Day) -> String) -> String {
        var text = ""
        for (index, day) in days.enumerated() {
            if index > 0, index % 7 == 0 { text += " " }
            text += character(day)
        }
        return text
    }

    static func levelCharacter(_ level: FigureAgeLevel?) -> String {
        switch level {
        case .child: "C"
        case .middle: "M"
        case .old: "O"
        case nil: "-"
        }
    }

    static func summaryLines(_ evaluation: Evaluation, rows: [FeatureRow]) -> [String] {
        var lines: [String] = []
        let levelled: Int = evaluation.levelled.count
        let none: Int = evaluation.days.count - levelled
        let counts: String = FigureAgeLevel.allCases.map { level in
            "\(levelName(level)) \(evaluation.count(level)) (\(share(evaluation.count(level), of: levelled)))"
        }.joined(separator: ", ")
        lines.append("- Levels: " + counts + " of \(levelled) days with a level; \(none) without one.")
        let moves = evaluation.transitions
        lines.append(
            "- Change rate: the level changed on \(moves.changes) of \(moves.pairs) consecutive days with a level "
                + "(\(share(moves.changes, of: moves.pairs))); \(moves.jumps) went straight between child and old-timer. "
                + "The lab's synthetic people: 53%, 8% straight jumps (replay section 43)."
        )
        lines.append("- Runs: " + runsText(evaluation.runs, rows: rows) + ".")
        lines.append("- How each level was decided: " + basisText(evaluation.levelled) + ".")
        lines.append("- Why: " + reasonsText(evaluation.levelled) + ".")
        let whole: String = FigureAgeLevel.allCases.map { level in
            "\(levelName(level)) \(share(evaluation.wholeStore[level] ?? 0, of: evaluation.levelledRows))"
        }.joined(separator: ", ")
        lines.append(
            "- The whole store: \(evaluation.levelledRows) of \(evaluation.rowCount) rows with a level: " + whole
                + " (the first 21 scored days use the fixed cut)."
        )
        lines.append("- " + phoneText(evaluation))
        return lines
    }

    static func runsText(_ runs: [(level: FigureAgeLevel, first: Int, length: Int)], rows: [FeatureRow]) -> String {
        guard !runs.isEmpty else { return "none" }
        let lengths: [Int] = runs.map(\.length).sorted()
        let median: Int = lengths[lengths.count / 2]
        let mean: Double = Double(lengths.reduce(0, +)) / Double(lengths.count)
        let longest = runs.enumerated().max { ($0.element.length, -$0.offset) < ($1.element.length, -$1.offset) }?.element ?? runs[0]
        let ones: Int = lengths.filter { $0 == 1 }.count
        let twos: Int = lengths.filter { $0 == 2 }.count
        let more: Int = lengths.filter { $0 >= 3 }.count
        let last: Int = longest.first + longest.length - 1
        return "\(runs.count) runs of one level (a day without a level ends a run): median \(median), mean "
            + "\(InspectFormat.number(mean, 1)), longest \(longest.length) (\(levelName(longest.level)), "
            + "\(night(longest.first, in: rows)) to \(night(last, in: rows))); one day \(ones), two days \(twos), three or more \(more)"
    }

    static func basisText(_ days: [Day]) -> String {
        let outcomes: [Age.Outcome] = days.compactMap(\.outcome)
        let history: Int = outcomes.filter { $0.basis == .history }.count
        let fallback: Int = outcomes.filter { $0.basis == .fallback }.count
        let overrides: [Age.Reason: Int] = outcomes.filter { $0.basis == .override }.reduce(into: [:]) { $0[$1.reason, default: 0] += 1 }
        let overrideText: String = [Age.Reason.strain, .unwell, .travel].map { reason in
            "\(reasonName(reason)) \(overrides[reason] ?? 0)"
        }.joined(separator: ", ")
        return "ranked among your own days \(history), the fixed cut \(fallback) (fewer than 21 days of history), an override "
            + "\(overrides.values.reduce(0, +)) (\(overrideText))"
    }

    static func reasonsText(_ days: [Day]) -> String {
        let outcomes: [Age.Outcome] = days.compactMap(\.outcome)
        return [FigureAgeLevel.child, .old].map { level in
            let ofLevel: [Age.Outcome] = outcomes.filter { $0.level == level }
            let counts: [Age.Reason: Int] = ofLevel.reduce(into: [:]) { $0[$1.reason, default: 0] += 1 }
            let parts: [String] = Age.Reason.allCases.compactMap { reason in counts[reason].map { "\(reasonName(reason)) \($0)" } }
            return "\(levelName(level))'s days " + (parts.isEmpty ? "none" : parts.joined(separator: ", "))
        }.joined(separator: "; ")
    }

    static func phoneText(_ evaluation: Evaluation) -> String {
        let inWindow: [Day] = evaluation.days.filter { $0.recorded != nil }
        guard evaluation.recordedCount > 0 else {
            return "The phone's records: none yet (a build from 10 November 2026 on records each morning's level at its first "
                + "settlement with a level; days before the build have none, and the replay above covers them)."
        }
        let agree: Int = inWindow.filter { $0.agrees == true }.count
        let compared: Int = inWindow.filter { $0.agrees != nil }.count
        let backfilled: Int = inWindow.count - compared
        let outside: String = evaluation.recordedOutsideRows > 0
            ? "; \(evaluation.recordedOutsideRows) for cycles that are not rows of this replay" : ""
        let later: String = backfilled > 0
            ? " (\(backfilled) of them written later for the week strip, b, left out of the comparison: decided from a later "
                + "moment's outputs, they would agree by construction)" : ""
        return "The phone's records: \(evaluation.recordedCount) in the store, \(inWindow.count) in this window\(later); the replay agrees on "
            + "\(agree) and differs on \(compared - agree)\(outside). A difference means the data changed after that morning "
            + "(late Watch data, a correction, an engine upgrade): the record keeps what the phone decided then."
    }

    static func dayTable(_ evaluation: Evaluation, rows: [FeatureRow]) -> MarkdownTable {
        var table = MarkdownTable([
            "Date", "Row", "Level", "How", "Why", "Score", "Rank", "Heart", "Sleep length", "Bedtime", "Steps", "Luteal adj.",
            "Labels", "Phone",
        ])
        for day in evaluation.days {
            table.append(cells(day, rows: rows))
        }
        return table
    }

    /// The labels that change how a day is read: TRAINING, LUTEAL, TRAVEL, FEELING_UNWELL, TRANSIENT_IMMUNE; and the acute flags.
    static let shownLabels: [ContextLabel] = [.training, .luteal, .travel, .feelingUnwell, .transientImmune]

    static func cells(_ day: Day, rows: [FeatureRow]) -> [String] {
        let date: String = night(day.row, in: rows)
        var labels: [String] = shownLabels.filter { day.inputs?.labels.contains($0) == true }.map(\.rawValue)
        if day.inputs?.acuteIsYellow == true { labels.append("acute yellow") }
        if day.inputs?.recentRed == true { labels.append("red in 7 nights") }
        let labelText: String = labels.isEmpty ? "—" : labels.joined(separator: ", ")
        let phone: String
        if let recorded = day.recorded {
            if day.isBackfilled {
                phone = "\(levelName(recorded.level)) (backfilled)"
            } else {
                phone = day.agrees == true ? "same" : "\(levelName(recorded.level)) (differs)"
            }
        } else {
            phone = "—"
        }
        guard let outcome = day.outcome else {
            return [date, String(day.row), "no level", "—", "—", "—", "—", "—", "—", "—", "—", "—", labelText, phone]
        }
        let how: String
        switch outcome.basis {
        case .history: how = "rank (\(outcome.historyCount) days)"
        case .fallback: how = "fixed cut (\(outcome.historyCount) days)"
        case .override: how = "override"
        }
        let score = outcome.score
        return [
            date, String(day.row), levelName(outcome.level), how, reasonName(outcome.reason), part(score.value),
            outcome.percentile.map { InspectFormat.percent($0) } ?? "—", part(score.night), part(score.sleepLength), part(score.bedtime),
            part(score.movement), outcome.cycleShift.map { InspectFormat.signed($0, 2) } ?? "—", labelText, phone,
        ]
    }

    static func part(_ value: Double?) -> String {
        value.map { InspectFormat.signed($0, 2) } ?? "—"
    }

    static func share(_ count: Int, of total: Int) -> String {
        total > 0 ? InspectFormat.percent(Double(count) / Double(total)) : "—"
    }

    static func levelName(_ level: FigureAgeLevel) -> String {
        switch level {
        case .child: "child"
        case .middle: "grown-up"
        case .old: "old-timer"
        }
    }

    static func reasonName(_ reason: Age.Reason) -> String {
        switch reason {
        case .nightHeart: "night heart"
        case .sleepLength: "sleep length"
        case .lateBedtime: "late bedtime"
        case .movement: "steps"
        case .usual: "usual"
        case .strain: "strain"
        case .unwell: "feeling unwell"
        case .travel: "travel"
        }
    }

    /// The night of row `row` as section 3 dates it (`LevelShiftShadowSection.night`).
    static func night(_ row: Int, in rows: [FeatureRow]) -> String {
        LevelShiftShadowSection.night(row, in: rows)
    }
}
