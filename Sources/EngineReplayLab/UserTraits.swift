import Foundation
import ModelEngine

/// 一个合成用户的全部个体参数（空假设：健康、没有真正的疾病、没有系统性的长期变化）。
///
/// 参数区间的出处写在各字段旁；没有文献的取「看起来像真人」的保守区间，并在 `docs/replay-results.md` 的
/// 方法节逐条列出。所有抽样来自 `ReplaySeed.Stream.traits` 流，按字段声明顺序取数，同一 (总体种子, 序号) 逐位可复现。
public struct UserTraits: Sendable, Equatable {

    /// 报告里的三个亚组。女性分「有经期记录」与「无记录」：后者黄体期效应照样存在，引擎却不知道（规格 5.1 的未建模来源）。
    public enum Cohort: String, Sendable, CaseIterable, Comparable {
        case male
        case femaleTracked
        case femaleUntracked

        public static func < (lhs: Cohort, rhs: Cohort) -> Bool {
            allCases.firstIndex(of: lhs) ?? 0 < allCases.firstIndex(of: rhs) ?? 0
        }
    }

    /// 月经周期（只对女性）。阶段 7 人群的周期长短与排卵改由 `ReproductiveProfile` 的 Bull 参数决定（`BullCycleModel`）；
    /// 这里的 `meanCycleLength`、`cycleLengthSD` 照抽（特质流的取数不变）但只用于阶段 6 人群，记不记经期与四个黄体幅度两个人群共用。
    public struct Menstrual: Sendable, Equatable {
        /// 个人平均周期长度，天。健康成人 26–32（Bull 2019，npj Digit Med，61 万周期）。
        public let meanCycleLength: Double
        /// 周期间 SD，天。Bull 2019：个体内变异中位约 ±2–3 天。
        public let cycleLengthSD: Double
        /// HealthKit 有经期记录（引擎拿到锚点与中位周期）。
        public let isTracked: Bool
        /// 黄体期睡眠 RHR 抬升，bpm。规格 5.1 / 7.1 引 +2.7–3.9；取 2.0–4.0 覆盖个体差异。
        public let lutealRHR: Double
        /// 黄体期皮温抬升，°C。规格 5.1 引 +0.5；Maijala 2019 指环 0.3–0.5。
        public let lutealSkinTemp: Double
        /// 黄体期 ln rMSSD 下降。Schmalenberger 2019 荟萃：黄体期 HRV 中等幅度下降。
        public let lutealLnRMSSD: Double
        /// 黄体期呼吸率抬升，rpm（孕酮刺激通气）。
        public let lutealRespiratoryRate: Double
    }

    /// 夜间生理的个人基线与噪声。噪声是扣除已知扰动（饮酒、训练、晚睡、旅行、黄体期、热夜）之后的 AR(1) 残差。
    public struct Physiology: Sendable, Equatable {
        public let rhrMean: Double
        /// 残差边际 SD，bpm。
        public let rhrSD: Double
        /// 残差自相关。规格 7.1：健康人夜间 RHR 残差 φ 常在 0.3–0.6。
        public let rhrPhi: Double
        public let lnRMSSDMean: Double
        public let lnRMSSDSD: Double
        public let lnRMSSDPhi: Double
        /// HRV 与 RHR 残差新息的相关（负相关）。
        public let hrvRHRCorrelation: Double
        public let respiratoryMean: Double
        /// 规格 7.1：健康人夜间呼吸率 SD 仅 0.51 rpm。
        public let respiratorySD: Double
        public let respiratoryPhi: Double
        public let skinTempMean: Double
        public let skinTempSD: Double
        public let skinTempPhi: Double
        public let spo2Mean: Double
        public let spo2SD: Double
        /// 大强度训练次夜的 RHR 抬升（满负荷时），bpm。
        public let trainingRHR: Double
        /// 大强度训练次夜的 ln rMSSD 下降（满负荷时）。规格 7.1：rMSSD 可降 13–45%（ln −0.14…−0.6），取偏温和的一端。
        public let trainingLnRMSSD: Double
        /// 热夜（卧室 >24 °C）的 RHR 抬升与皮温抬升。规格 7.1 R4。
        public let hotNightRHR: Double
        public let hotNightSkinTemp: Double
    }

    /// 睡眠时间结构。时刻一律是「相对当地 23:00 的分钟」。
    public struct Sleep: Sendable, Equatable {
        public let habitualOnsetMinutes: Double
        public let onsetSD: Double
        /// 周五、周六夜入睡推迟（社会时差）。
        public let weekendOnsetDelay: Double
        public let totalSleepMean: Double
        public let totalSleepSD: Double
        public let weekendExtraSleep: Double
        public let awakeMean: Double
        public let remFraction: Double
        public let slowWaveMean: Double
        public let slowWaveSD: Double
        /// 与周末无关的偶发晚睡夜（加班、追剧）的概率。
        public let lateNightProbability: Double
    }

    /// 生活方式。
    public struct Lifestyle: Sendable, Equatable {
        /// 平均每周饮酒夜数。约四分之一的人基本不喝。
        public let drinkingNightsPerWeek: Double
        /// 周五、周六夜饮酒概率相对工作日的倍数。
        public let weekendDrinkingMultiplier: Double
        /// 一次饮酒的平均杯数。
        public let drinksPerOccasion: Double
        /// 固定训练的星期（0 = 周一 … 6 = 周日），指白天。
        public let trainingWeekdays: [Int]
        /// 训练日里大强度课的比例。
        public let heavySessionShare: Double
        /// 每年出行次数（含同时区出行）。
        public let tripsPerYear: Double
        /// 夏季每夜的热夜概率。
        public let hotNightProbability: Double
        /// 白天小睡概率（周末 ×2）。
        public let napProbability: Double
    }

    /// 佩戴与数据缺失。
    public struct Wear: Sendable, Equatable {
        /// 单夜没戴 WHOOP（充电、忘戴）的概率。
        public let nightMissProbability: Double
        /// 每年 1–3 夜的短缺口次数。
        public let shortGapsPerYear: Double
        /// 每年出现一次 8–25 夜长缺口（表带坏、出差忘带）的概率。
        public let longGapProbabilityPerYear: Double
        /// recovery 未打分（UNSCORABLE）的概率。
        public let unscoredProbability: Double
        public let spo2MissingProbability: Double
        public let skinTempMissingProbability: Double
        /// 白天没戴 Apple Watch（无站立、无步速）的概率。
        public let watchMissProbability: Double
    }

    /// 白天（Apple）指标。
    public struct Daytime: Sendable, Equatable {
        public let stepsMean: Double
        /// 日步数的对数尺度 SD（个体内日间变异 CV 约 25–40%）。
        public let stepsLogSD: Double
        public let stepsPhi: Double
        /// 周六、周日白天步数的相对偏移。
        public let weekendStepsRelative: Double
        /// 周级冲击（忙碌周 / 空闲周）的对数尺度 SD。
        public let weeklyShockSD: Double
        public let walkingSpeedMean: Double
        public let walkingSpeedSD: Double
        public let vo2MaxMean: Double
        /// 单次 VO2 max 估计的测量误差 SD。
        public let vo2MaxMeasurementSD: Double
        /// 平均每周的 VO2 max 估计次数（只在户外步行/跑步 ≥20 分钟后产生，规格 4.2 / R-12-1）。
        public let vo2MaxEstimatesPerWeek: Double
        public let standHoursMean: Double
    }

    /// 季节漂移的振幅（余弦，冬季峰值在 1 月中旬；南半球反相）。空假设的一部分：真实但不是「长期变化」。
    public struct Seasonal: Sendable, Equatable {
        /// 冬季 RHR 偏高，bpm。
        public let rhr: Double
        /// 冬季 ln rMSSD 偏低。
        public let lnRMSSD: Double
        /// 冬季步数偏低（相对值）。
        public let stepsRelative: Double
        public let walkingSpeed: Double
        public let vo2Max: Double
        /// 夏季皮温偏高，°C。
        public let skinTemp: Double
        /// 冬季睡得更久，分钟。
        public let totalSleep: Double
        public let southernHemisphere: Bool
    }

    /// 月尺度的平稳慢波动（Ornstein–Uhlenbeck）。8 周变化的 SD 远小于各自的 MCID：它是生活，不是长期变化。
    public struct SlowWander: Sendable, Equatable {
        public let timescaleDays: Double
        public let rhr: Double
        public let vo2Max: Double
        public let walkingSpeed: Double
        public let stepsRelative: Double
    }

    public let populationSeed: UInt64
    public let userIndex: Int
    /// 人群版本（阶段 7 Task 1）。`phase6` 与加阶段 7 成分之前逐位相同。
    public let population: ReplayPopulation
    /// 回放天数（夜数）。
    public let days: Int
    public let sex: Sex
    public let ageYears: Int
    public let isRegularlyTrained: Bool
    public let menstrual: Menstrual?
    /// 生殖档案（阶段 7 Task 1）：只对 `phase7` 人群的女性，来自 `ReplaySeed.Stream.reproductive`。`phase6` 与男性为 nil。
    public let reproductive: ReproductiveProfile?
    /// 家所在时区的标准偏移，小时。
    public let homeOffsetHours: Int
    /// 北半球夏令时（3 月底到 10 月底 +1 小时）。
    public let observesDST: Bool
    /// 第 0 夜的当地日历日序号（1970-01-01 为 0）。起点分散在两年里，季节相位因人而异。
    public let firstNightDayNumber: Int
    public let physiology: Physiology
    public let sleep: Sleep
    public let lifestyle: Lifestyle
    public let wear: Wear
    public let daytime: Daytime
    public let seasonal: Seasonal
    public let wander: SlowWander

    public var cohort: Cohort {
        guard let menstrual else { return .male }
        return menstrual.isTracked ? .femaleTracked : .femaleUntracked
    }

    /// V 表的记录状态（阶段 7 Task 1）：激素避孕单列，其余女性按记不记经期分。
    public var recordStatus: CycleRecordStatus {
        guard let menstrual else { return .male }
        if reproductive?.kind == .hormonalContraception { return .femaleHormonal }
        return menstrual.isTracked ? .femaleTracked : .femaleUntracked
    }

    /// 2023-01-01 的日序号。起点在 [2023-01-01, 2024-12-31) 内均匀。
    static let earliestStartDayNumber = 19_358

    /// 候选家庭时区：(标准偏移小时, 是否夏令时)。
    static let homeZones: [(offset: Int, dst: Bool)] = [
        (8, false), (9, false), (-5, true), (-8, true), (1, true), (0, true), (10, false),
    ]

    /// 按 (总体种子, 序号) 抽一个用户。`dayRange` 是回放天数的闭区间（任务书：每人 2–3 年）。
    /// `population == .phase7` 时女性另从 `ReplaySeed.Stream.reproductive` 抽生殖档案；特质流的取数与 `phase6` 一处不差。
    public static func sample(
        populationSeed: UInt64, userIndex: Int, dayRange: ClosedRange<Int>, population: ReplayPopulation = .phase7
    ) -> UserTraits {
        var g = SeededGenerator(seed: ReplaySeed.derive(population: populationSeed, user: userIndex, stream: .traits))
        let days = g.integer(dayRange.lowerBound, dayRange.upperBound)
        let isFemale = g.bernoulli(0.5)
        let sex: Sex = isFemale ? .female : .male
        let age = g.integer(22, 60)
        let trained = g.bernoulli(0.35)

        let menstrual: Menstrual? = isFemale
            ? Menstrual(
                meanCycleLength: g.uniform(26, 32),
                cycleLengthSD: g.uniform(1.0, 3.0),
                isTracked: g.bernoulli(0.7),
                lutealRHR: g.uniform(2.0, 4.0),
                lutealSkinTemp: g.uniform(0.25, 0.5),
                lutealLnRMSSD: g.uniform(0.03, 0.10),
                lutealRespiratoryRate: g.uniform(0.1, 0.4)
            )
            : nil

        let zone = g.pick(homeZones)
        let firstNight = earliestStartDayNumber + g.integer(0, 729)

        let rhrBase = isFemale ? g.uniform(50, 66) : g.uniform(45, 62)
        let lnBase = g.normal(mean: 3.95, sd: 0.3) + (trained ? 0.2 : 0) - 0.01 * Double(age - 35)
        let physiology = Physiology(
            rhrMean: rhrBase - (trained ? 4 : 0),
            rhrSD: g.uniform(1.3, 2.6),
            rhrPhi: g.uniform(0.3, 0.6),
            lnRMSSDMean: min(max(lnBase, 3.0), 4.9),
            lnRMSSDSD: g.uniform(0.10, 0.20),
            lnRMSSDPhi: g.uniform(0.2, 0.5),
            hrvRHRCorrelation: g.uniform(-0.7, -0.3),
            respiratoryMean: g.uniform(13, 17),
            respiratorySD: g.uniform(0.3, 0.55),
            respiratoryPhi: g.uniform(0.2, 0.4),
            skinTempMean: g.uniform(32.8, 34.6),
            skinTempSD: g.uniform(0.15, 0.3),
            skinTempPhi: g.uniform(0.3, 0.6),
            spo2Mean: g.uniform(95, 97.5),
            spo2SD: g.uniform(0.5, 1.0),
            trainingRHR: g.uniform(1.0, 3.0),
            trainingLnRMSSD: g.uniform(0.05, 0.18),
            hotNightRHR: g.uniform(2, 4),
            hotNightSkinTemp: g.uniform(0.4, 0.8)
        )

        let sleep = Sleep(
            habitualOnsetMinutes: g.uniform(-60, 75),
            onsetSD: g.uniform(20, 40),
            weekendOnsetDelay: g.uniform(20, 80),
            totalSleepMean: g.uniform(380, 470),
            totalSleepSD: g.uniform(30, 50),
            weekendExtraSleep: g.uniform(0, 45),
            awakeMean: g.uniform(25, 50),
            remFraction: g.uniform(0.19, 0.25),
            slowWaveMean: g.uniform(60, 100),
            slowWaveSD: g.uniform(10, 18),
            lateNightProbability: g.uniform(0.02, 0.07)
        )

        let abstainer = g.bernoulli(0.25)
        let drinkingNights = g.uniform(0.3, 3.5)
        let trainingDayCount = g.integer(1, 5)
        var weekdays = Array(0..<7)
        var trainingWeekdays: [Int] = []
        for _ in 0..<trainingDayCount {
            let index = g.integer(0, weekdays.count - 1)
            trainingWeekdays.append(weekdays.remove(at: index))
        }
        let lifestyle = Lifestyle(
            drinkingNightsPerWeek: abstainer ? 0 : drinkingNights,
            weekendDrinkingMultiplier: g.uniform(2, 4),
            drinksPerOccasion: g.uniform(1.5, 3.5),
            trainingWeekdays: trainingWeekdays.sorted(),
            heavySessionShare: g.uniform(0.2, 0.6),
            tripsPerYear: g.uniform(0, 6),
            hotNightProbability: g.uniform(0, 0.08),
            napProbability: g.uniform(0, 0.08)
        )

        let wear = Wear(
            nightMissProbability: g.uniform(0.02, 0.10),
            shortGapsPerYear: g.uniform(1, 6),
            longGapProbabilityPerYear: 0.3,
            unscoredProbability: g.uniform(0.005, 0.02),
            spo2MissingProbability: g.uniform(0.005, 0.03),
            skinTempMissingProbability: g.uniform(0.005, 0.03),
            watchMissProbability: g.uniform(0.01, 0.06)
        )

        let vo2Base = isFemale ? g.uniform(28, 45) : g.uniform(32, 52)
        let daytime = Daytime(
            stepsMean: g.uniform(5_000, 12_000),
            stepsLogSD: g.uniform(0.25, 0.40),
            stepsPhi: g.uniform(0.1, 0.3),
            weekendStepsRelative: g.uniform(-0.25, 0.15),
            weeklyShockSD: g.uniform(0.04, 0.10),
            walkingSpeedMean: g.uniform(1.05, 1.45),
            walkingSpeedSD: g.uniform(0.03, 0.06),
            vo2MaxMean: vo2Base + (trained ? 5 : 0),
            vo2MaxMeasurementSD: g.uniform(0.8, 1.6),
            vo2MaxEstimatesPerWeek: g.uniform(0.3, 3.0),
            standHoursMean: g.uniform(8, 13)
        )

        let seasonal = Seasonal(
            rhr: g.uniform(0.3, 1.2),
            lnRMSSD: g.uniform(0.02, 0.06),
            stepsRelative: g.uniform(0.04, 0.15),
            walkingSpeed: g.uniform(0.005, 0.02),
            vo2Max: g.uniform(0.2, 0.7),
            skinTemp: g.uniform(0.1, 0.4),
            totalSleep: g.uniform(5, 15),
            southernHemisphere: zone.offset == 10
        )

        let wander = SlowWander(
            timescaleDays: g.uniform(45, 75),
            rhr: g.uniform(0.3, 0.6),
            vo2Max: g.uniform(0.2, 0.4),
            walkingSpeed: g.uniform(0.005, 0.012),
            stepsRelative: g.uniform(0.02, 0.05)
        )

        var reproductive: ReproductiveProfile?
        if population == .phase7, let menstrual {
            var r = SeededGenerator(seed: ReplaySeed.derive(population: populationSeed, user: userIndex, stream: .reproductive))
            reproductive = ReproductiveProfile.sample(isTracked: menstrual.isTracked, generator: &r)
        }

        return UserTraits(
            populationSeed: populationSeed,
            userIndex: userIndex,
            population: population,
            days: days,
            sex: sex,
            ageYears: age,
            isRegularlyTrained: trained,
            menstrual: menstrual,
            reproductive: reproductive,
            homeOffsetHours: zone.offset,
            observesDST: zone.dst,
            firstNightDayNumber: firstNight,
            physiology: physiology,
            sleep: sleep,
            lifestyle: lifestyle,
            wear: wear,
            daytime: daytime,
            seasonal: seasonal,
            wander: wander
        )
    }
}
