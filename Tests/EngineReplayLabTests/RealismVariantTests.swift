import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// TS-6 realism variants (preregistration `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, approved by Roger
/// on 2 November 2026): the structural checks S1, S2, S4, S5 and S6 of section 9 on the smoke population, the declared constants
/// of section 3, and the Stage A check of section 3.6 (d) that the lab's assemblers keep a short night as the main sleep.
@Suite("TS-6 realism variants: production untouched, each variant changes only its quantities, fixed draws, determinism")
struct RealismVariantTests {

    static let smoke = ReplayConfiguration.smoke

    static func production(_ index: Int) -> SyntheticUser {
        SyntheticUser.generate(
            populationSeed: smoke.populationSeeds[0], userIndex: index, dayRange: smoke.dayRange, population: smoke.population
        )
    }

    static let users: [SyntheticUser] = (0..<smoke.usersPerSeed).map(production)

    // MARK: - Appended cases and streams (S1)

    @Test("The eleven data variants and streams 20–24 are appended; the existing cases keep their order and raw values")
    func appendedCases() {
        let all = ReplayScenario.DataVariant.allCases
        let existing: [ReplayScenario.DataVariant] = [
            .production, .unroundedRHR, .legacyAppleWindows, .noiseOnly, .hrvWander, .hrvWanderSinusoid, .appleWatch,
            .appleWatchFullWear, .appleWatchQuietRHR, .appleWatchQuietRespiration, .appleWatchWristTemperatureEverywhere,
            .appleWatchAllIdeal, .appleWatchLoadNone, .appleWatchLoadStrain, .appleWatchLoadColumn,
        ]
        #expect(Array(all.prefix(existing.count)) == existing)
        #expect(Array(all.dropFirst(existing.count)) == RealismVariant.dataVariants)
        #expect(existing.allSatisfy { RealismVariant($0) == nil })
        #expect(RealismVariant.dataVariants.allSatisfy { RealismVariant($0) != nil })
        #expect(RealismVariant.dataVariants.filter(\.isAppleWatch)
            == [.appleWatchRealismWear, .appleWatchRealismAll, .appleWatchRealismAllRealWear])
        #expect(RealismVariant.dataVariants.allSatisfy { $0.appleAblation == nil || $0.appleAblation == .baseline })
        let streams: [ReplaySeed.Stream] = [.realismWear, .realismAppleWear, .realismTails, .realismAppleTails, .realismSleep]
        #expect(streams.map(\.rawValue) == [20, 21, 22, 23, 24])
        #expect(Array(ReplaySeed.Stream.allCases.suffix(5)) == streams)
        #expect(ReplaySeed.Stream.appleLoad.rawValue == 19)
    }

    @Test("Production and every existing data variant read the production person (S1)")
    func productionPersonUnchanged() {
        for user in Self.users.prefix(3) {
            for data in ReplayScenario.DataVariant.allCases where RealismVariant(data) == nil {
                #expect(user.realized(for: data) == user)
            }
            #expect(user.realism == nil)
        }
    }

    // MARK: - S2: each variant changes only its quantities

    /// The quantities each WHOOP variant may change in the latent observation (section 3 and what the model derives from them).
    static let allowedObservation: [ReplayScenario.DataVariant: Set<String>] = [
        .realismWear: ["isRecorded"],
        .realismTails: ["hrvRMSSD", "respiratoryRate", "skinTemp"],
        .realismHRVNoise: ["hrvRMSSD"],
        .realismSkinTemperature: ["skinTemp"],
        .realismSleep: ["onset", "sleepEnd", "totalSleepMinutes", "remMinutes", "slowWaveMinutes", "restingHeartRate", "hrvRMSSD"],
        .realismSleepWeekend: [
            "onset", "sleepEnd", "totalSleepMinutes", "remMinutes", "slowWaveMinutes", "restingHeartRate", "hrvRMSSD",
            "respiratoryRate", "skinTemp", "spo2",
        ],
    ]

    static func observationFields(_ o: NightObservation) -> [String: String] {
        [
            "isRecorded": "\(o.isRecorded)", "isRecoveryUnscored": "\(o.isRecoveryUnscored)",
            "onset": "\(o.onset.timeIntervalSince1970.bitPattern)", "sleepEnd": "\(o.sleepEnd.timeIntervalSince1970.bitPattern)",
            "totalSleepMinutes": "\(o.totalSleepMinutes.bitPattern)", "remMinutes": "\(o.remMinutes.bitPattern)",
            "slowWaveMinutes": "\(o.slowWaveMinutes.bitPattern)", "awakeMinutes": "\(o.awakeMinutes.bitPattern)",
            "respiratoryRate": "\(o.respiratoryRate.bitPattern)", "restingHeartRate": "\(o.restingHeartRate.bitPattern)",
            "hrvRMSSD": "\(o.hrvRMSSD.bitPattern)", "spo2": "\(o.spo2.map(\.bitPattern) as Any)",
            "skinTemp": "\(o.skinTemp.map(\.bitPattern) as Any)", "strain": "\(o.strain.bitPattern)",
            "steps": "\(o.steps.map(\.bitPattern) as Any)", "walkingSpeed": "\(o.walkingSpeed.map(\.bitPattern) as Any)",
            "vo2Max": "\(o.vo2Max.map(\.bitPattern) as Any)", "standHours": "\(o.standHours.map(\.bitPattern) as Any)",
            "hasNap": "\(o.hasNap)", "timezoneOffsetSeconds": "\(o.timezoneOffsetSeconds)",
        ]
    }

    @Test("S2: every observation field a WHOOP variant does not name equals production bit for bit, and the named ones move")
    func observationsChangeOnlyNamedFields() {
        for (data, allowed) in Self.allowedObservation.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            var moved: Set<String> = []
            for user in Self.users {
                let production = PhysiologyModel.observe(user: user, effects: [], data: .production)
                let variant = PhysiologyModel.observe(user: user, effects: [], data: data)
                #expect(production.count == variant.count)
                for (p, v) in zip(production, variant) {
                    let pf = Self.observationFields(p)
                    let vf = Self.observationFields(v)
                    for key in pf.keys where pf[key] != vf[key] {
                        moved.insert(key)
                    }
                }
            }
            #expect(moved.isSubset(of: allowed), "\(data.rawValue) moved \(moved.subtracting(allowed).sorted())")
            #expect(!moved.isEmpty, "\(data.rawValue) moved nothing")
        }
    }

    @Test("S2: traits and plans change only in the named parameters; per-person maps keep the person's rank")
    func traitsAndPlansChangeOnlyNamedFields() {
        for user in Self.users {
            let levels = RealismGateRecord.levels
            let v1 = user.realized(for: .realismWear)
            #expect(v1.traits == user.traits)
            #expect(zip(v1.nights, user.nights).allSatisfy { $0.replacing(isRecorded: $1.isRecorded, drinks: nil, noise: $0.noise) == $1 })
            let firstNightsWorn = v1.nights.prefix(LifePlanner.forcedWornNights).allSatisfy { $0.isRecorded }
            #expect(firstNightsWorn)
            let v2 = user.realized(for: .realismTails)
            #expect(v2.traits == user.traits)
            #expect(zip(v2.nights, user.nights).allSatisfy { $0.replacing(isRecorded: nil, drinks: nil, noise: $1.noise) == $1 })
            #expect(zip(v2.nights, user.nights).allSatisfy { $0.noise.rhr == $1.noise.rhr && $0.noise.totalSleep == $1.noise.totalSleep })
            let v3 = user.realized(for: .realismHRVNoise)
            #expect(v3.nights == user.nights)
            #expect(v3.traits.physiology.lnRMSSDSD
                == RealismModel.remap(user.traits.physiology.lnRMSSDSD, 0.10...0.20, levels.hrvSDRange))
            #expect(v3.traits.sleep == user.traits.sleep && v3.traits.lifestyle == user.traits.lifestyle)
            let v4 = user.realized(for: .realismSkinTemperature)
            #expect(zip(v4.nights, user.nights).allSatisfy { $0.replacing(isRecorded: nil, drinks: nil, noise: $1.noise) == $1 })
            #expect((0.38...0.56).contains(v4.traits.physiology.skinTempSD))
            #expect((0.10...0.30).contains(v4.traits.physiology.skinTempPhi))
            let v6 = user.realized(for: .realismSleepWeekend)
            #expect(zip(v6.nights, user.nights).allSatisfy { $0.replacing(isRecorded: nil, drinks: $1.drinks, noise: $0.noise) == $1 })
            #expect((1.2...2.5).contains(v6.traits.lifestyle.weekendDrinkingMultiplier))
            #expect(v6.traits.lifestyle.drinkingNightsPerWeek == user.traits.lifestyle.drinkingNightsPerWeek)
            #expect((-45...210).contains(v6.traits.sleep.habitualOnsetMinutes))
            #expect((45...80).contains(v6.traits.sleep.onsetSD))
            #expect(v6.traits.sleep.totalSleepMean == user.traits.sleep.totalSleepMean)
        }
        // A rank-keeping map: the lowest and highest production draws stay the lowest and highest.
        let order = Self.users.sorted { $0.traits.sleep.onsetSD < $1.traits.sleep.onsetSD }.map(\.traits.userIndex)
        let mapped = Self.users.map { $0.realized(for: .realismSleep) }
            .sorted { $0.traits.sleep.onsetSD < $1.traits.sleep.onsetSD }.map(\.traits.userIndex)
        #expect(order == mapped)
    }

    @Test("S2: V6 drinks keep the count on nights that drink under both multipliers; weekly drinking nights unchanged in expectation")
    func drinkingKeepsCounts() {
        for user in Self.users {
            let v6 = user.realized(for: .realismSleepWeekend)
            for (p, v) in zip(user.nights, v6.nights) where p.drinks > 0 && v.drinks > 0 {
                #expect(p.drinks == v.drinks)
            }
            let l = v6.traits.lifestyle
            let base = l.drinkingNightsPerWeek / (5 + 2 * l.weekendDrinkingMultiplier)
            #expect(abs(base * (5 + 2 * l.weekendDrinkingMultiplier) - l.drinkingNightsPerWeek) < 1e-12)
            // Production's own draws reproduce production's drinks (the G6 recomputation is the same formula).
            for plan in user.nights {
                #expect(RealismModel.drinksTonight(plan: plan, lifestyle: user.traits.lifestyle) == plan.drinks)
            }
        }
    }

    @Test("S2: on the Apple path G1 changes only which nights are worn; a worn night's readings are production's")
    func appleWearOnly() {
        for user in Self.users {
            let profile = AppleDeviceProfile.sample(user: user)
            let latent = PhysiologyModel.observe(user: user, effects: [], data: .appleWatch)
            let production = AppleReadingModel.readings(user: user, observations: latent, effects: [], profile: profile)
            let v1a = user.realized(for: .appleWatchRealismWear)
            let variantLatent = PhysiologyModel.observe(user: v1a, effects: [], data: .appleWatchRealismWear)
            // The latent person is production's; only the WHOOP wear flag (unused on the Apple path) moves.
            for (p, v) in zip(latent, variantLatent) {
                var pf = Self.observationFields(p)
                var vf = Self.observationFields(v)
                pf["isRecorded"] = nil
                vf["isRecorded"] = nil
                #expect(pf == vf)
            }
            let variant = AppleReadingModel.readings(user: v1a, observations: variantLatent, effects: [], profile: profile)
            for (p, v) in zip(production, variant) {
                guard let p, let v else { continue }
                #expect(p.sleepRHR == v.sleepRHR && p.rmssd == v.rmssd && p.sdnn == v.sdnn && p.respiratoryRate == v.respiratoryRate)
                #expect(p.totalSleepMinutes == v.totalSleepMinutes && p.remMinutes == v.remMinutes && p.spo2 == v.spo2)
                if let pt = p.wristTemperature, let vt = v.wristTemperature { #expect(pt == vt) }
            }
            // The worn nights are the variant's wear process, shared long gaps included.
            let wear = RealismModel.wearProcess(user: user, levels: RealismGateRecord.levels)
            #expect(variant.map { $0 != nil } == wear.appleWorn)
            #expect(v1a.nights.map(\.isRecorded) == wear.whoopRecorded)
            #expect(zip(wear.longGap, wear.appleWorn).allSatisfy { !$0 || !$1 })
            #expect(zip(wear.longGap, wear.whoopRecorded).allSatisfy { !$0 || !$1 })
        }
    }

    // MARK: - S4: fixed draw counts

    @Test("S4: every new stream takes a fixed number of draws per person and per night, whatever is drawn")
    func fixedDrawCounts() {
        let nights = 37
        func advanced(_ seed: UInt64, uniforms: Int) -> SeededGenerator {
            var g = SeededGenerator(seed: seed)
            for _ in 0..<uniforms { _ = g.nextUnitOpen() }
            return g
        }
        for seed: UInt64 in [1, 2, 3] {
            var g = SeededGenerator(seed: seed)
            var a = SeededGenerator(seed: seed &+ 100)
            _ = RealismModel.wearDraws(generator: &g, appleGenerator: &a, nights: nights)
            #expect(g == advanced(seed, uniforms: 1 + 3 * nights))
            #expect(a == advanced(seed &+ 100, uniforms: nights))
            var s = SeededGenerator(seed: seed)
            _ = RealismModel.shortNightDraws(generator: &s, nights: nights)
            #expect(s == advanced(seed, uniforms: 1 + 2 * nights))
            // 24 Gaussians a night for every ν among the levels.
            for degrees in [(3, 3, 4), (4, 4, 6), (6, 6, 8)] {
                var t = SeededGenerator(seed: seed)
                var reference = SeededGenerator(seed: seed)
                for _ in 0..<nights {
                    _ = RealismModel.tailScales(generator: &t, degrees: degrees)
                    for _ in 0..<24 { _ = reference.nextGaussian() }
                }
                #expect(t == reference)
            }
        }
    }

    @Test("S4: a variant's later nights do not depend on its levels' outcomes: the same draws under every level")
    func drawsIndependentOfLevels() throws {
        let user = Self.users[1]
        var stronger = RealismLevels()
        stronger.intermittentShare = .stronger
        stronger.shortMissScale = .stronger
        stronger.whoopPersistence = .stronger
        let a = RealismModel.wearProcess(user: user, levels: .primary)
        let b = RealismModel.wearProcess(user: user, levels: stronger)
        #expect(a.whoopRecorded.count == b.whoopRecorded.count)
        // G2: the same nightly Gaussians make the scales; only ν chooses how many of them enter.
        var g1 = SeededGenerator(seed: 9)
        var g2 = SeededGenerator(seed: 9)
        let s1 = RealismModel.tailScales(generator: &g1, degrees: (4, 4, 6))
        let s2 = RealismModel.tailScales(generator: &g2, degrees: (8, 8, 8))
        #expect(g1 == g2)
        #expect(s1.0 != s2.0)
        #expect(try RealismLevels(spec: "g1.s=stronger,g1.c=stronger,g1.qs=stronger") == stronger)
    }

    // MARK: - S5 and S6

    @Test("S5: V7r's null equals V7's and V7ar's null equals V7a's bit for bit; S6: two runs are identical")
    func realWearNullEqualsForcedWearNull() {
        for user in Self.users.prefix(1) {
            func run(_ data: ReplayScenario.DataVariant) -> UserRunTrace {
                var memo = CalibrationMemo()
                return UserReplay.run(
                    user: user, scenario: ReplayScenario(effects: .none, data: data), effects: [], calibrationSimulations: 200,
                    memo: &memo
                )
            }
            let v7 = run(.realismAll)
            let v7r = run(.realismAllRealWear)
            #expect(v7.days == v7r.days && v7.rows == v7r.rows)
            #expect(v7.days == run(.realismAll).days)
            let v7a = run(.appleWatchRealismAll)
            let v7ar = run(.appleWatchRealismAllRealWear)
            #expect(v7a.days == v7ar.days && v7a.rows == v7ar.rows)
        }
    }

    @Test("Real wear: around injected clusters V7r leaves the plan's missed nights missing, V7 forces them worn")
    func realWearNotForced() {
        var forcedDiffers = false
        for user in Self.users {
            let v7 = user.realized(for: .realismAll)
            let effects = EffectSchedule.effects(for: .acute, user: v7)
            let forced = PhysiologyModel.observe(user: v7, effects: effects, data: .realismAll)
            let real = PhysiologyModel.observe(user: user.realized(for: .realismAllRealWear), effects: effects, data: .realismAllRealWear)
            for effect in effects {
                guard let window = effect.forcedWornNights else { continue }
                for night in window where forced.indices.contains(night) {
                    #expect(forced[night].isRecorded)
                    #expect(real[night].isRecorded == v7.nights[night].isRecorded)
                    if !real[night].isRecorded { forcedDiffers = true }
                }
            }
        }
        #expect(forcedDiffers, "the smoke population has a missed night inside some cluster's window")
    }

    @Test("S6: building a variant is a pure function of (seed, user, variant, levels); the realism replay runs in parallel as in sequence")
    func determinism() async {
        for data in RealismVariant.dataVariants {
            #expect(Self.users[2].realized(for: data) == Self.production(2).realized(for: data))
        }
        var configuration = Self.smoke
        configuration.usersPerSeed = 2
        configuration.calibrationSimulations = 200
        let arms = [
            RealismReplay.Arm(id: "P", data: .production, effects: [.none, .acute]),
            RealismReplay.Arm(id: "V1", data: .realismWear, effects: [.none, .acute]),
            RealismReplay.Arm(id: "V1a", data: .appleWatchRealismWear, effects: [.none, .acute]),
        ]
        configuration.scenarios = arms.flatMap(\.scenarios)
        let sequential = RealismReplay.runSequentially(configuration, arms: arms)
        let parallel = await RealismReplay.run(configuration, arms: arms)
        #expect(sequential == parallel)
        let report = ReplayReport.realismMarkdown(sequential, command: "test", section: .realism)
        #expect(report.contains("### 40.Ω.") && report.contains("### 40.B.") && report.contains("### 40.AG."))
    }

    // MARK: - The gate's record (section 4.5 item 6)

    @Test("The gate's record: its levels, the variants that passed, V7's mechanisms and the arms each preset runs")
    func gateRecord() throws {
        let record = try #require(RealismGateRecord.current)
        #expect(record.levels.description == "g1.s=stronger")
        #expect(record.combinedMechanisms == [.hrvNoise, .skinTemperature, .sleep, .weekendDrinking])
        #expect(RealismVariant(.realismAll)?.mechanisms == record.combinedMechanisms)
        // A real-wear variant follows its forced-wear twin.
        #expect(record.passed.contains(.realismAll) == record.passed.contains(.realismAllRealWear))
        #expect(record.passed.contains(.appleWatchRealismAll) == record.passed.contains(.appleWatchRealismAllRealWear))
        #expect(record.passed.isSubset(of: Set(RealismVariant.dataVariants)))
        let full = RealismReplay.split(RealismReplay.Preset.full.arms, record: record)
        #expect(full.run.map(\.id) == ["P", "V3", "V4", "V5", "V6", "V7", "V7r"])
        #expect(full.notRun.map(\.id) == ["V1", "V2"])
        let apple = RealismReplay.split(RealismReplay.Preset.apple.arms, record: record)
        #expect(apple.run.map(\.id) == ["P", "V7", "P-Apple", "V1a"])
        #expect(apple.notRun.map(\.id) == ["V7a", "V7ar"])
        #expect(Set(record.statistics.keys) == Set(RealismVariant.dataVariants.compactMap { RealismVariant($0)?.id }))
    }

    // MARK: - Declared constants (section 3)

    @Test("G1: the long-gap length is 8 + truncated geometric (p 0.158, ≤ 21): E[L] ≈ 12.82, P(L ≥ 15) ≈ 0.284; hazards 0.0702 and 0.00083")
    func longGapConstants() {
        var mean = 0.0
        var atLeast15 = 0.0
        var previous = 0.0
        let q = 1 - RealismModel.longGapGeometricP
        var tail = 1.0
        for _ in 0...21 { tail *= q }
        var power = 1.0
        var total = 0.0
        for extra in 0...21 {
            let probability = RealismModel.longGapGeometricP * power / (1 - tail)
            total += probability
            mean += Double(8 + extra) * probability
            if 8 + extra >= 15 { atLeast15 += probability }
            // Inverse CDF: just inside this length's interval gives this length.
            #expect(RealismModel.longGapLength(previous + probability / 2) == 8 + extra)
            previous += probability
            power *= q
        }
        #expect(abs(total - 1) < 1e-12)
        #expect(abs(mean - RealismModel.longGapExpectedLength) < 0.01)
        #expect(abs(atLeast15 - 0.284) < 0.001)
        #expect(RealismModel.longGapLength(1e-12) == 8)
        #expect(RealismModel.longGapLength(1 - 1e-12) == 29)
        func hazard(_ perYear: Double) -> Double {
            let g = perYear / 365.25
            return g / (1 - g * RealismModel.longGapExpectedLength)
        }
        #expect(abs(hazard(RealismModel.intermittentGapsPerYear) - 0.0702) < 0.0001)
        #expect(abs(hazard(RealismModel.steadyGapsPerYear) - 0.00083) < 0.000005)
    }

    @Test("Levels: the declared tables and the --levels grammar")
    func levelsTables() throws {
        let primary = RealismLevels.primary
        #expect(primary.description == "primary")
        let g1: [Double] = [
            primary.intermittentShareValue, primary.shortMissScaleValue, primary.whoopPersistenceValue, primary.applePersistenceValue,
        ]
        let expectedG1: [Double] = [0.15, 1.0, 0.35, 0.40]
        #expect(g1 == expectedG1)
        let degrees: [Int] = [primary.hrvTailDegrees, primary.respiratoryTailDegrees, primary.skinTailDegrees]
        let expectedDegrees: [Int] = [4, 4, 6]
        #expect(degrees == expectedDegrees)
        #expect(primary.appleLnRMSSDNoiseSD == 0.12 && primary.appleWristNoiseSD == 0.25)
        let spec = "g2.skin=weaker,g5.a=weaker,apple.wrist=alternative"
        let levels = try RealismLevels(spec: spec)
        #expect(levels.description == spec)
        #expect(levels.skinTailDegrees == 8 && levels.weekendDelayRange == 0...60 && levels.appleWristNoiseSD == 0.15)
        #expect(try RealismLevels(spec: "primary") == .primary)
        #expect(throws: RealismLevels.SpecError.self) { try RealismLevels(spec: "g9.x=weaker") }
        #expect(RealismModel.remap(20, 20...40, 45...80) == 45 && RealismModel.remap(40, 20...40, 45...80) == 80)
    }

    // MARK: - Stage A check of section 3.6 (d)

    @Test("G5: a short night (60–180 min) stays the night's main sleep in the lab's WHOOP and Apple assemblers")
    func shortNightIsMainSleep() throws {
        var checkedWhoop = false
        var checkedApple = false
        for user in Self.users {
            let v5 = user.realized(for: .realismAll)
            guard let rule = v5.realism?.sleep else { continue }
            let observations = PhysiologyModel.observe(user: v5, effects: [], data: .realismAll)
            let records = RecordAssembler.assemble(user: v5, observations: observations, data: .realismAll)
            let mainSleeps = MainSleepIndex(sleeps: records.sleeps)
            for night in rule.shortNights.keys.sorted() where observations[night].isRecorded {
                #expect(observations[night].totalSleepMinutes < 180 && observations[night].totalSleepMinutes >= 60)
                let cycleID = CycleID("sim-\(v5.traits.userIndex)-\(night)")
                guard let cycle = records.cycles.first(where: { $0.cycleID == cycleID }) else { continue }
                let main = mainSleeps.mainSleep(for: cycle, recovery: records.recoveries[cycleID])
                #expect(main?.isNap == false)
                #expect(main?.totalSleepTime == observations[night].totalSleepMinutes * 60)
                checkedWhoop = true
            }
            let appleObservations = PhysiologyModel.observe(user: v5, effects: [], data: .appleWatchRealismAll)
            let apple = AppleRecordAssembler.assemble(user: v5, observations: appleObservations, effects: [])
            let appleMain = MainSleepIndex(sleeps: apple.records.sleeps)
            for (cycleID, night) in apple.records.nightByCycle where rule.shortNights[night] != nil {
                guard let reading = apple.readings[night], reading.totalSleepMinutes < 180,
                      let cycle = apple.records.cycles.first(where: { $0.cycleID == cycleID }) else { continue }
                let main = appleMain.mainSleep(for: cycle, recovery: apple.records.recoveries[cycleID])
                #expect(main?.isNap == false)
                #expect(main?.totalSleepTime == reading.totalSleepMinutes * 60)
                checkedApple = true
            }
        }
        #expect(checkedWhoop && checkedApple)
        // Reported to Roger, not changed here: on a phone, `SleepSessionBuilder` keeps a main sleep only from 3 hours asleep, so a
        // short Apple Watch night would not be a night at all (preregistration section 3.6 (d) expected the opposite).
        #expect(SleepSessionBuilder.minimumMainSleep == 3 * 3600)
    }
}
