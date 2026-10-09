import Foundation
import VitalsCore

/// 每个特征的 DLM 规格与先验。规格 5.1（结构）、5.3（β 先验）、5.6（先验表与观测噪声初值）、7.2（趋势块）；
/// 裁定 R-4-1 至 R-4-7。
///
/// 状态布局（块顺序即状态向量顺序；第一块第一分量永远是水平，供 `DLMStep.level` 取用）：
///
/// | 特征 | 块 | 维度 | 女性有月经记录时 |
/// |---|---|---|---|
/// | lnRMSSD | level + regression(3) | 4 | + fourier(2 阶) → 8 |
/// | sleepRHR | trend + regression(3) | 5 | + fourier(2 阶) → 9 |
/// | vo2Max、walkingSpeed | trend | 2 | — |
/// | respiratoryRate、skinTemp、spo2 | level | 1 | — |
/// | steps、standHours、sleepOnsetShift、totalSleepTime | level + indicator | 2 | — |
/// | lnRMSSD 的长期层专用滤波器（R-F2，`longTermTrendSpec`） | trend + regression(3) | 5 | + fourier(2 阶) → 9 |
///
/// 夜间设备为 Apple Watch 的档案（阶段 7 车道 I T33a）：lnRMSSD 与 sleepRHR 的回归块两列（没有 strain），维度各少 1。
///
/// 单位（R-4-7）：totalSleepTime 以分钟、sleepOnsetShift 以距正午的小时数为观测值，先验与噪声同单位。
/// 纯函数，无状态，同一输入永远得到相同输出。
public enum FeatureModelSpecs {

    private typealias P = EngineParameters.FeatureModel

    // MARK: - 状态布局

    /// `fourier`：月经 Fourier 块的形式（阶段 7 Task 12，裁定 R-P7-20）；缺省随生产的月经处理（`MenstrualTuning.production`）。
    /// 两种形式的维数、块位置与先验相同，只有 G 与 F 不同。
    public static func spec(
        for key: FeatureKey, profile: UserProfile, fourier: FourierForm = MenstrualTuning.production.fourierForm
    ) -> DLMSpec {
        spec(for: key, profile: profile, levelDiscount: P.levelDiscount, fourier: fourier)
    }

    /// 同上，只把 `.level` 块的折扣换成 `levelDiscount`（阶段 4 Task 5 的 δ_level 重选：影子滤波器与选定后的主滤波器）；
    /// trend / regression / indicator / fourier 块不变，所以对趋势键（sleepRHR、vo2Max、walkingSpeed）`levelDiscount` 不起作用。
    /// `levelDiscount` = 0.97 时与 `spec(for:profile:)` 相等。
    public static func spec(
        for key: FeatureKey, profile: UserProfile, levelDiscount: Double,
        fourier: FourierForm = MenstrualTuning.production.fourierForm
    ) -> DLMSpec {
        var blocks: [StateBlock]
        switch key {
        case .lnRMSSD:
            // 规格 5.1：局部水平 + 回归项，不含周内季节项（夜间 HRV 周内周期无发表证据）
            blocks = [
                .level(discount: levelDiscount),
                .regression(count: P.regressorCount(for: profile.nightSource, appleLoad: profile.appleLoad), discount: P.regressionDiscount),
            ]
        case .sleepRHR:
            // 规格 7.2：睡眠 RHR 是长期层对象，用局部线性趋势替代局部水平；回归项同 lnRMSSD（规格 5.3）
            blocks = [
                .trend(discount: P.trendDiscount),
                .regression(count: P.regressorCount(for: profile.nightSource, appleLoad: profile.appleLoad), discount: P.regressionDiscount),
            ]
        case .vo2Max, .walkingSpeed, .walkingHeartRate, .heartRateRecovery:
            // 规格 7.2：长期层对象，局部线性趋势（阶段 7 Task 18 的两个心肺通道同此）
            blocks = [.trend(discount: P.trendDiscount)]
        case .respiratoryRate, .skinTemp, .spo2:
            // 规格 5.1：生理特征局部水平。无协变量（规格 5.3：皮温是急性层独立通道，不能同时当解释变量）
            blocks = [.level(discount: levelDiscount)]
        case .steps, .standHours, .sleepOnsetShift, .totalSleepTime:
            // 规格 5.1：行为特征局部水平 + 工作日/非工作日二值项
            blocks = [
                .level(discount: levelDiscount),
                .indicator(discount: P.indicatorDiscount),
            ]
        }
        if let period = menstrualPeriod(for: key, profile: profile) {
            // 规格 5.1：女性且 HealthKit 有月经记录加 2 阶 Fourier，周期取用户实际中位周期长度。
            // 只加在 lnRMSSD 与 sleepRHR（R-4-4 只裁了这两个 Fourier SD；契约修订 8）：皮温的黄体期抬升
            // 由急性层「典型范围下限放宽到 ±0.3 °C」吸收（规格 7.1 第 307 行），不进 DLM。
            // 阶段 7 Task 12（R-P7-20）：锚定的回归形式不用周期长（相位角由周期模型给），只要「有记录」这一条。
            switch fourier {
            case .rotation:
                blocks.append(.fourier(harmonics: P.fourierHarmonics, period: period, discount: P.fourierDiscount))
            case .anchoredRegression:
                blocks.append(.anchoredFourier(harmonics: P.fourierHarmonics, discount: P.fourierDiscount))
            }
        }
        return DLMSpec(
            blocks: blocks,
            varianceDiscount: P.varianceDiscount,
            robustDF: P.robustDegreesOfFreedom,
            residualClip: P.residualClip
        )
    }

    /// 只有女性（R-5-3）、有月经记录（周期长度非 nil 且 > 0）、且特征是 lnRMSSD / sleepRHR（R-4-4；契约修订 8）时返回周期长度。
    /// 周期 ≤ 0 视为无记录：`DLMSpec.init` 对 period ≤ 0 是 precondition，必须在这里挡掉。
    private static func menstrualPeriod(for key: FeatureKey, profile: UserProfile) -> Double? {
        guard profile.sex == .female,
              let period = profile.menstrualCycleLengthDays,
              period > 0
        else { return nil }
        switch key {
        case .lnRMSSD, .sleepRHR:
            return period
        case .respiratoryRate, .skinTemp, .spo2, .vo2Max, .walkingSpeed,
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime, .walkingHeartRate, .heartRateRecovery:
            return nil
        }
    }

    // MARK: - ln rMSSD 先验表

    /// 规格 5.6 Natarajan 表：整 5 岁锚点之间线性插值；<20 岁取 20 岁行；>60 岁幂律 ln(HRV0) + α0·ln(age/30)。
    /// 年龄必须有限（`UserProfile.init` 已保证）。
    public static func lnRMSSDPriorMean(sex: Sex, age: Double) -> Double {
        if age > P.lnRMSSDTableMaxAge {
            let law = sex == .female ? P.lnRMSSDPowerLawFemale : P.lnRMSSDPowerLawMale
            return log(law.hrv0) + law.alpha0 * log(age / P.lnRMSSDPowerLawReferenceAge)
        }
        let table = P.lnRMSSDPriorTable
        let clampedAge = min(max(age, P.lnRMSSDTableMinAge), P.lnRMSSDTableMaxAge)
        var lower = table[0]
        for upper in table.dropFirst() {
            if clampedAge <= upper.age {
                let fraction = (clampedAge - lower.age) / (upper.age - lower.age)
                let lowerValue = tableValue(lower, sex: sex)
                let upperValue = tableValue(upper, sex: sex)
                return lowerValue + (upperValue - lowerValue) * fraction
            }
            lower = upper
        }
        // 表连续覆盖 [minAge, maxAge]，clampedAge 已夹在其中，循环内必定返回；这一行只在表被改短时到达。
        return tableValue(lower, sex: sex)
    }

    private static func tableValue(_ row: (age: Double, female: Double, male: Double), sex: Sex) -> Double {
        switch sex {
        case .female: return row.female
        case .male: return row.male
        }
    }

    /// 规格 5.6：45 岁前 0.60，45 岁起（含 >60 外推）0.55。
    private static func lnRMSSDPriorSD(age: Double) -> Double {
        age < P.lnRMSSDPriorSDAgeBoundary ? P.lnRMSSDPriorSDUnder45 : P.lnRMSSDPriorSDFrom45
    }

    // MARK: - 先验状态

    /// 规格 5.6 先验表 + 观测噪声初值。
    ///
    /// `warmup` 是该特征按时间顺序的前若干个观测（调用方决定给多长；这里按各特征的规格窗口取前缀）：
    /// - lnRMSSD：≥14 值时前 14 值均值替换先验中心（规格 5.6「第 15 夜起」；R-4-6 由 Task 14 在第 15 个 SCORED 夜调用并只取 `mean[0]`），
    ///   否则 Natarajan 表（训练者 +0.25，经验均值替换后不再叠加）；
    /// - sleepRHR 前 7 值中位数、vo2Max 前 3 值均值、walkingSpeed 前 28 值均值、respiratoryRate 前 14 值中位数，
    ///   SD 取规格给定值；warmup 少于窗口长度时用现有值；
    /// - 其余（skinTemp、spo2、行为类）用 warmup 均值与样本 SD，SD 不低于观测噪声 SD（R-4-5）；单值时 SD 用宽先验 SD；
    /// - warmup 为空时用 `EngineParameters.FeatureModel.fallbackPrior(for:)` 的宽先验（lnRMSSD 除外，它总有表）。
    ///
    /// 阶段 4 Task 2 裁定「接受宽先验」：生产路径（`EngineSnapshot.initial`）对全部特征传 `warmup: []`，sleepRHR / vo2Max /
    /// walkingSpeed / respiratoryRate 的窗口分支**不在引擎里调用**，只留给测试构造规格先验作对照。理由：到规格窗口结束时
    /// 宽先验中心在后验水平里的系统权重至多约 1.5%（生产滤波器实测），换成窗口统计量等于把同一批观测用两次；窗口内不用水平
    /// 由消费方门控保证（年龄引擎校准门 ≥ 窗口）；残余的斜率先验 SD 差到长期层启用（第 182 天）时已被数据冲掉。
    /// 测试：`WarmupPriorRulingTests`（ModelEngineTests）、`CalibrationGateCoversWarmupTests`（AgeEngineTests）。
    /// lnRMSSD 第 15 夜的经验均值替换（R-4-6）保留，不推广到这四个特征。
    ///
    /// 协方差是对角阵、观测尺度（R-3-8）。观测方差 inverse-gamma 先验：S = 噪声 SD²，n = 1。
    public static func prior(for key: FeatureKey, profile: UserProfile, warmup: [Double]) -> DLMState {
        prior(for: key, spec: spec(for: key, profile: profile), profile: profile, warmup: warmup)
    }

    // MARK: - 长期层专用趋势滤波器（裁定 R-F2，ModelEngine 2.11.0）

    /// `EngineParameters.LongTerm.trendFilterKeys` 的长期层专用滤波器布局：日常布局的首块 `.level` 换成
    /// `.trend(discount: trendDiscount)`（规格 7.2「第 5 节 DLM 加局部线性趋势状态」），回归块、月经 Fourier 块、
    /// 观测方差折扣、稳健自由度与裁剪都与日常布局相同。ln rMSSD：trend + regression(3) = 5 维，女性有经期记录 + fourier(2 阶) = 9 维
    ///（与睡眠 RHR 同形）。首块本来就是趋势的键原样返回日常布局。
    ///
    /// `trendDiscount`：趋势块折扣，缺省 `EngineParameters.LongTerm.trendFilterDiscount`（0.97，与睡眠 RHR 的 `P.trendDiscount` 同值；
    /// 裁定 R-F3 的网格回放后保留，`LongTermTrendSettings`）；回放实验室的网格传别的值。
    /// 只进首块，布局（维度、块顺序）与先验不随它变。
    public static func longTermTrendSpec(
        for key: FeatureKey, profile: UserProfile,
        trendDiscount: Double = EngineParameters.LongTerm.trendFilterDiscount,
        fourier: FourierForm = MenstrualTuning.production.fourierForm
    ) -> DLMSpec {
        let daily = spec(for: key, profile: profile, fourier: fourier)
        guard case .level? = daily.blocks.first else { return daily }
        var blocks = daily.blocks
        blocks[0] = .trend(discount: trendDiscount)
        return DLMSpec(
            blocks: blocks, varianceDiscount: daily.varianceDiscount, robustDF: daily.robustDF, residualClip: daily.residualClip
        )
    }

    /// 长期层专用滤波器的冷启动先验：水平、β、Fourier 系数、观测噪声与日常滤波器的先验逐项相同（同一张 Natarajan 表、同一 β 先验），
    /// 斜率先验 N(0, (水平 SD / 56)²)（R-4-4，与睡眠 RHR 同一规则）。warmup 空（与 `EngineSnapshot.initial` 同一裁定）；
    /// 第 15 个打分夜的经验均值替换由 `EngineRunner` 对两份滤波器各做一次（R-4-6，只换 `mean[0]`，两种布局的第 0 分量都是水平）。
    public static func longTermTrendPrior(for key: FeatureKey, profile: UserProfile) -> DLMState {
        prior(for: key, spec: longTermTrendSpec(for: key, profile: profile), profile: profile, warmup: [])
    }

    /// 按给定布局装配先验：逐块取水平、斜率、β、工作日项、Fourier 系数的 (中心, SD)，对角协方差，观测方差 S = 噪声 SD²、n = 1。
    private static func prior(for key: FeatureKey, spec: DLMSpec, profile: UserProfile, warmup: [Double]) -> DLMState {
        let level = levelPrior(for: key, profile: profile, warmup: warmup)
        var means: [Double] = []
        var variances: [Double] = []
        for block in spec.blocks {
            switch block {
            case .level:
                means.append(level.center)
                variances.append(level.sd * level.sd)
            case .trend:
                // [水平, 斜率]。斜率先验 N(0, (SD/56)²)（R-4-4）
                means.append(level.center)
                variances.append(level.sd * level.sd)
                let slopeSD = level.sd / P.slopeHorizonDays
                means.append(0)
                variances.append(slopeSD * slopeSD)
            case .regression(let count, _):
                // 规格 5.3 + R-4-3 的 β 先验。块长度与 β 表长度都来自 regressorCount；不一致是编程错误
                let betas = P.betaPriors(for: key, nightSource: profile.nightSource, appleLoad: profile.appleLoad)
                precondition(betas.count == count, "\(key.rawValue) 的 β 先验个数 \(betas.count) 与回归块维度 \(count) 不一致")
                for beta in betas {
                    means.append(beta.mean)
                    variances.append(beta.sd * beta.sd)
                }
            case .indicator:
                // 工作日效应先验中心 0，SD 与水平相同（无文献值，让数据决定）
                means.append(0)
                variances.append(level.sd * level.sd)
            case .fourier(let harmonics, _, _), .anchoredFourier(let harmonics, _):
                // 每个谐波一对 (cos, sin) 系数，中心 0（R-4-4）；两种形式同一先验（R-P7-20）
                let sd = fourierPriorSD(for: key)
                for _ in 0..<(2 * harmonics) {
                    means.append(0)
                    variances.append(sd * sd)
                }
            }
        }
        let dimension = means.count
        var covariance = [Double](repeating: 0, count: dimension * dimension)
        for index in 0..<dimension {
            covariance[index * dimension + index] = variances[index]
        }
        let noiseSD = P.observationNoiseSD(for: key)
        return DLMState(
            prior: means,
            covariance: covariance,
            degreesOfFreedom: P.initialDegreesOfFreedom,
            scale: noiseSD * noiseSD
        )
    }

    /// 水平先验的 (中心, SD)。
    private static func levelPrior(
        for key: FeatureKey, profile: UserProfile, warmup: [Double]
    ) -> (center: Double, sd: Double) {
        let fallback = P.fallbackPrior(for: key)
        switch key {
        case .lnRMSSD:
            let sd = lnRMSSDPriorSD(age: profile.ageYears)
            // 规格 5.6：前 14 个 SCORED 夜只累积；第 15 夜起用前 14 夜经验均值替换先验均值。
            // 替换后不再叠加训练者上移（经验均值已包含个人水平）。
            if warmup.count >= P.lnRMSSDEmpiricalReplaceCount,
               let empirical = DeterministicStats.mean(Array(warmup.prefix(P.lnRMSSDEmpiricalReplaceCount))) {
                return (center: empirical, sd: sd)
            }
            let shift = profile.isRegularlyTrained ? P.lnRMSSDTrainedShift : 0
            return (center: lnRMSSDPriorMean(sex: profile.sex, age: profile.ageYears) + shift, sd: sd)
        case .sleepRHR:
            return windowedPrior(
                warmup: warmup, count: P.sleepRHRWarmupNights, sd: P.sleepRHRPriorSD,
                statistic: DeterministicStats.median, fallback: fallback
            )
        case .vo2Max:
            return windowedPrior(
                warmup: warmup, count: P.vo2MaxWarmupCount, sd: P.vo2MaxPriorSD,
                statistic: DeterministicStats.mean, fallback: fallback
            )
        case .walkingSpeed:
            return windowedPrior(
                warmup: warmup, count: P.walkingSpeedWarmupDays, sd: P.walkingSpeedPriorSD,
                statistic: DeterministicStats.mean, fallback: fallback
            )
        case .respiratoryRate:
            return windowedPrior(
                warmup: warmup, count: P.respiratoryRateWarmupNights, sd: P.respiratoryRatePriorSD,
                statistic: DeterministicStats.median, fallback: fallback
            )
        case .skinTemp, .spo2, .steps, .standHours, .sleepOnsetShift, .totalSleepTime, .walkingHeartRate, .heartRateRecovery:
            // 无文献先验：用 warmup 的均值与样本 SD。单值时样本 SD 不存在，用宽先验 SD；
            // SD 不低于观测噪声 SD（R-4-5），避免 warmup 全同值时协方差塌成 0。
            guard let mean = DeterministicStats.mean(warmup) else { return fallback }
            let sampleSD = DeterministicStats.sampleSD(warmup) ?? fallback.sd
            return (center: mean, sd: max(sampleSD, P.observationNoiseSD(for: key)))
        }
    }

    /// 对 warmup 前 `count` 个值取 `statistic` 作先验中心，SD 用规格给定值；warmup 为空时返回宽先验。
    private static func windowedPrior(
        warmup: [Double], count: Int, sd: Double,
        statistic: ([Double]) -> Double?, fallback: (center: Double, sd: Double)
    ) -> (center: Double, sd: Double) {
        guard let center = statistic(Array(warmup.prefix(count))) else { return fallback }
        return (center: center, sd: sd)
    }

    /// Fourier 系数先验 SD（R-4-4）。只有 lnRMSSD 与 sleepRHR 会带 Fourier 块（见 `menstrualPeriod`）；
    /// 其它键到这里是编程错误。
    private static func fourierPriorSD(for key: FeatureKey) -> Double {
        switch key {
        case .lnRMSSD:
            return P.lnRMSSDFourierPriorSD
        case .sleepRHR:
            return P.sleepRHRFourierPriorSD
        case .respiratoryRate, .skinTemp, .spo2, .vo2Max, .walkingSpeed,
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime, .walkingHeartRate, .heartRateRecovery:
            preconditionFailure("\(key.rawValue) 没有 Fourier 块，不应查询 Fourier 先验")
        }
    }
}
