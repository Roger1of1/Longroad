import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// The Apple acute-gap grid (`AppleAcuteGapCell`, `AppleAcuteGapGrid`, `AppleAcuteGapSelection`, section 42; preregistration
/// `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, Stage A): the registered cells, their ids, the decision rule on
/// hand-built tallies, the engine's gate parts against the offline `CUSUMVariant` on real traces, WHOOP untouched (S2), and
/// determinism (S4).
@Suite("Apple acute-gap grid: cells, ids, decision rule, offline parity, S2 and S4")
struct AppleAcuteGapGridTests {

    typealias Cell = AppleAcuteGapCell
    typealias Selection = AppleAcuteGapSelection

    // MARK: - The registered grid

    @Test("The grid is section 4.2's: C0 and 20 runnable cells (C7 not runnable), each with its parts")
    func registeredGrid() {
        #expect(Cell.candidates.count == 20 && Cell.grid.count == 21 && Cell.grid.first == .c0)
        let counts = Dictionary(grouping: Cell.candidates, by: \.family).mapValues(\.count)
        #expect(counts == [.c1: 3, .c2: 4, .c3: 4, .c4a: 2, .c4b: 1, .c4c: 2, .c5: 2, .c6: 2])
        #expect(Cell.candidates.map(\.id) == [
            "C1-d5", "C1-d6", "C1-d7", "C2-d6-m1", "C2-d6-m1.25", "C2-d7-m1", "C2-d7-m1.25", "C3-d4-m1", "C3-d4-m1.15", "C3-d5-m1",
            "C3-d5-m1.15", "C4a-m1", "C4a-m1.1", "C4b-m1", "C4c-m1", "C4c-m1.1", "C5-m1", "C5-m1.1", "C6-m1", "C6-m1.1",
        ])
        #expect(Set(Cell.grid.map(\.id)).count == Cell.grid.count)
        for cell in Cell.candidates {
            let parts = cell.parts
            switch cell.family {
            case .c1: #expect(parts.route?.mode == .replace && parts.route?.nights == 3 && parts.thresholdScale == 1)
            case .c2: #expect(parts.route?.mode == .beside && parts.route?.nights == 3)
            case .c3: #expect(parts.coGateDelta != nil && parts.route == nil)
            case .c4a: #expect(parts.gateCountsHotNightSkin && !parts.gateMergesRespiratoryNights)
            case .c4b: #expect(!parts.gateCountsHotNightSkin && parts.gateMergesRespiratoryNights && parts.thresholdScale == 1)
            case .c4c: #expect(parts.gateCountsHotNightSkin && parts.gateMergesRespiratoryNights)
            case .c5: #expect(parts.baselineFallbackWindowStart == 35)
            case .c6: #expect(parts.r0Multiplier == 1.25)
            case .c0, .combination: Issue.record("unexpected family \(cell.family)")
            }
        }
        #expect(Cell.c0.tuning == .production)
        // The tie count: C2 at m 1.25 changes the route and m; C4c at m 1.1 three parts.
        #expect(Cell.cell(id: "C2-d6-m1.25")?.changedParts == 2 && Cell.cell(id: "C4c-m1.1")?.changedParts == 3)
    }

    @Test("Every id reads back as its cell, combinations too, at the m the step gives them")
    func ids() throws {
        for cell in Cell.grid {
            #expect(Cell.cell(id: cell.id) == cell)
        }
        let components = try [#require(Cell.cell(id: "C2-d7-m1.25")), #require(Cell.cell(id: "C5-m1.1")), #require(Cell.cell(id: "C6-m1"))]
        #expect(Cell.combinationScales(of: components) == [1.25, 1.35])
        let combined = Cell.combination(of: components, m: 1.35)
        #expect(combined.id == "K[C2-d7-m1.25+C5-m1.1+C6-m1]-m1.35")
        #expect(Cell.cell(id: combined.id) == combined)
        #expect(combined.parts == AppleAcuteParts(
            route: .init(delta: 7, mode: .beside), baselineFallbackWindowStart: 35, r0Multiplier: 1.25, thresholdScale: 1.35
        ))
        #expect(Cell.cell(id: "C9") == nil && Cell.cell(id: "K[C5-m1]-m1") == nil)
    }

    // MARK: - The decision rule on hand-built tallies

    /// A seed set of one user whose tallies are set by hand: per cell (detected of 100 clusters, red events over 40 exposure years,
    /// so rates are events / 40 and pushes equal red events, acute red events in an infection window of 10, drinking red events).
    static func set(_ cells: [(Cell, detected: Int, redEvents: Int, inInfection: Int, drinking: Int)]) -> AppleAcuteGapGrid.SeedSet {
        var tallies: [String: AppleAcuteGapTally] = [:]
        for (cell, detected, redEvents, inInfection, drinking) in cells {
            var tally = AppleAcuteGapTally()
            tally.arm.users = 1
            tally.arm.exposureDays = 14_610   // 40 person-years: rates = events / 40
            tally.arm.redEvents = redEvents
            tally.arm.infections = DetectionTally(total: 100, detected: detected, delays: Array(repeating: 1, count: detected), backgroundHits: 0)
            tally.arm.acuteRedEvents = 10
            tally.arm.acuteRedEventsInInfection = inInfection
            tally.null.cusumDays = 14_610
            tally.null.behaviorDays = 14_610
            tally.null.longTermDays = 14_610
            tally.null.redEvents = redEvents
            tally.drinkingRedEvents = drinking
            tallies[cell.id] = tally
        }
        var whoop = NullTally()
        whoop.cusumDays = 14_610
        whoop.behaviorDays = 14_610
        whoop.longTermDays = 14_610
        let record = AppleAcuteGapGrid.UserRecord(
            seedIndex: 0, userIndex: 0, cohort: .male, device: .series12, cells: tallies, whoopNull: whoop,
            exposureNights: AttributionCounts(), whoopMismatches: 0, whoopComparisons: 0, robustness: [:]
        )
        return AppleAcuteGapGrid.SeedSet(
            configuration: .smoke, cells: cells.map(\.0), users: [record], personYears: 10
        )
    }

    static func cell(_ id: String) -> Cell { Cell.cell(id: id)! }

    @Test("Feasibility: (a) no more red events than C0, (b) pushes, (c) by sex, (d) precision guard, (e) drinking")
    func feasibility() {
        let set = Self.set([
            (.c0, 40, 68, 5, 12),
            (Self.cell("C1-d5"), 50, 71, 5, 12),     // (a): 1.775 > 1.70, and (b) 1.775 > 1.75
            (Self.cell("C2-d6-m1"), 50, 68, 4, 12),  // (d): 40% < 50% − 0.5 points
            (Self.cell("C3-d4-m1"), 50, 68, 5, 16),  // (e): 0.40 > 0.30 + 0.05
            (Self.cell("C4b-m1"), 50, 64, 5, 12),    // feasible
            (Self.cell("C6-m1"), 50, 124, 9, 4),     // (c): men's red 3.1 > 3.00 (and (a))
        ])
        func check(_ id: String) -> Selection.Feasibility { Selection.feasibility(set, Self.cell(id), stage: .selection) }
        #expect(!check("C1-d5").budget && !check("C1-d5").pushes && !check("C1-d5").feasible)
        #expect(check("C2-d6-m1").budget && !check("C2-d6-m1").precision)
        #expect(!check("C3-d4-m1").drinking)
        #expect(check("C4b-m1").feasible && check("C4b-m1").gain == 0.5 - 0.4)
        #expect(!check("C6-m1").sexBudgets)
        // The confirmation's tolerances: red events ≤ C0 + 0.10, detection ≥ C0 + 1.0 point.
        let confirmation = Selection.feasibility(set, Self.cell("C1-d5"), stage: .confirmation)
        #expect(confirmation.budget && confirmation.detectionHeld && !confirmation.pushes)
    }

    @Test("Selection: highest detection, then fewer parts, lower rate, family order, stricter cell; the minimum gain decides")
    func selection() {
        // Within 0.5 points of the best: C2 at m 1.25 (two parts) loses to C4b and C5 at m 1 (one part each); between those, the
        // lower red-event rate wins only beyond 0.05, so the family order decides: C4 before C5.
        let tied = Self.set([
            (.c0, 40, 68, 5, 12), (Self.cell("C2-d6-m1.25"), 45, 64, 5, 12), (Self.cell("C5-m1"), 45, 68, 5, 12),
            (Self.cell("C4b-m1"), 45, 67, 5, 12), (Self.cell("C6-m1"), 41, 40, 5, 12),
        ])
        #expect(Selection.select(tied.cells, in: tied) == Self.cell("C4b-m1"))
        #expect(Selection.decision(tied).adopted == Self.cell("C4b-m1"))
        // A clearly better rate (beyond 0.05) beats the family order.
        let rate = Self.set([(.c0, 40, 68, 5, 12), (Self.cell("C5-m1"), 45, 60, 5, 12), (Self.cell("C4b-m1"), 45, 68, 5, 12)])
        #expect(Selection.select(rate.cells, in: rate) == Self.cell("C5-m1"))
        // The stricter cell: same family and parts, larger δ.
        let strict = Self.set([(.c0, 40, 68, 5, 12), (Self.cell("C1-d5"), 45, 68, 5, 12), (Self.cell("C1-d7"), 45, 68, 5, 12)])
        #expect(Selection.select(strict.cells, in: strict) == Self.cell("C1-d7"))
        // A gain under 2.0 points: selected, not adopted.
        let small = Self.set([(.c0, 40, 68, 5, 12), (Self.cell("C4b-m1"), 41, 68, 5, 12)])
        #expect(Selection.decision(small).selected == Self.cell("C4b-m1") && Selection.decision(small).adopted == nil)
        // No feasible cell.
        let none = Self.set([(.c0, 40, 68, 5, 12), (Self.cell("C4b-m1"), 60, 120, 5, 12)])
        #expect(Selection.decision(none).selected == nil)
    }

    @Test("Combination step: two or more families with a feasible cell gaining 2.0 points combine, at the largest m and + 0.1")
    func combination() {
        let two = Self.set([
            (.c0, 40, 68, 5, 12), (Self.cell("C2-d6-m1.25"), 45, 68, 5, 12), (Self.cell("C3-d4-m1"), 43, 68, 5, 12),
            (Self.cell("C5-m1.1"), 43, 64, 5, 12), (Self.cell("C6-m1"), 41, 64, 5, 12), (Self.cell("C1-d5"), 60, 40, 5, 12),
        ])
        let step = Selection.combinationStep(two)
        #expect(step.slots.map(\.qualifies) == [true, false, true, false])
        #expect(step.slots.first?.selected == Self.cell("C2-d6-m1.25"))
        #expect(step.cells.map(\.id) == ["K[C2-d6-m1.25+C5-m1.1]-m1.25", "K[C2-d6-m1.25+C5-m1.1]-m1.35"])
        let one = Self.set([(.c0, 40, 68, 5, 12), (Self.cell("C5-m1"), 45, 68, 5, 12), (Self.cell("C6-m1"), 41, 68, 5, 12)])
        #expect(Selection.combinationStep(one).cells.isEmpty)
    }

    @Test("McNemar's exact p, the selected-id line and the section's markers")
    func reportPieces() {
        var tally = AppleAcuteGapTally()
        tally.gained = 8
        tally.lost = 2
        // 2 × P(X ≤ 2), X ~ Bin(10, ½) = 2 × 56 / 1024.
        #expect(abs((tally.mcnemarP ?? 0) - 112.0 / 1024) < 1e-12)
        tally.gained = 0
        tally.lost = 0
        #expect(tally.mcnemarP == nil)
        let document = "x\n" + ReplayReport.Section.appleAcuteGapGrid.beginMarker + "\n- Selected cell id: `C4b-m1` (read)\n"
            + ReplayReport.Section.appleAcuteGapGrid.endMarker + "\n"
        #expect(ReplayReport.appleAcuteGapSelectedCellID(in: document) == "C4b-m1")
        #expect(ReplayReport.appleAcuteGapSelectedCellID(in: "no section") == nil)
        #expect(ReplayReport.Section.appleAcuteGapGrid.beginMarker.contains("replay-results-apple-acute-gap-grid:begin"))
        #expect(ReplayReport.Section.appleAcuteGapHoldout.beginMarker.contains("replay-results-apple-acute-gap-holdout:begin"))
        #expect(ReplayReport.Section.appleAcuteGapFresh.beginMarker.contains("replay-results-apple-acute-gap-fresh:begin"))
        #expect(AppleAcuteGapGrid.configuration(preset: "apple-gap-fresh")?.populationSeeds == [20_261_102, 20_261_103, 20_261_104])
        #expect(AppleAcuteGapGrid.configuration(preset: "fresh") == nil)
    }

    // MARK: - Real runs

    static let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 1, dayRange: 500...520, population: .phase7)

    static func trace(_ scenario: ReplayScenario, _ cell: Cell, memo: inout CalibrationMemo) -> UserRunTrace {
        UserReplay.run(
            user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user), calibrationSimulations: 100,
            memo: &memo, tuning: cell.tuning
        )
    }

    @Test("The engine's gate parts give the reds `CUSUMVariant` recomputes offline on C0's trace (the engine's R0 multipliers)")
    func gateParityWithOfflineVariant() {
        var memo = CalibrationMemo()
        for scenario in [ReplayScenario.appleNull, .appleAcute] {
            let production = Self.trace(scenario, .c0, memo: &memo)
            let pairs: [(String, CUSUMVariant)] = [
                ("C4a-m1", .hotNightSkinCounted),
                ("C4b-m1", CUSUMVariant(name: "merged", secondaryGateZ: 2, excludesHotNightSkinTemp: true, mergesRespiratoryNights: true)),
                ("C4c-m1", CUSUMVariant(name: "both", secondaryGateZ: 2, mergesRespiratoryNights: true)),
            ]
            #expect(CUSUMVariant.current.redRows(in: production.days) == production.days.filter(\.cusumIsRed).map(\.row))
            for (id, variant) in pairs {
                let engine = Self.trace(scenario, Self.cell(id), memo: &memo)
                #expect(engine.days.filter(\.cusumIsRed).map(\.row) == variant.redRows(in: production.days), "\(id) \(scenario.title)")
            }
        }
    }

    @Test("WHOOP-format runs of every part equal C0's bit for bit (S2); C0 is production")
    func whoopUnchanged() {
        var memo = CalibrationMemo()
        let production = UserReplay.run(
            user: Self.user, scenario: .acute, effects: EffectSchedule.effects(for: .acute, user: Self.user), calibrationSimulations: 100,
            memo: &memo
        )
        let everything = Cell.combination(
            of: [Self.cell("C2-d6-m1.25"), Self.cell("C4c-m1.1"), Self.cell("C5-m1"), Self.cell("C6-m1")], m: 1.35
        )
        for cell in [.c0, Self.cell("C1-d5"), Self.cell("C3-d5-m1.15"), everything] {
            #expect(AppleAcuteGapGrid.sameOutputs(Self.trace(.acute, cell, memo: &memo), production), "\(cell.id)")
        }
    }

    static let small = ReplayConfiguration(
        populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 3), dayRange: 400...420,
        calibrationSimulations: 100, scenarios: AppleAcuteGapGrid.scenarios
    )

    @Test("Parallel equals sequential (S4); the report holds every cell and the decision line; S2 holds")
    func runs() async {
        let cells: [Cell] = [.c0, Self.cell("C1-d5"), Self.cell("C4b-m1"), Self.cell("C5-m1.1")]
        let sequential = AppleAcuteGapGrid.evaluateSequentially(Self.small, cells: cells)
        let parallel = await AppleAcuteGapGrid.evaluate(Self.small, cells: cells)
        #expect(sequential == parallel)
        #expect(parallel.whoopMismatches == 0 && parallel.whoopComparisons == 2 * (cells.count - 1) * parallel.users.count)
        let c0 = parallel.tally(.c0)
        #expect(c0.gained == 0 && c0.lost == 0 && c0.arm.infections.total > 0)
        for cell in cells.dropFirst() {
            let tally = parallel.tally(cell)
            #expect(tally.arm.infections.total == c0.arm.infections.total)
            #expect(tally.arm.infections.detected - c0.arm.infections.detected == tally.gained - tally.lost)
        }
        let report = ReplayReport.appleAcuteGapGridMarkdown(parallel, command: "test")
        #expect(report == ReplayReport.appleAcuteGapGridMarkdown(sequential, command: "test"))
        #expect(report.contains("### 42.A. ") && report.contains("### 42.AA1. ") && report.contains("### 42.AA8. ")
            && report.contains("### 42.AA10. "))
        #expect(report.contains("docs/plans/2026-11-02-apple-acute-gap-preregistration.md"))
        #expect(ReplayReport.appleAcuteGapSelectedCellID(
            in: ReplayReport.embed(report, into: "", section: .appleAcuteGapGrid)
        ) != nil)
        for cell in cells {
            #expect(report.contains(cell.title))
        }
        // The robustness rows on the same users: C0's R-b row is the quiet-respiration ablation.
        var withRobustness = parallel
        await AppleAcuteGapGrid.addRobustness(&withRobustness, cells: [.c0, Self.cell("C4b-m1")])
        #expect(withRobustness.robustnessTally(.realWear, .c0).arm.infections.total == c0.arm.infections.total)
        #expect(withRobustness.robustnessTally(.quietRespiration, .c0).arm.infections.total == c0.arm.infections.total)
        #expect(AppleAcuteGapSelection.realWearHolds(withRobustness, Self.cell("C4b-m1")) != nil)
        let confirmation = ReplayReport.appleAcuteGapConfirmationMarkdown(
            parallel, selected: Self.cell("C4b-m1"), command: "test", section: .appleAcuteGapHoldout
        )
        #expect(confirmation.contains("### 42h.AA2. ") && confirmation.contains("### 42h.AA8. "))
    }

    @Test("R-a′'s person is V1a with wear not forced: the null run equals V1a's, injected clusters are not forced worn")
    func realWearPerson() {
        let production = Self.user
        let forced = production.realized(for: .appleWatchRealismWear)
        let unforced = AppleAcuteGapGrid.Robustness.realWear.person(production)
        #expect(forced.realism?.forcedWear == true && unforced.realism?.forcedWear == false)
        #expect(forced.realism?.appleWorn == unforced.realism?.appleWorn)
        #expect(unforced.realized(for: .appleWatchRealismWear) == unforced)
        var memo = CalibrationMemo()
        let null = ReplayScenario(effects: .none, data: .appleWatchRealismWear)
        let forcedNull = UserReplay.run(
            user: forced, scenario: null, effects: [], calibrationSimulations: 100, memo: &memo
        )
        let unforcedNull = UserReplay.run(
            user: unforced, scenario: null, effects: [], calibrationSimulations: 100, memo: &memo
        )
        #expect(AppleAcuteGapGrid.sameOutputs(forcedNull, unforcedNull))
    }
}
