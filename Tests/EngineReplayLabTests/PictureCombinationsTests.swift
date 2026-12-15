import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// The picture-combinations preregistration's instruments (a DRAFT, `docs/plans/2026-11-10-picture-combinations-
/// preregistration.md`): the downhill candidates, the statistics, the objectives and tie rules, and the report writer. Hand-made
/// mornings and traces only: no candidate runs over the replay populations before Roger approves the draft.
@Suite("Picture combinations: the downhill, the age's variants, the yardstick and the writer (hand-made traces)")
struct PictureCombinationsTests {

    typealias Candidate = DownhillCandidate

    /// A morning with a tier; Go mornings carry a band (centre 4, half-width 0.25) and the 7-day mean `x`.
    static func morning(
        _ night: Int, _ tier: StatusTier?, x: Double? = nil, yellow: Bool = false, red: Bool = false, behavior: Bool = false,
        reset: Bool = false
    ) -> SlopeMorning {
        SlopeMorning(
            night: night, tier: tier, isYellow: yellow, isRed: red, rolling7Mean: x, center: x == nil ? nil : 4,
            halfWidth: x == nil ? nil : 0.25, stateReset: reset, hasBehaviorFinding: behavior
        )
    }

    // MARK: - The grid

    @Test("The grid: the control, six plain candidates and the same six with the behaviour gate, in simplicity order")
    func grid() {
        #expect(Candidate.grid.map(\.id) == ["A0", "G3", "G5", "G7", "M1", "M1.5", "M2", "G3b", "G5b", "G7b", "M1b", "M1.5b", "M2b"])
        #expect(Candidate.grid.sorted().map(\.id) == ["A0", "G3", "G5", "G7", "M1", "M1.5", "M2", "G3b", "G5b", "G7b", "M1b", "M1.5b", "M2b"])
        #expect(Candidate.hysteresisMargin == 0.1 && Candidate.redWindowNights == 7)
        #expect(Candidate.none.downhill([Self.morning(0, .go, x: 9)]) == [false])
    }

    // MARK: - Part A: the candidates

    @Test("Go held N mornings: from the N-th calendar Go morning in a row; a gap or another tier restarts the count")
    func goHeld() {
        let tiers: [StatusTier?] = [.go, .go, .go, .go, .steady, .go, .go, .go]
        var mornings = tiers.enumerated().map { Self.morning($0.offset, $0.element) }
        mornings.append(Self.morning(9, .go))   // night 8 missing: the run restarts
        #expect(Candidate(.goHeld(mornings: 3)).downhill(mornings) == [false, false, true, true, false, false, false, true, false])
    }

    @Test("The hard gate: never on an acute yellow night or within seven nights of a red one; the behaviour gate when asked")
    func hardGate() {
        var mornings = (0..<12).map { Self.morning($0, .go) }
        mornings[1] = Self.morning(1, .recover, red: true)
        mornings[10] = Self.morning(10, .go, yellow: true)
        mornings[11] = Self.morning(11, .go, behavior: true)
        let plain = Candidate(.goHeld(mornings: 1)).downhill(mornings)
        // Nights 1–7 are within seven nights of the red night 1; night 8 is the first one free.
        #expect(plain == [true, false, false, false, false, false, false, false, true, true, false, true])
        let gated = Candidate(.goHeld(mornings: 1), behaviorGate: true).downhill(mornings)
        #expect(gated.last == false && Array(gated.dropLast()) == Array(plain.dropLast()))
    }

    @Test("Strain mornings: acute yellow, or a red night on any of the last seven nights (today included)")
    func strainFlags() {
        var mornings = (0..<12).map { Self.morning($0, .steady) }
        mornings[2] = Self.morning(2, .recover, red: true)
        mornings[10] = Self.morning(10, .recover, yellow: true)
        #expect(SlopeMorning.strainFlags(mornings) == [false, false, true, true, true, true, true, true, true, false, true, false])
    }

    @Test("The margin: enter above C + w(1 + k + 0.1), stay above C + w(1 + k − 0.1); a reset or a non-Go morning ends it")
    func margin() {
        // k = 1: enter above 4 + 0.25 × 2.1 = 4.525, stay above 4 + 0.25 × 1.9 = 4.475.
        let xs = [4.52, 4.53, 4.48, 4.47, 4.53, 4.50, 4.50]
        var mornings = xs.enumerated().map { Self.morning($0.offset, .go, x: $0.element) }
        mornings[5] = Self.morning(5, .go, x: 4.50, reset: true)
        mornings.append(Self.morning(7, .steady, x: 4.6))
        mornings.append(Self.morning(8, .go, x: 4.50))
        mornings.append(Self.morning(9, .go))   // not evaluable
        #expect(Candidate(.margin(halfWidths: 1)).downhill(mornings) == [false, true, true, false, true, false, false, false, false, false])
    }

    // MARK: - Statistics

    @Test("Downhill statistics: share of tiered mornings, runs, what comes before and after, the age, no violations")
    func downhillStats() {
        let tiers: [StatusTier?] = [.steady, .go, .go, .go, .steady, nil, .go, .go]
        let mornings = tiers.enumerated().map { Self.morning(100 + $0.offset, $0.element) }
        let flags = [false, false, true, true, false, false, false, true]
        let levels: [Int: DailyAgeLevel] = [102: .old, 103: .child, 107: .middle]
        let stats = DownhillStats(mornings: mornings, flags: flags, levels: levels, steadyFrom: 56)
        #expect(stats.mornings == 7 && stats.go == 5 && stats.downhill == 3)
        #expect(stats.runs == [2, 1] && stats.medianRun == 1.5 && stats.violations == 0)
        #expect(stats.before == [PictureSlope.flat.rawValue: 2])
        #expect(stats.after == [PictureSlope.gentle.rawValue: 1, -1: 1])
        #expect(stats.levels == DailyAgeLevelCounts(child: 1, middle: 1, old: 1))
        #expect(stats.shares == [3.0 / 7.0])
        // A downhill flag on a non-Go or red-window morning counts as a violation (structural check S1).
        let bad = DownhillStats(
            mornings: [Self.morning(60, .steady), Self.morning(61, .go, red: true)], flags: [true, true], levels: [:], steadyFrom: 56
        )
        #expect(bad.violations == 2)
        #expect((stats + bad).people == 2 && (stats + bad).shares.count == 2)
    }

    @Test("Mutual information: 0 for an independent table, log2(3) for a table where the slope fixes the age")
    func mutualInformation() throws {
        var independent = AgeSlopeTable()
        for slope in [PictureSlope.flat, .gentle] {
            for level in DailyAgeLevel.allCases {
                for _ in 0..<4 { independent.add(level: level, slope: slope) }
            }
        }
        #expect(try #require(independent.mutualInformation) < 1e-12)
        var dependent = AgeSlopeTable()
        for (level, slope) in zip(DailyAgeLevel.allCases, [PictureSlope.flat, .gentle, .uphill]) {
            for _ in 0..<5 { dependent.add(level: level, slope: slope) }
        }
        #expect(abs(try #require(dependent.mutualInformation) - log2(3)) < 1e-12)
        #expect(dependent.share(.child, given: .flat) == 1 && dependent.share(.child) == 1.0 / 3)
        #expect(AgeSlopeTable().mutualInformation == nil)
    }

    @Test("The strain split: red, yellow, the six nights after a red, and every other morning")
    func strainSplit() {
        var mornings = (56..<70).map { Self.morning($0, .steady) }
        mornings[1] = Self.morning(57, .recover, red: true)
        mornings[3] = Self.morning(59, .recover, yellow: true)
        let levels = Dictionary(uniqueKeysWithValues: (56..<70).map { ($0, DailyAgeLevel.old) })
        let split = StrainSplit(mornings: mornings, levels: levels, steadyFrom: 56)
        #expect(split.red.total == 1 && split.yellow.total == 1)
        #expect(split.afterRed.total == 5)   // 58, 60, 61, 62, 63 (59 is yellow)
        #expect(split.other.total == 7 && split.strain.total == 7)
    }

    @Test("Coverage: distinct cells per 28-night window with at least 14 mornings, shares, and the never cell")
    func coverage() {
        var pictures: [Int: PictureCell] = [:]
        for night in 56..<84 { pictures[night] = PictureCell(night % 2 == 0 ? .child : .old, .gentle) }
        for night in 84..<94 { pictures[night] = PictureCell(.middle, .downhill) }   // second window: 10 mornings, not counted
        pictures[95] = PictureCell(.child, .steep)
        let coverage = CoverageStats(pictures: pictures, steadyFrom: 56, lastNight: 111)
        #expect(coverage.distinct == [2])
        #expect(coverage.mornings == 39 && coverage.share(PictureCell(.middle, .downhill)) == 10.0 / 39)
        #expect(coverage.neverMornings == 1)
        #expect(PictureCell.all.count == 15 && PictureSense.never == [PictureCell(.child, .steep)])
        #expect(PictureCell.all.allSatisfy { !PictureSense.story($0).isEmpty })
        #expect(PictureSense.story(PictureCell(.child, .steep)).hasPrefix("Never"))
    }

    // MARK: - Objectives and tie rules

    static func stats(share: Double, people: Int = 20, runs: [Int] = [2, 3, 2], violations: Int = 0) -> DownhillStats {
        var stats = DownhillStats()
        stats.people = people
        stats.mornings = 1_000
        stats.downhill = Int((share * 1_000).rounded())
        stats.go = 200
        stats.runs = runs
        stats.violations = violations
        stats.shares = Array(repeating: share, count: people)
        return stats
    }

    @Test("Part A's objectives and tie rule: the simplest feasible candidate, then the share nearest 7.5%; none feasible → no downhill")
    func downhillSelection() {
        func assess(_ candidate: Candidate, _ share: Double, runs: [Int] = [2, 3, 2], group: Double? = nil) -> DownhillAssessment {
            DownhillAssessment(
                candidate: candidate, everyone: Self.stats(share: share, runs: runs),
                groups: [Self.stats(share: group ?? share), Self.stats(share: 0.5, people: 3)]   // a group under 10 people is not binding
            )
        }
        let g3 = assess(Candidate(.goHeld(mornings: 3)), 0.12)                 // O1, O2 fail
        let g5 = assess(Candidate(.goHeld(mornings: 5)), 0.09)
        let g7 = assess(Candidate(.goHeld(mornings: 7)), 0.07)
        let m1 = assess(Candidate(.margin(halfWidths: 1)), 0.075)
        let g5b = assess(Candidate(.goHeld(mornings: 5), behaviorGate: true), 0.075)
        #expect(g3.checks(.tuning) == [false, false, true, true, true])
        #expect(DownhillAssessment.select([g3, g5, g7, m1, g5b]) == Candidate(.goHeld(mornings: 7)))   // nearest 7.5% in the class
        #expect(DownhillAssessment.select([g3, m1, g5b]) == Candidate(.margin(halfWidths: 1)))       // no gate before the gate
        let shortRuns = assess(Candidate(.goHeld(mornings: 5)), 0.08, runs: [1, 1, 2])
        let groupGap = assess(Candidate(.goHeld(mornings: 7)), 0.08, group: 0.11)
        #expect(!shortRuns.meets(.tuning) && !groupGap.meets(.tuning))
        #expect(DownhillAssessment.select([assess(.none, 0), g3, shortRuns, groupGap]) == nil)
        // The holdout's tolerance is wider.
        #expect(assess(Candidate(.goHeld(mornings: 5)), 0.105).meets(.confirmation))
    }

    static func events(old: Double, child: Double) -> [DailyAgeEvent: DailyAgeLevelCounts] {
        func counts(child c: Double, old o: Double) -> DailyAgeLevelCounts {
            DailyAgeLevelCounts(child: Int(c * 100), middle: 100 - Int(c * 100) - Int(o * 100), old: Int(o * 100))
        }
        var result: [DailyAgeEvent: DailyAgeLevelCounts] = [:]
        for event in [DailyAgeEvent.drinksThreeOrMore, .shortNight, .lateNight, .infectionNights] {
            result[event] = counts(child: 0.05, old: old)
        }
        result[.goodSleepStreak] = counts(child: child, old: 0.1)
        result[.trainingNight] = counts(child: 0.2, old: 0.2)
        result[.afterInfection] = counts(child: 0.1, old: 0.5)
        return result
    }

    /// Go and Care lean `lean` mornings per hundred toward child and old respectively; Steady is even. `lean` 0 is independent.
    static func table(lean: Int) -> AgeSlopeTable {
        var table = AgeSlopeTable()
        func add(_ level: DailyAgeLevel, _ slope: PictureSlope, _ count: Int) {
            for _ in 0..<count { table.add(level: level, slope: slope) }
        }
        add(.child, .flat, 100 + lean); add(.middle, .flat, 100); add(.old, .flat, 100 - lean)
        add(.child, .gentle, 100); add(.middle, .gentle, 100); add(.old, .gentle, 100)
        add(.child, .uphill, 100 - lean); add(.middle, .uphill, 100); add(.old, .uphill, 100 + lean)
        return table
    }

    @Test("Part B: face validity against R0 and the dependence objective; the lowest mutual information, R7 on a near tie")
    func referenceSelection() throws {
        let base = Self.events(old: 0.65, child: 0.45)
        func assess(_ rule: DailyAgeRule, lean: Int, events: [DailyAgeEvent: DailyAgeLevelCounts]? = nil) -> ReferenceAssessment {
            ReferenceAssessment(rule: rule, table: Self.table(lean: lean), events: events ?? base, referenceEvents: base)
        }
        let r0 = assess(PictureAgeVariants.referenceToday, lean: 60)
        #expect(try #require(Self.table(lean: 0).mutualInformation) < 1e-12)
        #expect(try #require(r0.mutualInformation) > 0)
        // RH is clearly lower than R7 (MI ∝ lean² roughly: 25² against 30²): RH.
        let r7 = assess(PictureAgeVariants.referenceLastSeven, lean: 30, events: Self.events(old: 0.58, child: 0.40))
        let rhLow = assess(PictureAgeVariants.referenceHalfWay, lean: 25)
        #expect(r7.faceValid && rhLow.faceValid && r7.lowersDependence(against: r0))
        #expect(ReferenceAssessment.select([r0, r7, rhLow], reference: r0) == PictureAgeVariants.referenceHalfWay)
        // Within 10% of each other (29² against 30²): R7 wins the tie.
        let rhNear = assess(PictureAgeVariants.referenceHalfWay, lean: 29)
        let ratio = try #require(r7.mutualInformation) / (try #require(rhNear.mutualInformation))
        #expect(ratio > 1 && ratio <= 1 + ReferenceAssessment.tieRelative)
        #expect(ReferenceAssessment.select([r0, r7, rhNear], reference: r0) == PictureAgeVariants.referenceLastSeven)
        // R7 loses face validity (old after the registered nights falls 15 points): RH is selected even when R7 is lower.
        let r7Bad = assess(PictureAgeVariants.referenceLastSeven, lean: 10, events: Self.events(old: 0.50, child: 0.45))
        #expect(!r7Bad.faceValid && r7Bad.checks.filter { !$0.passes }.map(\.event) == [.drinksThreeOrMore, .shortNight, .lateNight, .infectionNights])
        #expect(ReferenceAssessment.select([r0, r7Bad, rhNear], reference: r0) == PictureAgeVariants.referenceHalfWay)
        // Nothing lowers the dependence to 75% of R0's (55² / 60² ≈ 0.84): R0 stays.
        let close = assess(PictureAgeVariants.referenceHalfWay, lean: 55)
        #expect(!close.lowersDependence(against: r0))
        #expect(ReferenceAssessment.select([r0, close], reference: r0) == nil)
        // A rise of old on TRAINING nights beyond 5 points fails, as does a child's day after an infection.
        var training = base
        training[.trainingNight] = DailyAgeLevelCounts(child: 20, middle: 54, old: 26)
        training[.afterInfection] = DailyAgeLevelCounts(child: 16, middle: 34, old: 50)
        let soft = assess(PictureAgeVariants.referenceHalfWay, lean: 0, events: training)
        #expect(soft.checks.filter { !$0.passes }.map(\.event) == [.trainingNight, .afterInfection])
    }

    @Test("Part C's recommendation: C1 when strain mornings stay old ≥ 50% and reach middle ≥ 20%")
    func strainRecommendation() {
        var split = StrainSplit()
        split.yellow = DailyAgeLevelCounts(child: 0, middle: 30, old: 70)
        #expect(StrainRecommendation.recommendsScored(split))
        split.red = DailyAgeLevelCounts(child: 0, middle: 0, old: 300)
        #expect(!StrainRecommendation.recommendsScored(split))   // middle 7.5%
        split.red = DailyAgeLevelCounts(child: 0, middle: 100, old: 0)
        #expect(!StrainRecommendation.recommendsScored(split))   // old 35%
        #expect(!StrainRecommendation.recommendsScored(StrainSplit()))
    }

    @Test("The selection argument round-trips; A0 is no downhill; anything else is refused")
    func selectionArgument() throws {
        let parsed = try #require(PictureSelection(argument: "G5,R7,C1"))
        #expect(parsed.downhill == Candidate(.goHeld(mornings: 5)) && parsed.reference == PictureAgeVariants.referenceLastSeven)
        #expect(parsed.strain == PictureAgeVariants.strainScored && parsed.argument == "G5,R7,C1")
        #expect(PictureSelection(argument: "A0,R0,C0") == .today)
        #expect(PictureSelection(argument: "G4,R7,C1") == nil && PictureSelection(argument: "G5,R7") == nil)
    }

    @Test("The age variants are the shipped rule with parameters: R0 and C0 are production; combined keeps B's reference and C's strain")
    func ageVariants() {
        #expect(PictureAgeVariants.referenceToday.parameters == .production)
        #expect(PictureAgeVariants.strainForcedOld.parameters == .production)
        #expect(PictureAgeVariants.referenceLastSeven.parameters.heartReferenceWeight == 1)
        #expect(PictureAgeVariants.referenceHalfWay.parameters.heartReferenceWeight == 0.5)
        let combined = PictureAgeVariants.combined(reference: PictureAgeVariants.referenceHalfWay, strain: PictureAgeVariants.strainScored)
        #expect(combined.id == "RH+C1" && combined.parameters.heartReferenceWeight == 0.5 && combined.parameters.strainDayScored)
        #expect(PictureCombinationsEvaluation.combinedRules.count == 6)
    }

    // MARK: - From traces to the report

    /// A hand-made trace of 140 nights: Steady, then a Go stretch on nights 80–89 with a red night at 100 and a yellow at 120.
    static func trace() -> UserRunTrace {
        let days = (0..<140).map { night -> DayTrace in
            let go = (80..<90).contains(night)
            let red = night == 100
            let yellow = night == 120
            let rolling = go ? 4.6 : 4.0
            return DayTrace(
                row: night, night: night, isScored: true, daytimeSpan: 1, layers: TraceFixtures.allLayers, labels: [],
                acute: .none, isYellow: yellow, cusumStatistic: 0, cusumIsRed: red, cusumResidual: 0, rhr: nil, rhrMedian: nil,
                rhrMAD: nil, respiratoryZ: 0, skinTempZ: nil, threshold: 4, hasContextLabel: false, resetBeforeStep: false,
                kiviniemiTrigger: false, band: go ? .above : .within, longTermFindings: [], behaviorFindings: [], calibration: nil,
                activePhi: 0.4, rhrZ: Double(night % 5) - 2, lnRMSSDZ: Double(night % 7) / 3 - 1, sustainedBand: go ? .above : .within,
                swcCenter: 4, swcHalfWidth: 0.25, swcRolling7Mean: rolling, totalSleepInnovation: Double(night % 3) - 1,
                sleepOnsetInnovation: 0, stepsInnovation: Double(night % 4) / 2 - 0.5
            )
        }
        return TraceFixtures.trace(days)
    }

    @Test("One user's outcome from hand-made traces: every candidate and rule present, the downhill inside the Go stretch")
    func outcomeFromTrace() throws {
        let outcome = PictureCombinationsEvaluation.outcome(user: TraceFixtures.user(days: 140), nullTrace: Self.trace(), acuteTrace: nil)
        #expect(Set(outcome.downhill.keys) == Set(Candidate.grid.map(\.id)))
        let g3 = try #require(outcome.downhill["G3"])
        #expect(g3.go == 10 && g3.downhill == 8 && g3.runs == [8] && g3.violations == 0)
        let m1 = try #require(outcome.downhill["M1"])   // 4.6 > 4 + 0.25 × 2.1
        #expect(m1.downhill == 10)
        #expect(try #require(outcome.downhill["M2"]).downhill == 0)   // 4.6 < 4 + 0.25 × 3.1
        #expect(Set(outcome.ageSlope.keys) == ["R0", "R7", "RH"] && Set(outcome.strain.keys) == ["C0", "C1"])
        let c0 = try #require(outcome.strain["C0"])
        let c1 = try #require(outcome.strain["C1"])
        #expect(c0.red.old == c0.red.total && c0.red.total == 1 && c0.yellow.total == 1)
        #expect(c1.strain.child == 0 && c1.other == c0.other)
        #expect(outcome.nights.first == 56 && outcome.nights.count == 84)
        let pictures = outcome.pictures(downhill: "G3", age: "R0+C0")
        #expect(pictures.values.filter { $0.slope == .downhill }.count == 8)
        #expect(!pictures.values.contains { PictureSense.never.contains($0) })
    }

    @Test("The writer: section 44's tables from a hand-made seed set; the holdout confirms without reselecting")
    func writer() throws {
        let outcome = PictureCombinationsEvaluation.outcome(user: TraceFixtures.user(days: 140), nullTrace: Self.trace(), acuteTrace: nil)
        let users = (0..<3).map { index in
            PictureCombinationsEvaluation.UserOutcome(
                seedIndex: 0, userIndex: index, sex: index == 0 ? .male : .female, ageYears: 30 + 10 * index,
                device: AppleDeviceClass.allCases[index], panels: [.appleWatch: outcome]
            )
        }
        let set = PictureCombinationsEvaluation.SeedSet(configuration: .smoke, panels: [.appleWatch], users: users)
        let markdown = ReplayReport.pictureCombinationsMarkdown(set, command: "test")
        for heading in ["### 44.A.", "### 44.PA1.", "### 44.PA2.", "### 44.PB1.", "### 44.PB2.", "### 44.PC1.", "### 44.PD1.",
                        "### 44.PD2.", "### 44.S.", "### 44.N."] {
            #expect(markdown.contains(heading), "missing \(heading)")
        }
        #expect(markdown.contains("| G3 | Go held 3 mornings |"))
        #expect(markdown.contains("S1 every downhill morning is a production Go morning") && !markdown.contains("**fails"))
        #expect(markdown.contains("Never: strain tonight"))
        #expect(markdown.contains("--selected "))
        // Typed, so that `#require` unwraps: passed straight to the optional parameter it checked nothing (the compiler said so).
        let confirmed: PictureSelection = try #require(PictureSelection(argument: "G3,R7,C1"))
        let holdout = ReplayReport.pictureCombinationsMarkdown(set, command: "test", confirming: confirmed)
        #expect(holdout.contains("### 44h.A.") && holdout.contains("Confirmation of the tuning seeds' selection `G3,R7,C1`"))
        #expect(!holdout.contains("--selected "))
        #expect(ReplayReport.Section.pictureCombinations.beginMarker.contains("replay-results-picture-combinations:begin"))
    }
}
