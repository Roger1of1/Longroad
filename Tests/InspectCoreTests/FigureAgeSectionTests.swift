import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// Section 17 (`FigureAgeSection`): the figure's daily age replayed over section 3's rows and outputs, the last 90 days as a strip,
/// counts, changes, runs, how and why, the parts per day, and the phone's records beside them. Synthetic rows and outputs only (no
/// one's real values). Night d starts at 23:00 UTC on 2026-01-01 + d days (section 3 dates it 2026-01-01 + d).
@Suite("Inspect report section 17: the figure's daily age in shadow")
struct FigureAgeSectionTests {

    typealias Section = FigureAgeSection

    private static let origin = Date(timeIntervalSince1970: 1_767_225_600)

    private static func row(_ d: Int) -> FeatureRow {
        let start = origin.addingTimeInterval(Double(d) * 86_400 + 23 * 3_600)
        return FeatureRow(
            cycleID: CycleID("c\(d)"), cycleStart: start, timezoneOffset: 0, labels: [], lnRMSSD: 4, sleepRHR: 55, spo2: 96,
            skinTemp: 33.5, isCalibrating: false, isScored: true, totalSleepTime: 7 * 3_600, remTime: 5_400, slowWaveTime: 4_800,
            respiratoryRate: 14.5, sleepOnset: start, sleepEnd: start.addingTimeInterval(8 * 3_600), strain: 10, steps: 8_000,
            walkingSpeed: 1.2, vo2Max: nil, standHours: 10, hardwareChanged: false, lnSDNN: nil
        )
    }

    /// Row d's output: a sleeping heart rate z that cycles through a spread, none on every 17th night, TRAVEL on night 100.
    private static func output(_ d: Int) -> DailyEngineOutput {
        var baseline: [AcuteChannel: Double] = [:]
        if d % 17 != 5 { baseline[.sleepRHR] = Double((d * 7) % 13 - 6) / 4 }
        return DailyEngineOutput(
            cycleID: CycleID("c\(d)"), dayIndex: d,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
            labels: d == 100 ? [.travel] : [], features: [:], baselineZ: baseline, acute: .none, acuteIsYellow: false,
            cusumStatistic: 0, cusumIsRed: d == 110, band: .within, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    private static func shadow(_ d: Int, level: FigureAgeLevel) -> FigureAgeShadow {
        FigureAgeShadow(
            engineVersion: ModelEngine.version, cycleID: CycleID("c\(d)"), day: LocalDay(year: 2026, month: 4, day: 1), dayIndex: d,
            recordedAt: origin.addingTimeInterval(Double(d + 1) * 86_400 + 8 * 3_600), settlementKind: .final, level: level,
            basis: .history, reason: .usual, score: 0, night: 0, sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil,
            percentile: 0.5, historyDays: 40
        )
    }

    static let rows: [FeatureRow] = (0..<130).map(row)
    static let outputs: [DailyEngineOutput] = (0..<130).map(output)

    @Test("The evaluation: the rule over every row, the last 90 in detail, the phone's records matched by cycle")
    func evaluation() throws {
        let replayed = DailyFigureAge.outcomes(DailyFigureAge.mornings(Self.outputs.map(DailyFigureAge.Night.init(output:))))
        let level80 = try #require(replayed.first { $0.day == 80 }?.level)
        let other: FigureAgeLevel = level80 == .old ? .child : .old
        let evaluation = Section.evaluate(
            rows: Self.rows, outputs: Self.outputs,
            recorded: [Self.shadow(80, level: level80), Self.shadow(81, level: other), Self.shadow(500, level: .old)]
        )
        #expect(evaluation.rowCount == 130 && evaluation.days.map(\.row) == Array(40..<130))
        #expect(evaluation.levelledRows == replayed.count)
        #expect(evaluation.days.compactMap(\.outcome) == replayed.filter { $0.day >= 40 })
        // Night 22 (d % 17 == 5) of every 17 has no reading: no level.
        #expect(evaluation.days.first { $0.row == 56 }?.outcome == nil)
        #expect(evaluation.days.first { $0.row == 100 }?.outcome?.reason == .travel)
        #expect(evaluation.days.first { $0.row == 112 }?.outcome?.reason == .strain)
        #expect(evaluation.days.first { $0.row == 80 }?.agrees == true)
        let row81 = try #require(evaluation.days.first { $0.row == 81 })
        #expect(row81.agrees == (row81.outcome?.level == other))
        #expect(evaluation.recordedCount == 3 && evaluation.recordedOutsideRows == 1)
        let levelled = evaluation.levelled.count
        #expect(FigureAgeLevel.allCases.map(evaluation.count).reduce(0, +) == levelled)
        #expect(evaluation.runs.map(\.length).reduce(0, +) == levelled)
        let moves = evaluation.transitions
        #expect(moves.changes <= moves.pairs && moves.jumps <= moves.changes && moves.pairs < levelled)
        #expect(Set(evaluation.days.compactMap(\.outcome?.level)) == Set(FigureAgeLevel.allCases))
    }

    @Test("A record the week strip wrote later is shown as b and left out of the comparison")
    func backfilledLeftOut() throws {
        let replayed = DailyFigureAge.outcomes(DailyFigureAge.mornings(Self.outputs.map(DailyFigureAge.Night.init(output:))))
        let level91 = try #require(replayed.first { $0.day == 91 }?.level)
        let other: FigureAgeLevel = level91 == .old ? .child : .old
        let plain = Self.shadow(91, level: other)
        let filled = FigureAgeShadow(
            engineVersion: plain.engineVersion, cycleID: plain.cycleID, day: plain.day, dayIndex: plain.dayIndex,
            recordedAt: plain.recordedAt, settlementKind: plain.settlementKind, level: other, basis: plain.basis, reason: plain.reason,
            score: plain.score, night: plain.night, sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil,
            percentile: plain.percentile, historyDays: plain.historyDays, backfilled: true
        )
        let evaluation = Section.evaluate(rows: Self.rows, outputs: Self.outputs, recorded: [filled])
        let day = try #require(evaluation.days.first { $0.row == 91 })
        #expect(day.isBackfilled && day.agrees == nil)
        let text = Section.render(rows: Self.rows, outputs: Self.outputs, recorded: [filled])
        #expect(text.contains("1 of them written later for the week strip, b, left out of the comparison"))
        #expect(text.contains("the replay agrees on 0 and differs on 0"))
        #expect(text.contains("(backfilled) |"))
    }

    @Test("The rendering: the strip one character a day, the summary lines, a table row per day; deterministic")
    func rendering() throws {
        let recorded = [Self.shadow(129, level: .old)]
        let text = Section.render(rows: Self.rows, outputs: Self.outputs, recorded: recorded)
        #expect(text.hasPrefix(Section.title + "\n"))
        #expect(text.contains("`DailyFigureAge` 1.0.0"))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let fence = try #require(lines.firstIndex(of: "```"))
        let strip = lines[fence + 1]
        let phone = lines[fence + 2]
        #expect(strip.replacingOccurrences(of: " ", with: "").count == 90 && strip.filter { $0 == " " }.count == 12)
        #expect(strip.allSatisfy { "CMO- ".contains($0) })
        #expect(phone.replacingOccurrences(of: " ", with: "").filter { $0 != "." }.count == 1)
        #expect(lines[fence + 3] == "```")
        for start in ["- Levels: child ", "- Change rate: the level changed on ", "- Runs: ", "- How each level was decided: ",
                      "- Why: child's days ", "- The whole store: ", "- The phone's records: 1 in the store, 1 in this window"] {
            #expect(lines.contains { $0.hasPrefix(start) }, "missing \(start)")
        }
        #expect(text.contains("| Date | Row | Level | How | Why | Score | Rank | Heart | Sleep length | Bedtime | Steps | Luteal adj. | Labels | Phone |"))
        #expect(text.contains("| 2026-04-11 | 100 | grown-up | override | travel |"))
        #expect(text.contains("| 2026-02-26 | 56 | no level |"))
        #expect(lines.filter { $0.hasPrefix("| 2026-") }.count == 90)
        #expect(text == Section.render(rows: Self.rows, outputs: Self.outputs, recorded: recorded))
        // No value but levels, ranks and parts: no heart rate, HRV or sleep figure appears.
        #expect(!text.contains("bpm") && !text.contains(" ms"))
    }

    @Test("An empty store, a store without a replay and a store without records say so")
    func edgeCases() {
        #expect(Section.render(rows: [], outputs: nil, recorded: []).hasSuffix("No nights in the store."))
        #expect(Section.render(rows: Self.rows, outputs: nil, recorded: []).hasSuffix("Give `--sex` and `--age`."))
        let short = Section.render(rows: Array(Self.rows.prefix(10)), outputs: Array(Self.outputs.prefix(10)), recorded: [])
        #expect(short.contains("The last 10 days, 2026-01-01 to 2026-01-10"))
        #expect(short.contains("- The phone's records: none yet"))
        #expect(InspectReport.sectionTitles.last == String(Section.title.dropFirst(3)))
    }
}
