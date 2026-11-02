import Foundation
import ModelEngine

/// 逐夜抽样时要用的日历上下文。
struct NightContext: Sendable {
    let weekday: Int
    let seasonal: Double
    let isHoliday: Bool
    let isOnTrip: Bool
}

/// 一夜的原始抽样。`draw` 每夜取数次数固定（无论抽样结果），保证后面的夜与抽样结果无关地对齐。
struct NightDraws: Sendable {
    let seasonal: Double
    let isHoliday: Bool
    let drinks: Int
    /// The drinking uniform and drink-count Gaussian behind `drinks` (kept for the realism variants' G6, `NightRawDraws`).
    let uDrink: Double
    let zDrinks: Double
    let randomLateMinutes: Double
    let isHotNight: Bool
    let trains: Bool
    let heavy: Bool
    let strain: Double
    let hasVO2MaxEstimate: Bool
    let hasNap: Bool
    let missesNight: Bool
    let recoveryUnscored: Bool
    let spo2Missing: Bool
    let skinTempMissing: Bool
    let watchMissing: Bool
    let walkingSpeedMissing: Bool
    let zTotalSleep: Double
    let zOnset: Double
    let zREM: Double
    let zSlowWave: Double
    let zAwake: Double
    let zVO2Max: Double
    let zStandHours: Double
    let zIrregularity: Double
    let innovationRHR: Double
    let innovationHRV: Double
    let innovationRespiratory: Double
    let innovationSkinTemp: Double
    let innovationSpO2: Double
    let innovationSteps: Double
    let innovationWalkingSpeed: Double
    let innovationWanderRHR: Double
    let innovationWanderVO2: Double
    let innovationWanderWalking: Double
    let innovationWanderSteps: Double

    static func draw(
        context: NightContext, traits: UserTraits, previousHot: Bool, generator g: inout SeededGenerator
    ) -> NightDraws {
        let lifestyle = traits.lifestyle
        let isWeekendNight = context.weekday == 4 || context.weekday == 5
        let daytimeWeekday = (context.weekday + 1) % 7
        let isWeekendDaytime = daytimeWeekday == 5 || daytimeWeekday == 6

        // 饮酒：周均饮酒夜数 = base × (5 + 2 × 周末倍数)。
        let multiplier = lifestyle.weekendDrinkingMultiplier
        let base = lifestyle.drinkingNightsPerWeek / (5 + 2 * multiplier)
        let drinkProbability = min(
            0.9,
            base * (isWeekendNight ? multiplier : 1) * (context.isHoliday ? 2.5 : 1) * (context.isOnTrip ? 1.5 : 1)
        )
        let uDrink = g.nextUnitOpen()
        let zDrinks = g.nextGaussian()
        let heavierNight = isWeekendNight || context.isHoliday
        let drinks = uDrink < drinkProbability
            ? min(max(Int((lifestyle.drinksPerOccasion * (heavierNight ? 1.25 : 1) + zDrinks).rounded()), 1), 8)
            : 0

        let uLate = g.nextUnitOpen()
        let lateAmount = g.uniform(60, 150)
        let uHot = g.nextUnitOpen()
        let hotProbability = previousHot ? 0.5 : lifestyle.hotNightProbability
        let isHot = context.seasonal < -0.5 && uHot < hotProbability

        let uTrain = g.nextUnitOpen()
        let uHeavy = g.nextUnitOpen()
        let zStrain = g.nextGaussian()
        let trainProbability = (lifestyle.trainingWeekdays.contains(daytimeWeekday) ? 0.8 : 0.05)
            * (context.isOnTrip || context.isHoliday ? 0.5 : 1)
        let trains = uTrain < trainProbability
        let heavy = trains && uHeavy < lifestyle.heavySessionShare
        let strainCenter = trains ? (heavy ? 16.0 : 11.5) : 7.0
        let strain = min(max(strainCenter + 1.5 * zStrain, 0.5), 21)

        let uVO2 = g.nextUnitOpen()
        let vo2Probability = min(0.95, traits.daytime.vo2MaxEstimatesPerWeek / 7 * (trains ? 2.5 : 0.4))
        let uNap = g.nextUnitOpen()
        let napProbability = lifestyle.napProbability * (isWeekendDaytime ? 2 : 1)

        let wear = traits.wear
        let uMiss = g.nextUnitOpen()
        let uUnscored = g.nextUnitOpen()
        let uSpO2 = g.nextUnitOpen()
        let uSkin = g.nextUnitOpen()
        let uWatch = g.nextUnitOpen()
        let uWalking = g.nextUnitOpen()

        return NightDraws(
            seasonal: context.seasonal,
            isHoliday: context.isHoliday,
            drinks: drinks,
            uDrink: uDrink,
            zDrinks: zDrinks,
            randomLateMinutes: uLate < traits.sleep.lateNightProbability ? lateAmount : 0,
            isHotNight: isHot,
            trains: trains,
            heavy: heavy,
            strain: strain,
            hasVO2MaxEstimate: uVO2 < vo2Probability,
            hasNap: uNap < napProbability,
            missesNight: uMiss < wear.nightMissProbability * (context.isOnTrip ? 2 : 1),
            recoveryUnscored: uUnscored < wear.unscoredProbability,
            spo2Missing: uSpO2 < wear.spo2MissingProbability,
            skinTempMissing: uSkin < wear.skinTempMissingProbability,
            watchMissing: uWatch < wear.watchMissProbability,
            walkingSpeedMissing: uWalking < 0.05,
            zTotalSleep: g.nextGaussian(),
            zOnset: g.nextGaussian(),
            zREM: g.nextGaussian(),
            zSlowWave: g.nextGaussian(),
            zAwake: g.nextGaussian(),
            zVO2Max: g.nextGaussian(),
            zStandHours: g.nextGaussian(),
            zIrregularity: g.nextGaussian(),
            innovationRHR: g.nextGaussian(),
            innovationHRV: g.nextGaussian(),
            innovationRespiratory: g.nextGaussian(),
            innovationSkinTemp: g.nextGaussian(),
            innovationSpO2: g.nextGaussian(),
            innovationSteps: g.nextGaussian(),
            innovationWalkingSpeed: g.nextGaussian(),
            innovationWanderRHR: g.nextGaussian(),
            innovationWanderVO2: g.nextGaussian(),
            innovationWanderWalking: g.nextGaussian(),
            innovationWanderSteps: g.nextGaussian()
        )
    }
}
