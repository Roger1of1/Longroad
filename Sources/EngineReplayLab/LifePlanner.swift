import Foundation
import ModelEngine
import VitalsCore

/// 阶段 A：由用户特质抽出逐夜的生活计划（`NightPlan`）与经期起点。只用 `ReplaySeed.Stream.life` 一条流，
/// 取数顺序固定（先整段日历与出行、再逐夜行为与噪声、再缺口、再周级冲击），与注入什么效应无关。
///
/// 模型要点（数值出处见 `UserTraits` 各字段与 `docs/replay-results.md` 方法节）：
/// - 日历：周五、周六夜为周末夜；12-20…01-02 与每年一段 7–14 天的暑假为假期；北半球夏令时 03-25…10-27 +1 小时。
/// - 出行：Poisson 次数，3–14 天；45% 同时区、20% ±1 小时、35% ±2…9 小时。跨 ≥2 时区时，到达与返回后逐夜衰减的时差反应
///  （东向每时区约 1 天恢复、西向约 0.6 天）。出行期间饮酒 ×1.5、训练 ×0.5、没戴 WHOOP 的概率 ×2。
/// - 饮酒：周末夜概率 ×2–4、假期 ×2.5（假期里的连续多夜饮酒正是规格 7.1 点名的残余误报来源）。
/// - 训练：固定星期的白天 80% 概率训练、其余 5%；大强度课 strain ≈ 16，普通 ≈ 11.5，休息 ≈ 7。
/// - 缺失：单夜随机缺、每年 1–6 次 1–3 夜的短缺口、每年 30% 概率一段 8–25 夜的长缺口；前 7 夜总是戴着。
/// - 月经周期：阶段 6 人群按「均值 + 周期间 SD」、排卵固定在经期前 14 天；阶段 7 人群用 `BullCycleModel`（Bull 2019 的卵泡 / 黄体变异、
///   无排卵、激素避孕、登记延迟，各自的随机流）。
public enum LifePlanner {

    public static func plan(_ traits: UserTraits) -> SyntheticUser {
        var g = SeededGenerator(seed: ReplaySeed.derive(population: traits.populationSeed, user: traits.userIndex, stream: .life))
        let days = traits.days
        let years = Double(days) / 365.25
        let dayNumbers = (0..<days).map { traits.firstNightDayNumber + $0 }
        let calendar = Calendar.deterministic(offset: 0)
        let dates = dayNumbers.map { CivilDate(dayNumber: $0, calendar: calendar) }

        // —— 整段：暑假、出行、经期 ——
        let vacations = drawVacations(dates: dates, southern: traits.seasonal.southernHemisphere, generator: &g)
        let trips = drawTrips(days: days, years: years, perYear: traits.lifestyle.tripsPerYear, generator: &g)
        // 旧口径的周期总是照抽（生活流的取数次数与人群版本无关，后面逐夜的噪声两个人群逐位相同）；阶段 7 人群改用
        // `BullCycleModel` 从自己的流抽的周期（计划 Task 1），旧口径的这些数就不用了。
        let legacyCycles = traits.menstrual.map { drawMenstrualCycles(days: days, traits: $0, generator: &g) } ?? []
        let menstrualCycles: [MenstrualCycle]
        if traits.population == .phase7, let reproductive = traits.reproductive {
            var cycleGenerator = SeededGenerator(seed: ReplaySeed.derive(
                population: traits.populationSeed, user: traits.userIndex, stream: .menstrualCycles
            ))
            menstrualCycles = BullCycleModel.cycles(days: days, profile: reproductive, generator: &cycleGenerator)
        } else {
            menstrualCycles = legacyCycles
        }

        // —— 逐夜：行为与噪声（每夜取数次数固定）——
        var draws: [NightDraws] = []
        draws.reserveCapacity(days)
        var previousHot = false
        for night in 0..<days {
            let date = dates[night]
            let trip = trips.activeTrip(at: night)
            let context = NightContext(
                weekday: date.weekday,
                seasonal: seasonalPhase(date: date, southern: traits.seasonal.southernHemisphere),
                isHoliday: date.isYearEndHoliday || vacations.contains(date.yearDay, year: date.year),
                isOnTrip: trip != nil
            )
            let drawn = NightDraws.draw(context: context, traits: traits, previousHot: previousHot, generator: &g)
            previousHot = drawn.isHotNight
            draws.append(drawn)
        }

        // —— 缺口 ——
        let gaps = drawGaps(days: days, years: years, wear: traits.wear, generator: &g)

        // —— 周级冲击（按周一起的周序号，首次出现时抽）——
        var weekShocks: [Int: Double] = [:]
        for dayNumber in dayNumbers {
            let daytimeWeek = (dayNumber + 1 + 3) / 7
            if weekShocks[daytimeWeek] == nil {
                weekShocks[daytimeWeek] = g.nextGaussian()
            }
        }

        // —— AR / OU 递推 ——
        let p = traits.physiology
        let rhrSeries = ar1(draws.map(\.innovationRHR), phi: p.rhrPhi)
        let rho = p.hrvRHRCorrelation
        let hrvInnovations = draws.map { rho * $0.innovationRHR + (1 - rho * rho).squareRoot() * $0.innovationHRV }
        let hrvSeries = ar1(hrvInnovations, phi: p.lnRMSSDPhi)
        let respiratorySeries = ar1(draws.map(\.innovationRespiratory), phi: p.respiratoryPhi)
        let skinSeries = ar1(draws.map(\.innovationSkinTemp), phi: p.skinTempPhi)
        let spo2Series = ar1(draws.map(\.innovationSpO2), phi: 0.2)
        let stepsSeries = ar1(draws.map(\.innovationSteps), phi: traits.daytime.stepsPhi)
        let walkingSeries = ar1(draws.map(\.innovationWalkingSpeed), phi: 0.3)
        let wanderPhi = exp(-1 / traits.wander.timescaleDays)
        let wanderRHR = ar1(draws.map(\.innovationWanderRHR), phi: wanderPhi)
        let wanderVO2 = ar1(draws.map(\.innovationWanderVO2), phi: wanderPhi)
        let wanderWalking = ar1(draws.map(\.innovationWanderWalking), phi: wanderPhi)
        let wanderSteps = ar1(draws.map(\.innovationWanderSteps), phi: wanderPhi)

        var plans: [NightPlan] = []
        plans.reserveCapacity(days)
        for night in 0..<days {
            let draw = draws[night]
            let date = dates[night]
            let trip = trips.activeTrip(at: night)
            let jet = trips.jetlag(at: night)
            let dstHours = traits.observesDST && date.isNorthernDST ? 1 : 0
            let tripDelta = trip?.deltaHours ?? 0
            let recorded = night < forcedWornNights || !(draw.missesNight || gaps.contains(night))
            plans.append(NightPlan(
                dayNumber: dayNumbers[night],
                offsetSeconds: (traits.homeOffsetHours + dstHours + tripDelta) * 3600,
                nightWeekday: date.weekday,
                seasonal: draw.seasonal,
                isHoliday: draw.isHoliday,
                tripDeltaHours: tripDelta,
                isOnTrip: trip != nil,
                jetlag: jet.intensity,
                jetlagOnsetShift: jet.onsetShift,
                drinks: draw.drinks,
                randomLateMinutes: draw.randomLateMinutes,
                isHotNight: draw.isHotNight,
                lutealWeight: lutealWeight(night: night, cycles: menstrualCycles),
                daytimeStrain: draw.strain,
                daytimeTrains: draw.trains,
                daytimeHeavy: draw.heavy,
                hasVO2MaxEstimate: draw.hasVO2MaxEstimate,
                hasNap: draw.hasNap,
                isRecorded: recorded,
                isRecoveryUnscored: draw.recoveryUnscored,
                isSpO2Missing: draw.spo2Missing,
                isSkinTempMissing: draw.skinTempMissing,
                isWatchMissing: draw.watchMissing,
                isWalkingSpeedMissing: draw.walkingSpeedMissing,
                noise: NightNoise(
                    rhr: rhrSeries[night],
                    lnRMSSD: hrvSeries[night],
                    respiratoryRate: respiratorySeries[night],
                    skinTemp: skinSeries[night],
                    spo2: spo2Series[night],
                    steps: stepsSeries[night],
                    walkingSpeed: walkingSeries[night],
                    wanderRHR: wanderRHR[night],
                    wanderVO2Max: wanderVO2[night],
                    wanderWalkingSpeed: wanderWalking[night],
                    wanderSteps: wanderSteps[night],
                    weekShock: weekShocks[(dayNumbers[night] + 1 + 3) / 7] ?? 0,
                    totalSleep: draw.zTotalSleep,
                    onset: draw.zOnset,
                    rem: draw.zREM,
                    slowWave: draw.zSlowWave,
                    awake: draw.zAwake,
                    vo2MaxMeasurement: draw.zVO2Max,
                    standHours: draw.zStandHours,
                    irregularity: draw.zIrregularity
                ),
                draws: NightRawDraws(
                    uDrink: draw.uDrink, zDrinks: draw.zDrinks, innovationRHR: draw.innovationRHR, innovationHRV: draw.innovationHRV,
                    innovationRespiratory: draw.innovationRespiratory, innovationSkinTemp: draw.innovationSkinTemp
                )
            ))
        }

        return SyntheticUser(traits: traits, nights: plans, cycles: menstrualCycles)
    }

    /// 前几夜总是戴着：WHOOP 的首夜就是周期序列的起点（`FeatureRowBuilder` 从第一个周期开始建行）。
    static let forcedWornNights = 7

    // MARK: - AR(1)

    /// 平稳 AR(1)：x₀ = e₀，x_t = φ·x_{t−1} + √(1−φ²)·e_t，边际方差 1。
    static func ar1(_ innovations: [Double], phi: Double) -> [Double] {
        var series: [Double] = []
        series.reserveCapacity(innovations.count)
        let scale = (1 - phi * phi).squareRoot()
        for (index, innovation) in innovations.enumerated() {
            if let previous = series.last, index > 0 {
                series.append(phi * previous + scale * innovation)
            } else {
                series.append(innovation)
            }
        }
        return series
    }

    // MARK: - 季节

    /// cos(2π·(年内日 − 15)/365.25)：北半球 1 月中旬 +1、7 月中旬 −1；南半球反相。
    static func seasonalPhase(date: CivilDate, southern: Bool) -> Double {
        let phase = 2 * Double.pi * (Double(date.yearDay) - 15) / 365.25
        return southern ? -cos(phase) : cos(phase)
    }

    // MARK: - 暑假

    private static func drawVacations(dates: [CivilDate], southern: Bool, generator g: inout SeededGenerator) -> VacationCalendar {
        var years: [Int] = []
        for date in dates where !years.contains(date.year) {
            years.append(date.year)
        }
        var spans: [Int: ClosedRange<Int>] = [:]
        for year in years {
            let start = southern ? g.integer(3, 30) : g.integer(182, 230)
            let length = g.integer(7, 14)
            spans[year] = start...(start + length - 1)
        }
        return VacationCalendar(spans: spans)
    }

    // MARK: - 出行

    private static func drawTrips(days: Int, years: Double, perYear: Double, generator g: inout SeededGenerator) -> TripSchedule {
        let count = g.poisson(perYear * years)
        var trips: [Trip] = []
        for _ in 0..<count {
            let start = g.integer(14, max(14, days - 4))
            let length = g.integer(3, 14)
            let kind = g.nextUnitOpen()
            let magnitude = g.integer(2, 9)
            let eastward = g.bernoulli(0.5)
            let delta: Int
            if kind < 0.45 {
                delta = 0
            } else if kind < 0.65 {
                delta = eastward ? 1 : -1
            } else {
                delta = eastward ? magnitude : -magnitude
            }
            let candidate = Trip(start: start, length: length, deltaHours: delta)
            let overlaps = trips.contains { existing in
                candidate.start <= existing.end + 3 && existing.start <= candidate.end + 3
            }
            if !overlaps, candidate.end < days {
                trips.append(candidate)
            }
        }
        return TripSchedule(trips: trips.sorted { $0.start < $1.start })
    }

    // MARK: - 月经周期

    private static func drawMenstrualCycles(
        days: Int, traits: UserTraits.Menstrual, generator g: inout SeededGenerator
    ) -> [MenstrualCycle] {
        let nominal = Int(traits.meanCycleLength.rounded())
        var start = -g.integer(0, max(nominal - 1, 0))
        var cycles: [MenstrualCycle] = []
        while start < days + 40 {
            let drawn = Int(g.normal(mean: traits.meanCycleLength, sd: traits.cycleLengthSD).rounded())
            let length = min(max(drawn, 21), 40)
            cycles.append(MenstrualCycle(start: start, length: length))
            start += length
        }
        return cycles
    }

    /// 黄体期权重：排卵夜起 3 天爬升到 1，维持到经期前 2 天，最后两天 0.6、0.3，经期开始归 0；无排卵周期恒 0。
    /// 排卵夜 = `MenstrualCycle.ovulationDay`：阶段 7 人群是开始 + 卵泡长（Bull 2019），阶段 6 人群是旧口径的经期前 14 天。
    static func lutealWeight(night: Int, cycles: [MenstrualCycle]) -> Double {
        guard let cycle = cycles.last(where: { $0.start <= night }), cycle.isOvulatory else { return 0 }
        let day = night - cycle.start
        let ovulation = cycle.ovulationDay
        switch day {
        case ..<ovulation:
            return 0
        case ovulation..<(ovulation + 3):
            return Double(day - ovulation + 1) / 3
        case (cycle.length - 2):
            return 0.6
        case (cycle.length - 1):
            return 0.3
        case (ovulation + 3)..<(cycle.length - 2):
            return 1
        default:
            return 0
        }
    }

    // MARK: - 缺口

    private static func drawGaps(days: Int, years: Double, wear: UserTraits.Wear, generator g: inout SeededGenerator) -> Set<Int> {
        var nights: Set<Int> = []
        let lastStart = max(forcedWornNights, days - 1)
        let shortCount = g.poisson(wear.shortGapsPerYear * years)
        for _ in 0..<shortCount {
            let start = g.integer(forcedWornNights, lastStart)
            let length = g.integer(1, 3)
            for night in start..<(start + length) {
                nights.insert(night)
            }
        }
        let wholeYears = max(1, Int(years.rounded(.up)))
        for _ in 0..<wholeYears {
            let happens = g.bernoulli(wear.longGapProbabilityPerYear)
            let start = g.integer(forcedWornNights, lastStart)
            let length = g.integer(8, 25)
            if happens {
                for night in start..<(start + length) {
                    nights.insert(night)
                }
            }
        }
        return nights
    }
}
