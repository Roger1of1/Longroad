import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// The Apple acute-gap candidates' parts (`AppleAcuteParts`, `AppleAcuteRoute`, `AppleGateMemory`, the baseline's fallback window;
/// preregistration `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, sections 4 and 5, Stage A): each part on hand-built
/// rows, then through the engine: production defaults bit for bit, every part ignored on a WHOOP-format profile, and the parts'
/// effect on an Apple Watch profile.
@Suite("Apple acute-gap parts: the route, the co-gate, the gate memory, the fallback window, C6, m; production and WHOOP unchanged")
struct AppleAcutePartsTests {

    // MARK: - Hand-built rows

    static func row(
        _ day: Int, rhr: Double?, labels: Set<ContextLabel> = [], scored: Bool = true, calibrating: Bool = false,
        respiratoryRate: Double? = nil, hardwareChanged: Bool = false
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("c\(day)"), cycleStart: Date(timeIntervalSince1970: Double(day) * 86_400), timezoneOffset: 0,
            labels: labels, lnRMSSD: scored ? 4 : nil, sleepRHR: scored ? rhr : nil, spo2: nil, skinTemp: nil, isCalibrating: calibrating,
            isScored: scored, totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: scored ? respiratoryRate : nil,
            sleepOnset: nil, sleepEnd: nil, strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil,
            hardwareChanged: hardwareChanged
        )
    }

    /// `count` rows at 50 + (day mod 5) bpm (values 50…54, median 52 on any 57 consecutive rows with each value about as often).
    static func calmRows(_ count: Int) -> [FeatureRow] {
        (0..<count).map { row($0, rhr: 50 + Double($0 % 5)) }
    }

    typealias Route = AppleAcuteRoute

    @Test("Route baseline: the median of rows t−63…t−7, eligible, with an RHR, labels clear of the baseline's exclusions; ≥ 14 rows")
    func routeBaseline() {
        var rows = (0..<80).map { Self.row($0, rhr: 60) }
        // Rows 10…16 (inside t = 70's window 7…63) at 40 bpm, rows 64…70 (after t − 7) at 90 bpm: the median ignores the latter.
        for day in 10...16 { rows[day] = Self.row(day, rhr: 40) }
        for day in 64...70 { rows[day] = Self.row(day, rhr: 90) }
        #expect(Route.baseline(rows: rows, at: 70, relabels: [:]) == 60)
        // An even count takes the mean of the two middle values: 14 rows, 7 at 50 and 7 at 60.
        let even = (0..<21).map { Self.row($0, rhr: $0 < 7 ? 50 : 60) }
        #expect(Route.baseline(rows: even, at: 20, relabels: [:]) == 55)
        // 13 eligible rows are too few; a calibration night, an unscored row and an excluded label do not count.
        #expect(Route.baseline(rows: Array(even.prefix(20)), at: 19, relabels: [:]) == nil)
        var thinned = even
        thinned[0] = Self.row(0, rhr: 50, calibrating: true)
        #expect(Route.baseline(rows: thinned, at: 20, relabels: [:]) == nil)
        #expect(Route.baseline(rows: even, at: 20, relabels: [3: .exogenous]) == nil)
        var travel = even
        travel[3] = Self.row(3, rhr: 50, labels: [.travel])
        #expect(Route.baseline(rows: travel, at: 20, relabels: [:]) == nil)
        // An R0 label is no exclusion.
        var weekend = even
        weekend[3] = Self.row(3, rhr: 50, labels: [.weekend])
        #expect(Route.baseline(rows: weekend, at: 20, relabels: [:]) == 55)
        // The window is bounded at t − 63: row 6 of t = 70 is outside it.
        var old = (0..<80).map { Self.row($0, rhr: 60) }
        for day in 0...6 { old[day] = Self.row(day, rhr: 100) }
        #expect(Route.baseline(rows: old, at: 70, relabels: [:]) == 60)
        // A hardware change floors it as it floors the lagged baseline: rows before the change do not count.
        var changed = (0..<80).map { Self.row($0, rhr: $0 < 40 ? 50 : 70) }
        changed[40] = Self.row(40, rhr: 70, hardwareChanged: true)
        #expect(Route.baseline(rows: changed, at: 70, relabels: [:]) == 70)
        #expect(Route.baseline(rows: changed, at: 52, relabels: [:]) == nil)
    }

    @Test("Route red: n consecutive elevated rows fire once, on the night the run reaches n; a missing row breaks the run")
    func routeRed() {
        var rows = Self.calmRows(100)
        for day in 80...83 { rows[day] = Self.row(day, rhr: 58) }
        let route = AppleAcuteParts.Route(delta: 5, mode: .replace)
        #expect(Route.baseline(rows: rows, at: 80, relabels: [:]) == 52)
        // 58 ≥ 52 + 5 on rows 80…83: the run reaches 3 on row 82; row 83 continues it and does not fire again.
        #expect((60..<100).filter { Route.isRed(rows: rows, at: $0, relabels: [:], route: route) } == [82])
        // At δ 6 (≥ 58) still; at δ 7 never.
        #expect((60..<100).filter { Route.isRed(rows: rows, at: $0, relabels: [:], route: .init(delta: 6, mode: .beside)) } == [82])
        #expect((60..<100).filter { Route.isRed(rows: rows, at: $0, relabels: [:], route: .init(delta: 7, mode: .beside)) }.isEmpty)
        // A row without an RHR breaks the run: 80, then 82…84 elevated, red on 84.
        var gap = Self.calmRows(100)
        gap[80] = Self.row(80, rhr: 58)
        gap[81] = Self.row(81, rhr: nil, scored: false)
        for day in 82...84 { gap[day] = Self.row(day, rhr: 58) }
        #expect((60..<100).filter { Route.isRed(rows: gap, at: $0, relabels: [:], route: route) } == [84])
        // R0 labels do not matter; EXOGENOUS on the night itself does not matter either (only the baseline excludes it).
        var labelled = rows
        labelled[81] = Self.row(81, rhr: 58, labels: [.weekend])
        #expect((60..<100).filter { Route.isRed(rows: labelled, at: $0, relabels: [82: .exogenous], route: route) } == [82])
        // A calibration night is not detector-eligible, so it is not elevated.
        var calibrating = rows
        calibrating[81] = Self.row(81, rhr: 58, calibrating: true)
        #expect((60..<100).filter { Route.isRed(rows: calibrating, at: $0, relabels: [:], route: route) }.isEmpty)
        // Before the run can be n rows long nothing fires.
        #expect(!Route.isRed(rows: rows, at: 1, relabels: [:], route: route))
    }

    @Test("Co-gate: the confirming row and the two before are all route-elevated")
    func coGate() {
        var rows = Self.calmRows(100)
        for day in 80...82 { rows[day] = Self.row(day, rhr: 57) }
        #expect(Route.coGateOpen(rows: rows, at: 82, relabels: [:], delta: 5))
        #expect(Route.coGateOpen(rows: rows, at: 82, relabels: [:], delta: 4))
        #expect(!Route.coGateOpen(rows: rows, at: 81, relabels: [:], delta: 4))
        #expect(!Route.coGateOpen(rows: rows, at: 83, relabels: [:], delta: 4))
        #expect(!Route.coGateOpen(rows: rows, at: 82, relabels: [:], delta: 5.5))
    }

    @Test("Gate memory: the merged respiratory statistic, the single night when the night before has none, hot-night skin")
    func gateMemory() {
        let merged = AppleAcuteParts(gateMergesRespiratoryNights: true)
        var memory = AppleGateMemory()
        memory.record(respiratoryZ: 1.5, skinTempZ: nil, isHotNight: false, at: 10, parts: merged)
        #expect(!memory.isOpen(at: 10))
        // (1.5 + 1.5) / √2 = 2.12 ≥ 2 on night 11.
        #expect(memory.respiratoryStatistic(z: 1.5, at: 11, merges: true) == 3 / 2.0.squareRoot())
        memory.record(respiratoryZ: 1.5, skinTempZ: nil, isHotNight: false, at: 11, parts: merged)
        #expect(memory.isOpen(at: 11) && memory.isOpen(at: 13) && !memory.isOpen(at: 14))
        // The night before without a z: the single-night z (1.9 < 2) decides.
        var single = AppleGateMemory()
        single.record(respiratoryZ: 1.9, skinTempZ: nil, isHotNight: false, at: 20, parts: merged)
        single.record(respiratoryZ: nil, skinTempZ: nil, isHotNight: false, at: 21, parts: merged)
        single.record(respiratoryZ: 1.9, skinTempZ: nil, isHotNight: false, at: 22, parts: merged)
        #expect(!single.isOpen(at: 22))
        // Without merging, 1.5 + 1.5 opens nothing.
        let current = AppleAcuteParts(gateCountsHotNightSkin: true)
        var plain = AppleGateMemory()
        plain.record(respiratoryZ: 1.5, skinTempZ: nil, isHotNight: false, at: 10, parts: current)
        plain.record(respiratoryZ: 1.5, skinTempZ: nil, isHotNight: false, at: 11, parts: current)
        #expect(!plain.isOpen(at: 11))
        // Skin z ≥ 2 on a hot night counts only with `gateCountsHotNightSkin` (ModelEngine 2.2.0's gate).
        var hot = AppleGateMemory()
        hot.record(respiratoryZ: 0, skinTempZ: 2.5, isHotNight: true, at: 30, parts: current)
        #expect(hot.isOpen(at: 30))
        var vetoed = AppleGateMemory()
        vetoed.record(respiratoryZ: 0, skinTempZ: 2.5, isHotNight: true, at: 30, parts: merged)
        #expect(!vetoed.isOpen(at: 30))
        vetoed.record(respiratoryZ: 0, skinTempZ: 2.5, isHotNight: false, at: 31, parts: merged)
        #expect(vetoed.isOpen(at: 31))
    }

    @Test("Fallback window: fewer than 10 valid nights in t−21…t−7 → rows t−35…t−7; with 10 or more the baseline is unchanged")
    func fallbackWindow() {
        // t = 40: the standard window is rows 19…33. Rows 19…27 unscored leaves 6 valid nights there; t−35…t−7 = rows 5…33 has 20.
        var rows = (0..<41).map { Self.row($0, rhr: 50 + Double($0 % 4), respiratoryRate: 14 + 0.1 * Double($0 % 3)) }
        for day in 19...27 { rows[day] = Self.row(day, rhr: nil, scored: false) }
        let off = BaselineScale(source: .mad15)
        let on = BaselineScale(source: .mad15, fallbackWindowStart: EngineParameters.AppleAcuteGap.baselineFallbackWindowStartDays)
        #expect(RobustBaseline.assess(rows: rows, at: 40, options: .standard, scale: off) == nil)
        let fallback = RobustBaseline.assess(rows: rows, at: 40, options: .standard, scale: on)
        #expect(fallback?.validNights == 20)
        let window = Array(5...18) + Array(28...33)
        let values = window.map { 50 + Double($0 % 4) }
        #expect(fallback?.median[.sleepRHR] == DeterministicStats.median(values))
        #expect(fallback?.median[.respiratoryRate] != nil)
        // With 10 or more valid nights in the standard window, the fallback changes nothing.
        let full = (0..<60).map { Self.row($0, rhr: 50 + Double($0 % 4), respiratoryRate: 14 + 0.1 * Double($0 % 3)) }
        for t in 21..<60 {
            #expect(RobustBaseline.assess(rows: full, at: t, options: .standard, scale: on)
                == RobustBaseline.assess(rows: full, at: t, options: .standard, scale: off))
        }
        // The history rule t − 21 ≥ 0 is unchanged.
        #expect(RobustBaseline.assess(rows: rows, at: 20, options: .standard, scale: on) == nil)
    }

    @Test("C5: the calibration memo's invalidation reach covers the fallback window (engines review E4), production stays at 49")
    func fallbackWindowWithinBaselineReach() {
        typealias B = EngineParameters.Baseline
        let production = AcuteTuning.production
        #expect(production.baselineReach == max(B.lutealWindowStartDays, B.lagStartDays))
        #expect(production.baselineReach == 49)
        let grid = production.with(
            apple: AppleAcuteParts(baselineFallbackWindowStart: EngineParameters.AppleAcuteGap.baselineFallbackWindowStartDays)
        )
        #expect(grid.baselineReach == 49, "today's s = 35 reads no further than the luteal window")
        let long = production.with(apple: AppleAcuteParts(baselineFallbackWindowStart: 60))
        #expect(long.baselineReach == 60)
        // With the Qn clean window the longer of the two reaches counts.
        let qn = AcuteTuning(scale: AcuteTuning.qnCleanScale)
        #expect(qn.baselineReach == 73)
        #expect(qn.with(apple: AppleAcuteParts(baselineFallbackWindowStart: 60)).baselineReach == 73)
        #expect(qn.with(apple: AppleAcuteParts(baselineFallbackWindowStart: 90)).baselineReach == 90)

        // The memo: with s = 60, day 70's fallback window is rows 10…63, so a relabel of day 10 must drop day 70's cached z.
        var context = EngineRunContext(profile: Self.apple, baselineReach: long.baselineReach)
        _ = context.calibrationZ(at: 70) { 1 }
        _ = context.calibrationZ(at: 71) { 1 }
        context.invalidateCalibrationZ(affectedBy: 10)
        var recomputed: [Int] = []
        _ = context.calibrationZ(at: 70) { recomputed.append(70); return 2 }
        _ = context.calibrationZ(at: 71) { recomputed.append(71); return 2 }
        #expect(recomputed == [70], "day 70 is recomputed, day 71 (window 11…64) keeps its z")
    }

    @Test("Parts: production is every part off, the tie count, and the parts apply only to an Apple Watch profile")
    func partsAndProfiles() {
        #expect(AcuteTuning.production.apple == .production)
        #expect(AppleAcuteParts.production.changedParts == 0 && !AppleAcuteParts.production.changesGate)
        let all = Self.everyPart
        #expect(all.changedParts == 7 && all.changesGate)
        #expect(all.applying(to: Self.apple) == all)
        #expect(all.applying(to: Self.whoop) == .production)
        #expect(AcuteTuning.production.with(apple: all).apple == all)
        #expect(AcuteTuning.production.with(apple: .production) == .production)
    }

    // MARK: - Through the engine

    static let whoop = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let apple = whoop.with(nightSource: .appleWatch)
    static let seed: UInt64 = 20_261_103
    static let simulations = 300

    /// Every part on (the route beside the confirmation, so that both reds can show).
    static let everyPart = AppleAcuteParts(
        route: .init(delta: 5, mode: .beside), coGateDelta: 4, gateCountsHotNightSkin: true, gateMergesRespiratoryNights: true,
        baselineFallbackWindowStart: 35, r0Multiplier: 1.25, thresholdScale: 1.1
    )

    /// 150 calm rows (`makeSyntheticRows`) with three infection-like nights at 130…132 and WEEKEND on every seventh night.
    static func illnessRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 150, seed: 31)
        for day in 130...132 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        for day in stride(from: 3, to: 150, by: 7) where !(130...132).contains(day) {
            rows = rows.editing(day) { $0.labels = [.weekend] }
        }
        return rows
    }

    static func run(_ profile: UserProfile, _ parts: AppleAcuteParts) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(
            rows: illnessRows(), profile: profile, seed: seed, calibrationSimulations: simulations,
            tuning: AcuteTuning.production.with(apple: parts)
        )
    }

    @Test("A WHOOP-format profile ignores every part: outputs and snapshot equal production's")
    func whoopUnchanged() {
        let production = Self.run(Self.whoop, .production)
        let parts = Self.run(Self.whoop, Self.everyPart)
        #expect(parts.outputs == production.outputs)
        #expect(parts.snapshot == production.snapshot)
        #expect(production.outputs.contains { $0.cusumIsRed })
    }

    @Test("On an Apple profile production's parts are production; the snapshot JSON has no new key")
    func appleProductionUnchanged() throws {
        let production = EngineRunner.replay(
            rows: Self.illnessRows(), profile: Self.apple, seed: Self.seed, calibrationSimulations: Self.simulations
        )
        let explicit = Self.run(Self.apple, .production)
        #expect(explicit.outputs == production.outputs && explicit.snapshot == production.snapshot)
        let json = try #require(String(data: JSONEncoder().encode(production.snapshot), encoding: .utf8))
        #expect(!json.contains("appleGateMemory"))
        let gated = Self.run(Self.apple, AppleAcuteParts(gateMergesRespiratoryNights: true))
        #expect(gated.snapshot.appleGateMemory != nil)
        let decoded = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(gated.snapshot))
        #expect(decoded == gated.snapshot)
    }

    @Test("C1: a confirmation is never red, the route's red is (on the night its run reaches 3); C2 adds it to the confirmation's")
    func routeThroughTheEngine() {
        let production = Self.run(Self.apple, .production).outputs
        let replace = Self.run(Self.apple, AppleAcuteParts(route: .init(delta: 5, mode: .replace))).outputs
        let beside = Self.run(Self.apple, AppleAcuteParts(route: .init(delta: 5, mode: .beside))).outputs
        let productionReds = production.indices.filter { production[$0].cusumIsRed }
        #expect(productionReds == [131])
        #expect(replace.indices.filter { replace[$0].cusumIsRed } == [132])
        #expect(beside.indices.filter { beside[$0].cusumIsRed } == [131, 132])
        // Before the illness the route changes nothing (no elevated run), so the statistics agree there.
        #expect(zip(production.prefix(130), replace.prefix(130)).allSatisfy { $0.cusumStatistic == $1.cusumStatistic })
    }

    @Test("C6 and m: the R0 nights' threshold is h × 1.25 on Apple only; m scales every calibrated h on Apple only")
    func multiplierAndScale() throws {
        let production = Self.run(Self.apple, .production)
        let c6 = Self.run(Self.apple, AppleAcuteParts(r0Multiplier: 1.25))
        let weekendNights = production.outputs.indices.filter { production.outputs[$0].labels.contains(.weekend) && production.outputs[$0].cusumThreshold != nil }
        #expect(!weekendNights.isEmpty)
        for t in weekendNights {
            let plain = try #require(production.outputs[t].cusumThreshold)
            let uniform = try #require(c6.outputs[t].cusumThreshold)
            // The same h (no red differs before the illness): × 1.5 against × 1.25.
            #expect(abs(uniform / plain - 1.25 / 1.5) < 1e-12)
        }
        let scaled = Self.run(Self.apple, AppleAcuteParts(thresholdScale: 1.1))
        let calibration = try #require(scaled.snapshot.calibration)
        #expect(scaled.snapshot.cusum.threshold == calibration.threshold * 1.1)
        #expect(production.snapshot.cusum.threshold == calibration.threshold)
        let whoopScaled = EngineRunner.replay(
            rows: Self.illnessRows(), profile: Self.whoop, seed: Self.seed, calibrationSimulations: Self.simulations,
            tuning: AcuteTuning.production.with(apple: AppleAcuteParts(r0Multiplier: 1.25, thresholdScale: 1.1))
        )
        #expect(whoopScaled.outputs == Self.run(Self.whoop, .production).outputs)
    }

    @Test("Incremental advance equals full replay with every part on (the route reads rows and relabels only)")
    func incrementalEqualsFull() {
        let rows = Self.illnessRows()
        let tuning = AcuteTuning.production.with(apple: Self.everyPart)
        let full = EngineRunner.replay(rows: rows, profile: Self.apple, seed: Self.seed, calibrationSimulations: Self.simulations, tuning: tuning)
        var memo = CalibrationMemo()
        var head = EngineRunner.replay(
            rows: Array(rows.prefix(120)), profile: Self.apple, seed: Self.seed, calibrationSimulations: Self.simulations, memo: &memo,
            tuning: tuning
        ).snapshot
        var outputs: [DailyEngineOutput] = []
        for t in 120..<rows.count {
            outputs.append(EngineRunner.advance(&head, rows: rows, at: t, memo: &memo, tuning: tuning))
        }
        #expect(Array(full.outputs.suffix(outputs.count)) == outputs)
        #expect(full.snapshot == head)
    }
}
