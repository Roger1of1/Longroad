import Foundation
import ModelEngine

/// What a realism variant carries beyond the person's traits and nightly plans (`SyntheticUser.realism`): the parts that
/// `PhysiologyModel` and `AppleReadingModel` read and that have no field in the production model.
public struct RealismOverlay: Sendable, Equatable {
    /// The variant's id (V1 … V7ar) and mechanisms, and the levels it was built with.
    public let variantID: String
    public let mechanisms: Set<RealismMechanism>
    public let levels: RealismLevels
    /// Wear forced for three nights either side of each injected cluster (as in production); false for V7r and V7ar.
    public let forcedWear: Bool
    /// G1 on the Apple path: whether each night is worn (nil without G1, where production's stream-17 draw decides).
    public let appleWorn: [Bool]?
    /// G5's sleep rule (nil without G5).
    public let sleep: SleepRule?
    /// G2 on the Apple path: per night, the Student-t scales of Apple's device noise (nil without G2).
    public let appleTails: [TailScales]?
    /// Apple's device-noise SDs for ln RMSSD and wrist temperature (production's, or V7a's declared alternatives).
    public let appleLnRMSSDNoiseSD: Double
    public let appleWristTemperatureNoiseSD: Double

    /// G5 (section 3.6): the share of a workday-eve onset deviation taken from or added to sleep (both ways; 0.15 on other
    /// nights), and the short nights (night → total sleep, minutes, U(60, 180)).
    public struct SleepRule: Sendable, Equatable {
        public let workdayShare: Double
        public let shortNights: [Int: Double]
    }

    /// Per-night multipliers of three unit-variance Gaussians that make them unit-variance Student-t (G2).
    public struct TailScales: Sendable, Equatable {
        public let lnRMSSD: Double
        public let respiratory: Double
        public let wristTemperature: Double
    }
}

extension SyntheticUser {

    /// The person a data variant reads: the production person itself for production and every existing data variant, and the
    /// realism variant built from it for the eleven realism data variants (at the gate's levels, `RealismGateRecord.levels`).
    /// Idempotent: a person already built for a realism variant is returned as is.
    public func realized(for data: ReplayScenario.DataVariant) -> SyntheticUser {
        guard realism == nil, let variant = RealismVariant(data) else { return self }
        return RealismModel.apply(self, variant: variant, levels: RealismGateRecord.levels)
    }
}

/// The TS-6 realism variants built from the production person (preregistration
/// `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, section 3, approved by Roger on 2 November 2026).
///
/// Conventions (section 3.1): for a given (population seed, user) every production draw is the same. A changed per-person
/// parameter is the person's own production draw mapped linearly onto the new interval (rank kept, no random number added); a
/// changed nightly quantity reuses that night's production draws (`NightRawDraws`); new random numbers come only from streams
/// 20–24, each with a fixed number of draws per person and per night whatever the outcome, and only through `nextUnitOpen()` and
/// `nextGaussian()`. Nothing here changes what production computes.
public enum RealismModel {

    /// G5: the lower clamp of total sleep (production 180 minutes), in `PhysiologyModel` and `AppleReadingModel`.
    public static let minimumSleepMinutes = 60.0
    /// G1 (section 3.2): long gaps per year for intermittent and steady wearers, the expected length E[L] that makes λ the
    /// realised rate, and L = 8 + X with X truncated geometric on 0…21 (p = 0.158).
    static let intermittentGapsPerYear = 13.5
    static let steadyGapsPerYear = 0.3
    static let longGapExpectedLength = 12.82
    static let longGapMinimum = 8
    static let longGapGeometricP = 0.158
    static let longGapMaximumExtra = 21
    /// G1: each class's expected long-gap share ℓ (section 3.2), for the Apple short-miss share.
    static let intermittentGapShare = 0.474
    static let steadyGapShare = 0.0105
    /// G2: Gaussians per channel and night on streams 22 and 23 (the largest ν among the levels), and the clamp |e'| ≤ 6.
    static let tailDrawsPerChannel = 8
    static let tailClamp = 6.0

    /// The variant person (section 3): `variant`'s mechanisms at `levels`, on top of the production person `user`.
    public static func apply(_ user: SyntheticUser, variant: RealismVariant, levels: RealismLevels) -> SyntheticUser {
        let mechanisms = variant.mechanisms
        let traits = user.traits
        let days = user.nights.count
        let production = traits.physiology

        // —— Per-person parameters: linear maps of the production draws ——
        let lnRMSSDSD = mechanisms.contains(.hrvNoise)
            ? remap(production.lnRMSSDSD, 0.10...0.20, levels.hrvSDRange) : production.lnRMSSDSD
        let skinTempSD = mechanisms.contains(.skinTemperature)
            ? remap(production.skinTempSD, 0.15...0.30, levels.skinSDRange) : production.skinTempSD
        let skinTempPhi = mechanisms.contains(.skinTemperature)
            ? remap(production.skinTempPhi, 0.3...0.6, levels.skinPhiRange) : production.skinTempPhi
        let physiology = UserTraits.Physiology(
            rhrMean: production.rhrMean, rhrSD: production.rhrSD, rhrPhi: production.rhrPhi,
            lnRMSSDMean: production.lnRMSSDMean, lnRMSSDSD: lnRMSSDSD, lnRMSSDPhi: production.lnRMSSDPhi,
            hrvRHRCorrelation: production.hrvRHRCorrelation,
            respiratoryMean: production.respiratoryMean, respiratorySD: production.respiratorySD,
            respiratoryPhi: production.respiratoryPhi,
            skinTempMean: production.skinTempMean, skinTempSD: skinTempSD, skinTempPhi: skinTempPhi,
            spo2Mean: production.spo2Mean, spo2SD: production.spo2SD,
            trainingRHR: production.trainingRHR, trainingLnRMSSD: production.trainingLnRMSSD,
            hotNightRHR: production.hotNightRHR, hotNightSkinTemp: production.hotNightSkinTemp
        )
        let s = traits.sleep
        let sleepOn = mechanisms.contains(.sleep)
        let sleep = UserTraits.Sleep(
            habitualOnsetMinutes: sleepOn ? remap(s.habitualOnsetMinutes, -60...75, levels.habitualOnsetRange) : s.habitualOnsetMinutes,
            onsetSD: sleepOn ? remap(s.onsetSD, 20...40, levels.onsetSDRange) : s.onsetSD,
            weekendOnsetDelay: sleepOn ? remap(s.weekendOnsetDelay, 20...80, levels.weekendDelayRange) : s.weekendOnsetDelay,
            totalSleepMean: s.totalSleepMean,
            totalSleepSD: sleepOn ? remap(s.totalSleepSD, 30...50, levels.durationSDRange) : s.totalSleepSD,
            weekendExtraSleep: sleepOn ? remap(s.weekendExtraSleep, 0...45, levels.lieInRange) : s.weekendExtraSleep,
            awakeMean: s.awakeMean, remFraction: s.remFraction, slowWaveMean: s.slowWaveMean, slowWaveSD: s.slowWaveSD,
            lateNightProbability: s.lateNightProbability
        )
        let l = traits.lifestyle
        let drinkingOn = mechanisms.contains(.weekendDrinking)
        let lifestyle = UserTraits.Lifestyle(
            drinkingNightsPerWeek: l.drinkingNightsPerWeek,
            weekendDrinkingMultiplier: drinkingOn
                ? remap(l.weekendDrinkingMultiplier, 2...4, levels.drinkingMultiplierRange) : l.weekendDrinkingMultiplier,
            drinksPerOccasion: l.drinksPerOccasion, trainingWeekdays: l.trainingWeekdays, heavySessionShare: l.heavySessionShare,
            tripsPerYear: l.tripsPerYear, hotNightProbability: l.hotNightProbability, napProbability: l.napProbability
        )
        let newTraits = traits.replacing(physiology: physiology, sleep: sleep, lifestyle: lifestyle)

        // —— Nightly noise: G2's Student-t innovations and G4's φ, from the night's production innovations ——
        var lnRMSSDSeries: [Double]?
        var respiratorySeries: [Double]?
        var skinSeries: [Double]?
        let raw = user.nights.map(\.draws)
        if mechanisms.contains(.tails) {
            var g = SeededGenerator(seed: ReplaySeed.derive(population: traits.populationSeed, user: traits.userIndex, stream: .realismTails))
            var hrv: [Double] = []
            var respiratory: [Double] = []
            var skin: [Double] = []
            hrv.reserveCapacity(days)
            respiratory.reserveCapacity(days)
            skin.reserveCapacity(days)
            for night in 0..<days {
                let scales = tailScales(
                    generator: &g, degrees: (levels.hrvTailDegrees, levels.respiratoryTailDegrees, levels.skinTailDegrees)
                )
                hrv.append(tailed(raw[night].innovationHRV, scale: scales.0))
                respiratory.append(tailed(raw[night].innovationRespiratory, scale: scales.1))
                skin.append(tailed(raw[night].innovationSkinTemp, scale: scales.2))
            }
            // The part of the HRV innovation shared with RHR stays Gaussian (section 3.3), as `LifePlanner` composes it.
            let rho = production.hrvRHRCorrelation
            let hrvInnovations = zip(raw, hrv).map { rho * $0.innovationRHR + (1 - rho * rho).squareRoot() * $1 }
            lnRMSSDSeries = LifePlanner.ar1(hrvInnovations, phi: production.lnRMSSDPhi)
            respiratorySeries = LifePlanner.ar1(respiratory, phi: production.respiratoryPhi)
            skinSeries = LifePlanner.ar1(skin, phi: skinTempPhi)
        } else if mechanisms.contains(.skinTemperature) {
            skinSeries = LifePlanner.ar1(raw.map(\.innovationSkinTemp), phi: skinTempPhi)
        }

        // —— G1: wear ——
        let wear = mechanisms.contains(.wear) ? wearProcess(user: user, levels: levels) : nil

        // —— G6: the night's drinks under the new weekend multiplier ——
        let drinks: [Int]? = drinkingOn
            ? user.nights.map { drinksTonight(plan: $0, lifestyle: lifestyle) }
            : nil

        // —— G5: the sleep rule and short nights ——
        var sleepRule: RealismOverlay.SleepRule?
        if sleepOn {
            var g = SeededGenerator(seed: ReplaySeed.derive(population: traits.populationSeed, user: traits.userIndex, stream: .realismSleep))
            let draws = shortNightDraws(generator: &g, nights: days)
            let probability = levels.shortNightUpper * draws.person
            var short: [Int: Double] = [:]
            for (night, draw) in draws.nights.enumerated() where draw.short < probability {
                short[night] = minimumSleepMinutes + 120 * draw.length
            }
            sleepRule = RealismOverlay.SleepRule(workdayShare: levels.workdayShareValue, shortNights: short)
        }

        // —— G2 on the Apple path: Student-t device noise ——
        var appleTails: [RealismOverlay.TailScales]?
        if mechanisms.contains(.tails) {
            var g = SeededGenerator(seed: ReplaySeed.derive(
                population: traits.populationSeed, user: traits.userIndex, stream: .realismAppleTails
            ))
            appleTails = (0..<days).map { _ in
                let scales = tailScales(
                    generator: &g, degrees: (levels.hrvTailDegrees, levels.respiratoryTailDegrees, levels.skinTailDegrees)
                )
                return RealismOverlay.TailScales(lnRMSSD: scales.0, respiratory: scales.1, wristTemperature: scales.2)
            }
        }

        let nights = user.nights.indices.map { night -> NightPlan in
            let plan = user.nights[night]
            let noise = plan.noise.replacing(
                lnRMSSD: lnRMSSDSeries?[night], respiratoryRate: respiratorySeries?[night], skinTemp: skinSeries?[night]
            )
            return plan.replacing(isRecorded: wear?.whoopRecorded[night], drinks: drinks?[night], noise: noise)
        }
        // The Apple device-noise settings belong to the combined variants only (sections 3.4 and 3.5).
        let combined = variant.id.hasPrefix("V7")
        let overlay = RealismOverlay(
            variantID: variant.id, mechanisms: mechanisms, levels: levels, forcedWear: variant.forcedWear,
            appleWorn: wear?.appleWorn, sleep: sleepRule, appleTails: appleTails,
            appleLnRMSSDNoiseSD: combined ? levels.appleLnRMSSDNoiseSD : AppleMeasurementParameters.lnRMSSDNoiseSD,
            appleWristTemperatureNoiseSD: combined
                ? levels.appleWristNoiseSD : AppleMeasurementParameters.wristTemperatureNoiseSD
        )
        return SyntheticUser(traits: newTraits, nights: nights, cycles: user.cycles, realism: overlay)
    }

    // MARK: - Per-person maps

    /// "U(a, b) → U(c, d)": x' = c + (x − a)·(d − c)/(b − a) (section 3.1).
    static func remap(_ x: Double, _ from: ClosedRange<Double>, _ to: ClosedRange<Double>) -> Double {
        to.lowerBound + (x - from.lowerBound) * (to.upperBound - to.lowerBound) / (from.upperBound - from.lowerBound)
    }

    // MARK: - G1

    struct Wear: Sendable, Equatable {
        let whoopRecorded: [Bool]
        let appleWorn: [Bool]
        /// The long-gap nights (shared by both paths) and whether the person is an intermittent wearer.
        let longGap: [Bool]
        let intermittent: Bool
    }

    /// G1 (section 3.2): the wear class, the long gaps shared by both paths (stream 20), the WHOOP short-miss chain (stream 20)
    /// and the Apple short-miss chain (stream 21). Stream 20 takes 1 uniform per person and 3 per night; stream 21 1 per night.
    static func wearProcess(user: SyntheticUser, levels: RealismLevels) -> Wear {
        let traits = user.traits
        let days = user.nights.count
        var g = SeededGenerator(seed: ReplaySeed.derive(population: traits.populationSeed, user: traits.userIndex, stream: .realismWear))
        var a = SeededGenerator(seed: ReplaySeed.derive(population: traits.populationSeed, user: traits.userIndex, stream: .realismAppleWear))
        let draws = wearDraws(generator: &g, appleGenerator: &a, nights: days)
        let intermittent = draws.person < levels.intermittentShareValue
        let perNight = (intermittent ? intermittentGapsPerYear : steadyGapsPerYear) / 365.25
        let hazard = perNight / (1 - perNight * longGapExpectedLength)
        // WHOOP: m_s = c·(0.02 + 0.25·u²), u = the production `nightMissProbability` U(0.02, 0.10) mapped onto [0, 1).
        let rank = (traits.wear.nightMissProbability - 0.02) / (0.10 - 0.02)
        let whoopShare = levels.shortMissScaleValue * (0.02 + 0.25 * rank * rank)
        let qs = levels.whoopPersistenceValue
        let whoopEntry = whoopShare * (1 - qs) / (1 - whoopShare)
        // Apple: m_a = max(0.01, (1 − w − ℓ)/(1 − ℓ)), w = the production wear rate.
        let wearRate = AppleDeviceProfile.sample(user: user).wearRate
        let gapShare = intermittent ? intermittentGapShare : steadyGapShare
        let appleShare = max(0.01, (1 - wearRate - gapShare) / (1 - gapShare))
        let qa = levels.applePersistenceValue
        let appleEntry = appleShare * (1 - qa) / (1 - appleShare)

        var whoop = [Bool](repeating: true, count: days)
        var apple = [Bool](repeating: true, count: days)
        var longGap = [Bool](repeating: false, count: days)
        var gapLeft = 0
        var whoopMissed = false
        var appleMissed = false
        for night in 0..<days {
            let (uChain, uStart, uLength) = draws.nights[night]
            let uApple = draws.apple[night]
            var inGap = false
            if gapLeft > 0 {
                inGap = true
                gapLeft -= 1
            } else if night >= LifePlanner.forcedWornNights, uStart < hazard {
                inGap = true
                gapLeft = longGapLength(uLength) - 1
            }
            if inGap {
                longGap[night] = true
                whoop[night] = false
                apple[night] = false
                // A long gap ends in the worn state.
                whoopMissed = false
                appleMissed = false
                continue
            }
            if night < LifePlanner.forcedWornNights {
                whoopMissed = false
            } else {
                let entry = min(1, whoopEntry * (user.nights[night].isOnTrip ? 2 : 1))
                whoopMissed = uChain < (whoopMissed ? qs : entry)
                whoop[night] = !whoopMissed
            }
            appleMissed = uApple < (appleMissed ? qa : appleEntry)
            apple[night] = !appleMissed
        }
        return Wear(whoopRecorded: whoop, appleWorn: apple, longGap: longGap, intermittent: intermittent)
    }

    /// G1's draws, taken before any outcome is known (check S4): stream 20 one uniform per person (the wear class) and three
    /// per night (short-miss chain, long-gap start, long-gap length); stream 21 one per night (the Apple chain).
    static func wearDraws(
        generator g: inout SeededGenerator, appleGenerator a: inout SeededGenerator, nights: Int
    ) -> (person: Double, nights: [(Double, Double, Double)], apple: [Double]) {
        let person = g.nextUnitOpen()
        var perNight: [(Double, Double, Double)] = []
        var apple: [Double] = []
        perNight.reserveCapacity(nights)
        apple.reserveCapacity(nights)
        for _ in 0..<nights {
            let chain = g.nextUnitOpen()
            let start = g.nextUnitOpen()
            let length = g.nextUnitOpen()
            perNight.append((chain, start, length))
            apple.append(a.nextUnitOpen())
        }
        return (person, perNight, apple)
    }

    /// G5 (d)'s draws (check S4): stream 24 one uniform per person (the probability) and two per night (short, length).
    static func shortNightDraws(
        generator g: inout SeededGenerator, nights: Int
    ) -> (person: Double, nights: [(short: Double, length: Double)]) {
        let person = g.nextUnitOpen()
        var perNight: [(short: Double, length: Double)] = []
        perNight.reserveCapacity(nights)
        for _ in 0..<nights {
            let short = g.nextUnitOpen()
            let length = g.nextUnitOpen()
            perNight.append((short, length))
        }
        return (person, perNight)
    }

    /// L = 8 + X, X truncated geometric on 0…21 with p = 0.158, by inverse CDF from one uniform (only + and ×, no libm).
    static func longGapLength(_ u: Double) -> Int {
        let q = 1 - longGapGeometricP
        var tail = 1.0
        for _ in 0...longGapMaximumExtra { tail *= q }
        let normaliser = 1 - tail
        var power = 1.0
        var cumulative = 0.0
        for extra in 0...longGapMaximumExtra {
            cumulative += longGapGeometricP * power / normaliser
            if u < cumulative { return longGapMinimum + extra }
            power *= q
        }
        return longGapMinimum + longGapMaximumExtra
    }

    // MARK: - G2

    /// Three Student-t scales √((ν − 2)/W), W = z₁² + … + z_ν², from 24 Gaussians (8 per channel; a smaller ν uses the first ν).
    static func tailScales(generator g: inout SeededGenerator, degrees: (Int, Int, Int)) -> (Double, Double, Double) {
        var z: [Double] = []
        z.reserveCapacity(3 * tailDrawsPerChannel)
        for _ in 0..<(3 * tailDrawsPerChannel) {
            z.append(g.nextGaussian())
        }
        func scale(_ offset: Int, _ nu: Int) -> Double {
            var w = 0.0
            for index in offset..<(offset + nu) {
                w += z[index] * z[index]
            }
            return (Double(nu - 2) / w).squareRoot()
        }
        return (scale(0, degrees.0), scale(tailDrawsPerChannel, degrees.1), scale(2 * tailDrawsPerChannel, degrees.2))
    }

    /// A unit-variance Student-t value from the night's Gaussian innovation, clamped at |e'| ≤ 6.
    static func tailed(_ innovation: Double, scale: Double) -> Double {
        min(max(innovation * scale, -tailClamp), tailClamp)
    }

    // MARK: - G6

    /// The night's drinks under the variant's weekend multiplier, exactly as `NightDraws.draw` computes them from the night's
    /// production uniform and Gaussian: the weekly number of drinking nights is unchanged (the base probability is
    /// renormalised), and a night that drinks under both probabilities keeps its number of drinks.
    static func drinksTonight(plan: NightPlan, lifestyle: UserTraits.Lifestyle) -> Int {
        let isWeekendNight = plan.nightWeekday == 4 || plan.nightWeekday == 5
        let multiplier = lifestyle.weekendDrinkingMultiplier
        let base = lifestyle.drinkingNightsPerWeek / (5 + 2 * multiplier)
        let drinkProbability = min(
            0.9,
            base * (isWeekendNight ? multiplier : 1) * (plan.isHoliday ? 2.5 : 1) * (plan.isOnTrip ? 1.5 : 1)
        )
        let heavierNight = isWeekendNight || plan.isHoliday
        return plan.draws.uDrink < drinkProbability
            ? min(max(Int((lifestyle.drinksPerOccasion * (heavierNight ? 1.25 : 1) + plan.draws.zDrinks).rounded()), 1), 8)
            : 0
    }
}

extension UserTraits {
    /// The same person with three trait groups replaced (the realism variants' per-person maps).
    func replacing(physiology: Physiology, sleep: Sleep, lifestyle: Lifestyle) -> UserTraits {
        UserTraits(
            populationSeed: populationSeed, userIndex: userIndex, population: population, days: days, sex: sex,
            ageYears: ageYears, isRegularlyTrained: isRegularlyTrained, menstrual: menstrual, reproductive: reproductive,
            homeOffsetHours: homeOffsetHours, observesDST: observesDST, firstNightDayNumber: firstNightDayNumber,
            physiology: physiology, sleep: sleep, lifestyle: lifestyle, wear: wear, daytime: daytime, seasonal: seasonal,
            wander: wander
        )
    }
}

extension NightPlan {
    /// The same night with the realism variants' changes (nil keeps the production value).
    func replacing(isRecorded: Bool?, drinks: Int?, noise: NightNoise) -> NightPlan {
        NightPlan(
            dayNumber: dayNumber, offsetSeconds: offsetSeconds, nightWeekday: nightWeekday, seasonal: seasonal,
            isHoliday: isHoliday, tripDeltaHours: tripDeltaHours, isOnTrip: isOnTrip, jetlag: jetlag,
            jetlagOnsetShift: jetlagOnsetShift, drinks: drinks ?? self.drinks, randomLateMinutes: randomLateMinutes,
            isHotNight: isHotNight, lutealWeight: lutealWeight, daytimeStrain: daytimeStrain, daytimeTrains: daytimeTrains,
            daytimeHeavy: daytimeHeavy, hasVO2MaxEstimate: hasVO2MaxEstimate, hasNap: hasNap,
            isRecorded: isRecorded ?? self.isRecorded, isRecoveryUnscored: isRecoveryUnscored, isSpO2Missing: isSpO2Missing,
            isSkinTempMissing: isSkinTempMissing, isWatchMissing: isWatchMissing, isWalkingSpeedMissing: isWalkingSpeedMissing,
            noise: noise, draws: draws
        )
    }
}

extension NightNoise {
    /// The same noise with up to three nightly residual series replaced (nil keeps the production value).
    func replacing(lnRMSSD: Double?, respiratoryRate: Double?, skinTemp: Double?) -> NightNoise {
        NightNoise(
            rhr: rhr, lnRMSSD: lnRMSSD ?? self.lnRMSSD, respiratoryRate: respiratoryRate ?? self.respiratoryRate,
            skinTemp: skinTemp ?? self.skinTemp, spo2: spo2, steps: steps, walkingSpeed: walkingSpeed, wanderRHR: wanderRHR,
            wanderVO2Max: wanderVO2Max, wanderWalkingSpeed: wanderWalkingSpeed, wanderSteps: wanderSteps, weekShock: weekShock,
            totalSleep: totalSleep, onset: onset, rem: rem, slowWave: slowWave, awake: awake,
            vo2MaxMeasurement: vo2MaxMeasurement, standHours: standHours, irregularity: irregularity
        )
    }
}
