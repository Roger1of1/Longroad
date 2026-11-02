import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// RD-2, shadow only (`OnlineChangepoint`, `LevelShiftShadow`; design note docs/plans/2026-11-02-rd2-changepoint-shadow.md): the
/// Normal-Gamma algebra, a clean step found within a bounded delay, no alarm on stationary data, missing nights, transient episodes,
/// the labelled restarts, truncation and determinism.
@Suite("RD-2 changepoint shadow: model, alarms, restarts, truncation, determinism")
struct LevelShiftShadowTests {

    typealias Shadow = LevelShiftShadow

    static func row(
        _ day: Int, rhr: Double?, rmssd: Double? = nil, sdnn: Double? = nil, labels: Set<ContextLabel> = [],
        scored: Bool = true, hardwareChanged: Bool = false
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("c\(day)"), cycleStart: Date(timeIntervalSince1970: Double(day) * 86_400), timezoneOffset: 0,
            labels: labels, lnRMSSD: scored ? rmssd : nil, sleepRHR: scored ? rhr : nil, spo2: nil, skinTemp: nil, isCalibrating: false,
            isScored: scored, totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil, sleepOnset: nil, sleepEnd: nil,
            strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, hardwareChanged: hardwareChanged,
            lnSDNN: scored ? sdnn : nil
        )
    }

    /// Nightly RHR N(55 + step, 2²) and ln RMSSD N(4.0, 0.15²), independent across nights; `missing` of the nights unscored.
    static func rows(
        nights: Int, seed: UInt64, rhrStep: (day: Int, size: Double)? = nil, missing: Double = 0,
        episode: (days: Range<Int>, size: Double)? = nil
    ) -> [FeatureRow] {
        var g = SeededGenerator(seed: seed)
        return (0..<nights).map { day in
            let rhrNoise = g.nextGaussian()
            let hrvNoise = g.nextGaussian()
            let gone = missing > 0 && g.nextUnitOpen() < missing
            var rhr = 55 + 2 * rhrNoise
            if let rhrStep, day >= rhrStep.day { rhr += rhrStep.size }
            if let episode, episode.days.contains(day) { rhr += episode.size }
            return row(day, rhr: rhr, rmssd: 4.0 + 0.15 * hrvNoise, scored: !gone)
        }
    }

    // MARK: - The model

    @Test("Sequential Normal-Gamma updates equal the closed form, and the predictive integrates to 1")
    func normalGamma() {
        let prior = OnlineChangepoint.NormalGamma(mean: 50, kappa: 0.1, alpha: 2, beta: 4)
        let xs: [Double] = [52, 55.5, 49, 58, 51.25, 54]
        var posterior = prior
        for x in xs { posterior = posterior.updated(with: x) }
        // Murphy (2007) eqs. 86–89: κn = κ0 + n, μn = (κ0μ0 + n x̄)/κn, αn = α0 + n/2,
        // βn = β0 + ½Σ(x − x̄)² + κ0 n (x̄ − μ0)² / (2κn).
        let n = Double(xs.count)
        let mean = xs.reduce(0, +) / n
        let squares = xs.map { ($0 - mean) * ($0 - mean) }.reduce(0, +)
        #expect(abs(posterior.kappa - 6.1) < 1e-12)
        #expect(abs(posterior.mean - (0.1 * 50 + n * mean) / 6.1) < 1e-12)
        #expect(posterior.alpha == 5)
        #expect(abs(posterior.beta - (4 + squares / 2 + 0.1 * n * (mean - 50) * (mean - 50) / (2 * 6.1))) < 1e-9)
        // The Student-t predictive: trapezoid over ±40 scales.
        let scale = posterior.predictiveScaleSquared.squareRoot()
        let step = scale / 100
        var mass = 0.0
        var x = posterior.mean - 40 * scale
        while x < posterior.mean + 40 * scale {
            mass += 0.5 * step * (exp(posterior.logPredictive(x)) + exp(posterior.logPredictive(x + step)))
            x += step
        }
        #expect(abs(mass - 1) < 1e-3)
    }

    @Test("Probabilities stay normalised, the youngest hypothesis is the newest segment, and a far outlier underflows nothing")
    func recursion() {
        let prior = OnlineChangepoint.NormalGamma(mean: 0, kappa: 0.1, alpha: 2, beta: 1)
        let initial = OnlineChangepoint.Hypothesis(
            start: 0, beganAtChange: false, posterior: prior.updated(with: 0), count: 1, probability: 1
        )
        var state = OnlineChangepoint.State(prior: prior, hazard: 1 / 180, maximumHypotheses: 365, initial: initial, day: 0)
        let values: [Double?] = [0.1, -0.2, nil, 0.3, 1e6, 0.0, nil, nil, -0.1]
        for (offset, value) in values.enumerated() {
            state.advance(day: offset + 1, value: value)
            let total = state.hypotheses.map(\.probability).reduce(0, +)
            #expect(abs(total - 1) < 1e-12)
            #expect(state.hypotheses.allSatisfy { $0.probability.isFinite && $0.probability >= 0 })
            #expect(state.hypotheses.first?.start == offset + 1)
        }
        #expect(state.hypotheses.count == values.count + 1)
        // A day skipped by the caller is stepped without a value; a day already processed is ignored.
        state.advance(day: 12, value: 0.2)
        #expect(state.day == 12 && state.hypotheses.count == 13)
        state.advance(day: 12, value: 5)
        #expect(state.day == 12 && state.hypotheses.count == 13)
        // A cap of five: the oldest holds the statistics of the last five rows, probabilities still sum to 1.
        var capped = OnlineChangepoint.State(prior: prior, hazard: 1 / 180, maximumHypotheses: 5, initial: initial, day: 0)
        for day in 1...20 { capped.advance(day: day, value: Double(day % 4) / 10) }
        #expect(capped.hypotheses.count == 5)
        #expect(capped.hypotheses.map(\.start) == [20, 19, 18, 17, 16])
        #expect(capped.hypotheses.last?.count == 5)
        #expect(abs(capped.hypotheses.map(\.probability).reduce(0, +) - 1) < 1e-12)
    }

    // MARK: - Alarms

    @Test("A clean 2-SD step in sleeping RHR is found once, 15–30 nights after it began, at the right night and size")
    func cleanStep() throws {
        let result = Shadow.run(rows: Self.rows(nights: 420, seed: 7, rhrStep: (200, -4)))
        let alarms = result.alarms
        #expect(alarms.count == 1)
        let alarm = try #require(alarms.first)
        #expect(alarm.series == .sleepingRHR && alarm.construct == .sleepingRHR && !alarm.isRise)
        #expect((215...230).contains(alarm.day))
        #expect(abs(alarm.changeStart - 200) <= 3)
        #expect((-5.0 ... -3.0).contains(alarm.shift))
        #expect(alarm.probability >= 0.5)
        // The days before the step carry no hold, the detector runs after its 28 warm-up nights.
        let nights = try #require(result.nights[.sleepingRHR])
        #expect(nights.prefix(27).allSatisfy { $0.status == .warmingUp })
        #expect(nights[28...].allSatisfy { $0.status == .running })
        #expect(nights[28..<200].allSatisfy { $0.holdCount == 0 && $0.alarm == nil })
    }

    @Test("No alarm on two years of stationary nights (fixed seed)")
    func stationary() {
        let result = Shadow.run(rows: Self.rows(nights: 730, seed: 20_261_102))
        #expect(result.alarms.isEmpty)
    }

    @Test("Missing nights: 40% of nights unscored still find the step within 45 nights, and add no alarm to stationary nights")
    func missingNights() throws {
        let stepped = Shadow.run(rows: Self.rows(nights: 420, seed: 11, rhrStep: (200, -4), missing: 0.4))
        let alarm = try #require(stepped.alarms.first)
        #expect(stepped.alarms.count == 1)
        #expect(alarm.series == .sleepingRHR && !alarm.isRise)
        #expect((200...245).contains(alarm.day))
        #expect(abs(alarm.changeStart - 200) <= 5)
        let stationary = Shadow.run(rows: Self.rows(nights: 730, seed: 20_261_102, missing: 0.4))
        #expect(stationary.alarms.isEmpty)
    }

    @Test("A ten-night RHR episode that returns to the old level raises no RHR alarm; one that stays does")
    func transientEpisode() {
        let episode = Shadow.run(rows: Self.rows(nights: 420, seed: 5, episode: (200..<210, 6)))
        #expect(episode.alarms.filter { $0.series == .sleepingRHR }.isEmpty)
        let lasting = Shadow.run(rows: Self.rows(nights: 420, seed: 5, rhrStep: (200, 6))).alarms.filter { $0.series == .sleepingRHR }
        #expect(lasting.count == 1)
        #expect(lasting.first?.isRise == true)
        #expect(lasting.first.map { abs($0.changeStart - 200) <= 3 } == true)
    }

    @Test("One change gives one alarm: a second hold on the same candidate does not fire again (seed 5's HRV, a false alarm)")
    func oneAlarmPerChange() throws {
        // On this seed's independent ln RMSSD nights the posterior puts just over half its mass on a segment begun at row 137,
        // on two holds separated by a night that fails: a false alarm of the declared settings on stationary data, reported once.
        let result = Shadow.run(rows: Self.rows(nights: 420, seed: 5))
        #expect(result.alarms.map(\.series) == [.nightlyHRV])
        #expect(result.alarms.first?.changeStart == 137)
        let nights = try #require(result.nights[.nightlyHRV])
        // Two holds reached the third night; only the first fired.
        #expect(nights.filter { $0.holdCount == 3 && $0.changeStart == 137 }.count >= 2)
    }

    @Test("Skipped labels: luteal and travel nights are not used, and a luteal rise of 4 bpm raises no alarm")
    func skippedLabels() {
        var g = SeededGenerator(seed: 3)
        let rows: [FeatureRow] = (0..<420).map { day in
            let luteal = day % 28 >= 15
            let noise = g.nextGaussian()
            return Self.row(day, rhr: 55 + 2 * noise + (luteal ? 4 : 0), rmssd: 4, labels: luteal ? [.luteal] : [])
        }
        let result = Shadow.run(rows: rows)
        #expect(result.alarms.isEmpty)
        let nights = result.nights[.sleepingRHR] ?? []
        #expect(nights.filter { $0.day % 28 >= 15 }.allSatisfy { $0.value == nil })
        let travel = Self.row(0, rhr: 60, rmssd: 4, labels: [.travel])
        #expect(Shadow.cleanValue(of: travel, labels: travel.labels, series: .sleepingRHR) == nil)
        // The caller's labels win over the row's own (the engine's effective labels).
        #expect(Shadow.cleanValue(of: travel, labels: [], series: .sleepingRHR)?.value == 60)
        #expect(Shadow.cleanValue(of: Self.row(0, rhr: 60), labels: [.exogenous], series: .sleepingRHR) == nil)
        // ln RMSSD first, then ln SDNN; an unscored night gives nothing.
        #expect(Shadow.cleanValue(of: Self.row(0, rhr: 60, rmssd: 4, sdnn: 3.5), labels: [], series: .nightlyHRV)?.construct == .lnRMSSD)
        #expect(Shadow.cleanValue(of: Self.row(0, rhr: 60, sdnn: 3.5), labels: [], series: .nightlyHRV)?.construct == .lnSDNN)
        #expect(Shadow.cleanValue(of: Self.row(0, rhr: 60, scored: false), labels: [], series: .sleepingRHR) == nil)
    }

    // MARK: - Restarts

    @Test("A hardware change restarts both series: a step on that row is absorbed by a new warm-up, not an alarm")
    func hardwareChange() throws {
        var rows = Self.rows(nights: 420, seed: 7, rhrStep: (200, -4))
        let old = rows[200]
        rows[200] = Self.row(200, rhr: old.sleepRHR, rmssd: old.lnRMSSD, hardwareChanged: true)
        let result = Shadow.run(rows: rows)
        #expect(result.alarms.isEmpty)
        for series in Shadow.Series.allCases {
            let nights = try #require(result.nights[series])
            #expect(nights[200].restarted && nights[200].status == .warmingUp)
            #expect(nights[201..<227].allSatisfy { $0.status == .warmingUp })
            #expect(nights[228].status == .running)
        }
    }

    @Test("An HRV construct switch restarts HRV only; more than 60 rows without data restarts the series")
    func constructSwitchAndGap() throws {
        var g = SeededGenerator(seed: 9)
        let switched: [FeatureRow] = (0..<200).map { day in
            let noise = g.nextGaussian()
            return day < 100 ? Self.row(day, rhr: 55 + noise, sdnn: 3.6 + 0.3 * noise) : Self.row(day, rhr: 55 + noise, rmssd: 4.1 + 0.15 * noise)
        }
        let result = Shadow.run(rows: switched)
        let hrv = try #require(result.nights[.nightlyHRV])
        let rhr = try #require(result.nights[.sleepingRHR])
        #expect(hrv[100].restarted && hrv[100].status == .warmingUp && hrv[100].construct == .lnRMSSD)
        #expect(!rhr[100].restarted && rhr[100].status == .running)
        // A gap of 61 rows restarts at the next clean night; one of 60 does not.
        for (gap, restarts) in [(61, true), (60, false)] {
            let rows: [FeatureRow] = (0..<(150 + gap)).map { day in
                let gone = (100..<(100 + gap)).contains(day)
                return Self.row(day, rhr: 55 + Double(day % 3), rmssd: 4, scored: !gone)
            }
            let nights = try #require(Shadow.run(rows: rows).nights[.sleepingRHR])
            #expect(nights[100 + gap].restarted == restarts)
            #expect(nights[100 + gap].status == (restarts ? .warmingUp : .running))
        }
    }

    // MARK: - Truncation and determinism

    @Test("Truncation: on a series shorter than the cap the result equals the untruncated recursion bit for bit")
    func truncation() throws {
        let rows = Self.rows(nights: 300, seed: 13, rhrStep: (180, 3))
        var untruncated = Shadow.Settings.declared
        untruncated.maximumHypotheses = 1_000_000
        #expect(Shadow.run(rows: rows) == Shadow.run(rows: rows, settings: untruncated))
        // A short cap bounds the hypotheses and still finds the step.
        var short = Shadow.Settings.declared
        short.maximumHypotheses = 90
        var tracker = Shadow.Tracker(settings: short)
        var alarms: [Shadow.Alarm] = []
        for (day, row) in Self.rows(nights: 420, seed: 7, rhrStep: (200, -4)).enumerated() {
            alarms += tracker.advance(row: row, day: day).compactMap(\.alarm)
        }
        let step = alarms.filter { $0.series == .sleepingRHR && !$0.isRise }
        #expect(step.count == 1 && step.allSatisfy { abs($0.changeStart - 200) <= 3 })
    }

    @Test("Determinism: two runs are equal, and a tracker fed row by row equals the whole run")
    func determinism() {
        let rows = Self.rows(nights: 500, seed: 17, rhrStep: (250, -3), missing: 0.2)
        let first = Shadow.run(rows: rows)
        #expect(first == Shadow.run(rows: rows))
        var tracker = Shadow.Tracker()
        var nights: [Shadow.Series: [Shadow.Night]] = [:]
        for (day, row) in rows.enumerated() {
            for night in tracker.advance(row: row, labels: row.labels, day: day) {
                nights[night.series, default: []].append(night)
            }
        }
        #expect(nights == first.nights)
        #expect(Shadow.method == "rd2-level-shift 1.0.0")
    }

    @Test("The declared settings are the design note's")
    func declaredSettings() {
        let s = Shadow.Settings.declared
        #expect(s.hazard == 1.0 / 180 && s.maximumHypotheses == 365 && s.warmUpNights == 28)
        #expect(s.priorKappa == 0.1 && s.priorAlpha == 2)
        #expect(s.rhrScaleFloor == 1.0 && s.rmssdScaleFloor == 0.06 && s.sdnnScaleFloor == 0.20)
        #expect(s.changeAges == 14...56 && s.probabilityThreshold == 0.5 && s.minimumSegmentNights == 7)
        #expect(s.referenceWindowRows == 28 && s.referenceMinimumNights == 14 && s.minimumShiftInSDs == 0.5)
        #expect(s.holdNights == 3 && s.restartAfterRowsWithoutData == 60)
        #expect(s.skippedLabels == [.exogenous, .transientImmune, .travel, .altitude, .feelingUnwell, .luteal])
    }
}
