import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// Section 15, "Cycle temperature shift in shadow (CY-1)": the per-cycle table against production's calendar labels and the
/// anchored rule, the disagreement and flipped-label lines, the amplitude and its state, the counterfactual replay, and the
/// sections' order. Four 28-night cycles from 2026-01-01 (UTC): +0.4 °C and +1 bpm from cycle day 16; production's LUTEAL labels
/// follow the legacy calendar (from cycle day 15).
@Suite("Inspect report section 15: cycle temperature shift in shadow (CY-1)")
struct CycleTemperatureShadowSectionTests {

    typealias Shadow = TemperatureOvulationShadow

    private static let origin = Date(timeIntervalSince1970: 1_767_225_600)
    private static let jitter: [Double] = [0, 0.03, -0.02, 0.01, -0.04, 0.02, -0.01]

    private static func day(_ d: Int) -> Date { origin.addingTimeInterval(Double(d) * 86_400) }

    private static let starts = [0, 28, 56, 84, 112].map(day)
    private static let model = CycleModel(periodStarts: starts, fallbackCycleLengthDays: 28)

    /// 113 nights (the fourth cycle's next start is the last), scored, with the legacy calendar's LUTEAL labels.
    private static func rows() -> [FeatureRow] {
        let anchor = model.legacyAnchor
        return (0...112).map { d in
            let cycleDay = d % 28
            let high = cycleDay >= 15
            let start = day(d).addingTimeInterval(23 * 3600)
            let labels: Set<ContextLabel> = anchor.isLuteal(at: day(d)) ? [.luteal] : []
            return FeatureRow(
                cycleID: CycleID("c\(d)"), cycleStart: start, timezoneOffset: 0, labels: labels,
                lnRMSSD: 4.0, sleepRHR: 55 + (high ? 1 : 0), spo2: 96, skinTemp: 33.0 + jitter[cycleDay % 7] + (high ? 0.4 : 0),
                isCalibrating: false, isScored: true, totalSleepTime: 7 * 3600, remTime: 5400, slowWaveTime: 4800,
                respiratoryRate: 14.5, sleepOnset: start, sleepEnd: start.addingTimeInterval(8 * 3600), strain: 10, steps: 8000,
                walkingSpeed: 1.2, vo2Max: nil, standHours: 10
            )
        }
    }

    @Test("Not applicable, and no completed cycle: the section says so")
    func notApplicable() {
        let text = CycleTemperatureShadowSection.render(shadow: nil, rows: [])
        #expect(text.hasPrefix(CycleTemperatureShadowSection.title + "\n"))
        #expect(text.contains("`cy1-temperature-ovulation-shadow 1.0.0`"))
        #expect(text.contains("Not applicable: the profile is not a woman with a recorded cycle"))
        let empty = CycleTemperatureShadowSection.render(shadow: Shadow.analyze(rows: Self.rows(), cycle: CycleModel(
            periodStarts: [Self.day(0)], fallbackCycleLengthDays: 28
        )), rows: Self.rows())
        #expect(empty.contains("No completed cycle yet"))
        #expect(!empty.contains("| # |"))
        #expect(InspectReport.sectionTitles.contains(String(CycleTemperatureShadowSection.title.dropFirst(3))))
        #expect(InspectReport.sectionTitles.contains(String(AppleNightShadowSection.title.dropFirst(3))))
    }

    @Test("Per cycle: the shift on cycle day 16, a night after production's LUTEAL, level with the anchored rule once it has three cycles")
    func perCycleTable() {
        let rows = Self.rows()
        let text = CycleTemperatureShadowSection.render(shadow: Shadow.analyze(rows: rows, cycle: Self.model), rows: rows)
        #expect(text.contains(
            "Completed cycles 4: shift found 4, no shift 0, not judged 0. The fever guard rejected 0 steps in 0 cycles; 0 steps had "
                + "too little RHR for it. A cycle without a shift keeps its calendar labels."
        ))
        #expect(text.contains(
            "| # | Starts | Nights (expected) | Window | Temperature nights | Shift (confirmed) | Step °C | Production LUTEAL from | Δ | "
                + "Anchored from | Δ | LUTEAL − / + (production) | Guard bpm | RHR amplitude bpm |"
        ))
        #expect(text.contains("| 1 | 2026-01-01 | 28 (28) | 8–25 | 28 of 28 | 16 (18) | +0.41 | 15 | +1 | — | — | −1 / +0 | 2.73 | +1.0 |"))
        #expect(text.contains("| 4 | 2026-03-26 | 28 (28) | 8–25 | 28 of 28 | 16 (18) | +0.41 | 15 | +1 | 16 | 0 | −1 / +0 | 2.73 | +1.0 |"))
        #expect(text.contains(
            "- Shift night minus production's first LUTEAL night: median +1.0 nights, range +1 … +1 (4 cycles); 3 nights or more apart in 0."
        ))
        #expect(text.contains(
            "- Shift night minus the anchored rule's first luteal night: median 0.0 nights, range 0 … 0 (1 cycle); 3 nights or more "
                + "apart in 0."
        ))
        #expect(text.contains(
            "- LUTEAL on the scored nights of 4 cycles with a shift, production: calendar 56, temperature 52; 4 would lose it and 0 "
                + "gain it (4 flipped)."
        ))
        #expect(text.contains(
            "- LUTEAL on the scored nights of 1 cycle with a shift, against the anchored rule where it has a window: calendar 13, "
                + "temperature 13; 0 would lose it and 0 gain it (0 flipped)."
        ))
        #expect(text.contains("  (112 scored nights in these cycles.)"))
        #expect(text.contains(
            "- High phase, shift night to the next period: median 13.0 nights, range 13–13; the step is known a median of 2.0 nights "
                + "after its first night (labels before that would come from a replay)."
        ))
        #expect(text.contains(
            "- Cycle RHR amplitude (sleeping RHR of the last 5 nights before the next period minus cycle days 3–7, each cycle centred "
                + "on its median): +1.0 bpm over 4 cycles (the most recent up to 6); the most recent 3: +1.0 bpm. State: an offset "
                + "would apply (the most recent 3 cycles at 1.0 bpm or more)."
        ))
        #expect(text.contains("- By days since the period started (cycle days, bpm against each cycle's median): 1–4 0.0, 5–8 0.0,"))
    }

    @Test("A fever over the shift in one cycle: that cycle has no shift, the guard's rejection is counted, its labels stay")
    func feverCycle() {
        var rows = Self.rows()
        // Cycle 2 starts on night 28; its shift night would be 43. A fever there: +0.6 °C and +6 bpm on nights 43–46.
        for index in 43...46 {
            let row = rows[index]
            rows[index] = FeatureRow(
                cycleID: row.cycleID, cycleStart: row.cycleStart, timezoneOffset: 0, labels: row.labels, lnRMSSD: row.lnRMSSD,
                sleepRHR: row.sleepRHR.map { $0 + 6 }, spo2: row.spo2, skinTemp: row.skinTemp.map { $0 + 0.6 }, isCalibrating: false,
                isScored: true, totalSleepTime: row.totalSleepTime, remTime: row.remTime, slowWaveTime: row.slowWaveTime,
                respiratoryRate: row.respiratoryRate, sleepOnset: row.sleepOnset, sleepEnd: row.sleepEnd, strain: row.strain,
                steps: row.steps, walkingSpeed: row.walkingSpeed, vo2Max: row.vo2Max, standHours: row.standHours
            )
        }
        let shadow = Shadow.analyze(rows: rows, cycle: Self.model)
        let text = CycleTemperatureShadowSection.render(shadow: shadow, rows: rows)
        #expect(text.contains("Completed cycles 4: shift found 3, no shift 1, not judged 0. The fever guard rejected 1 step in 1 cycle;"))
        #expect(text.contains("| 2 | 2026-01-29 | 28 (28) | 8–25 | 28 of 28 | none | — | 15 | — | — | — | — | 2.73 |"))
        let relabelled = CycleTemperatureShadowSection.relabelled(rows, shadow: shadow)
        #expect((28..<56).allSatisfy { relabelled[$0] == rows[$0] })
    }

    @Test("The counterfactual: a second replay with the temperature-anchored labels, its counts; skipped without a replay")
    func counterfactual() throws {
        #expect(CycleTemperatureShadowSection.counterfactualLines(nil) == "- Counterfactual: skipped (no profile or no rows, as in section 3).")
        let rows = Self.rows()
        let shadow = Shadow.analyze(rows: rows, cycle: Self.model)
        let shadowRows = CycleTemperatureShadowSection.relabelled(rows, shadow: shadow)
        let profile = UserProfile(sex: .female, ageYears: 32, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        let production = EngineRunner.replay(
            rows: rows, profile: profile, seed: 7, calibrationSimulations: 200, anchor: Self.model.legacyAnchor
        ).outputs
        let replayed = EngineRunner.replay(
            rows: shadowRows, profile: profile, seed: 7, calibrationSimulations: 200, anchor: Self.model.legacyAnchor
        ).outputs
        let counterfactual = CycleTemperatureShadowSection.counterfactual(
            rows: rows, production: production, shadowRows: shadowRows, shadow: replayed
        )
        // One night per cycle (cycle day 15) loses LUTEAL.
        #expect(counterfactual.tiers.changedRows == 4)
        #expect(counterfactual.tiers.days == rows.count)
        #expect(counterfactual.productionRedDays == production.filter(\.cusumIsRed).count)
        #expect(counterfactual.shadowRedDays == replayed.filter(\.cusumIsRed).count)
        let line = CycleTemperatureShadowSection.counterfactualLines(counterfactual)
        #expect(line.hasPrefix("- Counterfactual: section 3's replay against a second full replay with the temperature-anchored LUTEAL"))
        #expect(line.contains("4 rows relabelled; \(counterfactual.tiers.changedDays) of 113 days change tier"))
        let unchanged = CycleTemperatureShadowSection.counterfactual(rows: rows, production: production, shadowRows: rows, shadow: production)
        #expect(CycleTemperatureShadowSection.counterfactualLines(unchanged) == "- Counterfactual: no label would move, so no second replay.")
    }
}
