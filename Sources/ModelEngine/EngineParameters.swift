import Foundation
import VitalsCore

/// 阶段 2 的全部规格常量 —— 模型层（规格 5.1–5.7）。检测层（规格 7.x、14）在 `EngineParameters+Detection.swift`。
///
/// 规则（Global Constraints「常量集中在 EngineParameters」；起草期裁定 R-1-2）：
/// - 每条带规格章节号与来源。规格版本 2026-09-12；核对日期 2026-09-17。「置信」照抄规格第 15 节。
/// - **规格给了数值的常量只在这里出现；规格没给数值的不在这里出现。** 后者由消费它的任务在自己的
///   `extension EngineParameters.X { … }` 里补，每条带 `// 裁定值，规格未给：<理由>` 注释，
///   让规格值与工程裁定一眼可分。
/// - 起草期裁定改过的规格值（R-1-3、R-8-1、R-9-2、R-4-7）在各自条目里同时写原值与裁定编号。
/// - 上下文标签的判定阈值（TRAVEL ≥2 h、TRAINING P90、LATE 60 min、WEEKEND）不在这里：
///   标签由 Ingestion 层打，阈值在 `VitalsCore.ContextLabeler`（`minimumTravelOffsetChange`、
///   `maximumTravelDays`、`lateOnsetThreshold`），P90 窗口由 Task 17 裁定（R-17-3）。
public enum EngineParameters {

    // MARK: - 规格 5.6 / 5.7 样本质量（顶层：FeatureRow 与 Task 6 直接引用）

    /// 规格 5.6：慢波睡眠不足此时长（秒）的夜，HRV 观测噪声方差 ×4。与 VitalsCore 共用同一个常量，不抄第二份。
    public static let minimumSlowWaveForReliableHRV: TimeInterval = SleepRecord.minimumSlowWaveForReliableHRV
    /// 规格 5.6：慢波不足时 HRV 观测噪声**方差**倍数（WHOOP HRV 向最后一段慢波加权，SWS 极短时算法退化）。
    public static let shortSlowWaveHRVNoiseVarianceMultiplier: Double = 4
    /// 规格 5.7：`user_calibrating` 的夜 HRV/RHR 观测噪声**方差**倍数；与慢波不足叠加为 ×16。
    public static let calibratingNoiseVarianceMultiplier: Double = 4
    /// 规格 5.7：检测到 WHOOP 硬件更换后，水平项过程噪声临时 ×10（让基线快速重估而不丢历史）。
    /// 阶段 2 只实现状态与递减（R-6-2）；触发在阶段 4 Task 4（设置里登记的更换日期 → `FeatureRow.hardwareChanged`，
    /// 作用的键见 `hardwareChangeFeatureKeys`）。
    public static let hardwareChangeProcessNoiseMultiplier: Double = 10
    /// 规格 5.7：×10 持续 14 天。
    public static let hardwareChangeDurationDays: Int = 14
    /// 规格 5.6 / 15「观测噪声初值」：≥30 个 SCORED 夜后在线重估。
    public static let observationNoiseReestimationNights: Int = 30
    /// 规格 5.6：重估值 = 一阶差分方差的一半。
    public static let observationNoiseReestimationDifferenceFactor: Double = 0.5

    // MARK: - 规格 5.1 / 5.3 / 5.6 特征模型

    /// 折扣 DLM 的结构常量与先验。来源：West & Harrison；pydlm 默认区间；Natarajan 2020；npj Digital Medicine 2020。置信 中。
    /// 规格没给的（趋势块折扣、Fourier 块折扣、n 初值、β 的 SD 补值、四个补的观测噪声）由 Task 4 在
    /// `extension EngineParameters.FeatureModel` 里补（R-4-2）。
    public enum FeatureModel {

        // 折扣因子（规格 5.1、15「δ_level / δ_reg / δ_dummy / 方差折扣 = 0.97 / 0.995 / 0.99 / 0.98」）

        /// δ_level：局部水平块。规格 5.1：12 周后在 `levelDiscountGrid` 上按一步预测对数似然重选
        ///（重选周见 `ColdStart.discountReselectionWeek`）。
        public static let levelDiscount: Double = 0.97
        /// 规格 5.1：重选网格 0.95–0.98。规格只给区间没给步长，步长由做重选的任务裁定。
        public static let levelDiscountGrid: ClosedRange<Double> = 0.95...0.98
        /// δ_regression：β 块。
        public static let regressionDiscount: Double = 0.995
        /// δ_dummy：工作日/非工作日二值项。
        public static let indicatorDiscount: Double = 0.99
        /// 观测方差（共轭 inverse-gamma 在线估计）的折扣。
        public static let varianceDiscount: Double = 0.98
        /// 规格 5.1、15「观测更新」：Student-t 稳健更新的自由度 ν ≈ 4（等价于对 |标准化残差| > 2 的观测自动降权）。
        public static let robustDegreesOfFreedom: Double = 4
        /// 规格 5.1：标准化残差裁剪在 ±3。
        public static let residualClip: Double = 3
        /// 规格 5.1：女性且有月经记录时加 2 阶 Fourier 周期项。
        public static let fourierHarmonics: Int = 2
        /// 规格 5.1：周期取用户实际中位周期长度，无记录时默认 28 天。
        public static let defaultMenstrualCycleLengthDays: Double = 28
        /// 规格 5.3：回归项个数 —— β1 z(Strain_{t−1})、β2 z(TST_t)、β3 bedtimeShift_t。
        public static let regressorCount: Int = 3

        // ln rMSSD 先验表（规格 5.6：ln(Natarajan 2020 Fitbit 800 万人 6–7am 时段 RMSSD 中位数)，单位 ln ms）

        /// 按 5 岁 × 性别的先验均值，年龄升序。SD 分档见 `lnRMSSDPriorSDUnder45` / `lnRMSSDPriorSDFrom45`。
        public static let lnRMSSDPriorTable: [(age: Double, female: Double, male: Double)] = [
            (20, 4.03, 4.19),
            (25, 3.87, 3.99),
            (30, 3.81, 3.89),
            (35, 3.71, 3.76),
            (40, 3.61, 3.64),
            (45, 3.50, 3.53),
            (50, 3.43, 3.43),
            (55, 3.37, 3.37),
            (60, 3.33, 3.30),
        ]
        /// 表的年龄下限（Natarajan 表不含 <20 岁）。
        public static let lnRMSSDTableMinAge: Double = 20
        /// 表的年龄上限；规格 5.6：>60 走幂律外推。
        public static let lnRMSSDTableMaxAge: Double = 60
        /// 规格 5.6：>60 岁幂律 ln(HRV0) + α0·ln(age/30)，女 HRV0 = 43.7、α0 = −0.666。
        public static let lnRMSSDPowerLawFemale: (hrv0: Double, alpha0: Double) = (43.7, -0.666)
        /// 规格 5.6：男 HRV0 = 44.8、α0 = −0.804。
        public static let lnRMSSDPowerLawMale: (hrv0: Double, alpha0: Double) = (44.8, -0.804)
        /// 幂律公式里的参考年龄 30。
        public static let lnRMSSDPowerLawReferenceAge: Double = 30
        /// 规格 5.6 表末列：45 岁前先验 SD 0.60（已含 0.15 的设备/人群不确定性）。
        public static let lnRMSSDPriorSDUnder45: Double = 0.60
        /// 规格 5.6：45 岁起（含 >60 外推）0.55。
        public static let lnRMSSDPriorSDFrom45: Double = 0.55
        /// SD 分档年龄。
        public static let lnRMSSDPriorSDAgeBoundary: Double = 45
        /// 规格 5.6、15：自述规律训练者可选 +0.25 ln（WHOOP 会员中位数比一般可穿戴人群高 0.21–0.30 ln）。
        public static let lnRMSSDTrainedShift: Double = 0.25
        /// 规格 5.6：前 14 个 SCORED 夜只累积；第 15 夜起用前 14 夜经验均值替换先验均值（Task 14 认领，R-4-6）。
        public static let lnRMSSDEmpiricalReplaceCount: Int = 14

        // 其它特征先验（规格 5.6「其他特征」表）

        /// 睡眠 RHR：前 7 夜中位数（WHOOP 与 Apple Vitals 都用 7 夜）。
        public static let sleepRHRWarmupNights: Int = 7
        /// 睡眠 RHR 先验 SD 5 bpm。
        public static let sleepRHRPriorSD: Double = 5
        /// VO2 max：前 3 次合格估计的均值。
        public static let vo2MaxWarmupCount: Int = 3
        /// VO2 max 先验 SD 5.7 mL/kg/min（Nes 2011 SEE；HUNT 只提供年龄斜率）。
        public static let vo2MaxPriorSD: Double = 5.7
        /// 步速：前 4 周均值，即前 28 个日均值。
        public static let walkingSpeedWarmupDays: Int = 28
        /// 步速先验 SD 0.25 m/s（Studenski 人群与测量域不匹配，不用作先验中心）。
        public static let walkingSpeedPriorSD: Double = 0.25
        /// 呼吸率：前 14 夜中位数（Miller 2020）。
        public static let respiratoryRateWarmupNights: Int = 14
        /// 呼吸率先验 SD 1.0 rpm。
        public static let respiratoryRatePriorSD: Double = 1.0

        // β 先验（规格 5.3：中心取人群报道效应的一半，SD 同量级；低置信，需在线学习）
        // 规格只给了 HRV 的 β1、β2 全参数与 β3 / β3' 的中心；RHR 的 β1'、β2' 与两个 β3 的 SD 由 Task 4 补（R-4-3）。

        /// β1（z(Strain_{t−1}) → ln rMSSD）先验 N(−0.03, 0.03²)：高 strain 次夜 HRV 下降。ln 尺度、z 单位。
        public static let strainBetaPriorMean: Double = -0.03
        public static let strainBetaPriorSD: Double = 0.03
        /// β2（z(TST_t) → ln rMSSD）先验 N(+0.03, 0.04²)：睡得长 HRV 上升。
        public static let totalSleepBetaPriorMean: Double = 0.03
        public static let totalSleepBetaPriorSD: Double = 0.04
        /// β3（bedtimeShift → ln rMSSD）先验中心 0。
        public static let bedtimeShiftBetaPriorMeanHRV: Double = 0
        /// β3'（bedtimeShift → 睡眠 RHR）先验中心 +0.55 bpm/小时：npj Digital Medicine 2020 大学生 255,736 夜，
        /// 晚睡 1 小时 RHR +1.1 bpm，取一半。
        public static let bedtimeShiftBetaPriorMeanRHR: Double = 0.55

        // 观测噪声初值（规格 5.6、15：Dial 2025（4.0）保守上调；5.0/MG 无同行评审验证。置信 中）

        /// 规格明确给出的观测噪声初值，**标准差**，与该特征的 DLM 观测值同单位（S 初值 = 此值²）。
        /// `totalSleepTime` 的观测值是分钟（R-4-7），所以这里是 33 而不是 1980 秒。
        /// 规格没给的键（spo2、steps、standHours、sleepOnsetShift）不在此表，由 Task 4 裁定并注明。
        public static let specifiedObservationNoiseSD: [FeatureKey: Double] = [
            .lnRMSSD: 0.15,            // ln ms
            .sleepRHR: 2.0,            // bpm
            .respiratoryRate: 1.0,     // rpm
            .skinTemp: 0.3,            // °C
            .totalSleepTime: 33,       // 分钟（规格 33 min；R-4-7 观测值单位为分钟）
            .vo2Max: 1.2,              // mL/kg/min
            .walkingSpeed: 0.08,       // m/s
        ]
    }

    // MARK: - 规格 5.2 / 5.3 协变量窗口（仅 HRV 与睡眠 RHR 模型）

    /// z 化与中位入睡的窗口长度。最少样本数、秒数换算等规格没给的常量由 Task 5 在
    /// `extension EngineParameters.Covariates` 里补（R-5-2）。
    public enum Covariates {
        /// 规格 5.3：Strain 与 TST 先做 60 日个体 z 化再入模。按周期下标计，不按日历日。
        public static let zScoreWindowCycles: Int = 60
        /// 规格 5.2 LATE 与 5.3 bedtimeShift 都相对 28 日中位入睡时刻。
        public static let bedtimeMedianWindowCycles: Int = 28
    }

    // MARK: - 规格 5.5 HRV 决策带

    /// SWC 带。来源：Vesterinen 2016；Javaloyes 2019；Bellenger 2021；Plews 2014；Kiviniemi 2007。置信 高。
    /// 建立窗与重算窗的最少有效夜、Kiviniemi 10 日窗的最少有效夜规格没给，由 Task 11 补（R-11-1）。
    public enum SWC {
        /// 规格 5.5、15：SWC = 0.5 × SD(每日 ln rMSSD)。
        public static let sdMultiplier: Double = 0.5
        /// 规格 5.5、15：带宽下限 0.06（WHOOP ln RMSSD 对 ECG 的 LoA ±5.9%，带宽不应窄于设备误差）。
        public static let minimumHalfWidth: Double = 0.06
        /// 只有 SDNN 的 Apple Watch 的坡度（阶段 7 车道 I T38 第二部分）：带里是 ln SDNN 时的半宽下限。第 29 节 AN 表的预注册选中
        ///（f 0.20 · g 1）：ln SDNN 夜间设备噪声约 0.30，7 夜均值约 0.11，带宽不宜窄于它。
        public static let sdnnMinimumHalfWidth: Double = 0.20
        /// 同上的样本数门（g）：一夜至少这么多条 SDNN 样本才算有值（`AppleNightAssembler` 按它填 `RecoveryRecord.hrvSDNN`）。
        public static let sdnnMinimumSamples: Int = 1
        /// 规格 5.5：SD 取 4 周基线期每日值（前 28 天）。建立窗 `rows[t−28..<t]`，初版在下标 ≥ 28 可用（R-1-4）。
        /// 规格 14「第 4 周（WHOOP 校准期已过）SWC 带初版」指的就是满 28 个周期，即第 5 周首日下标 28；
        /// 带的门槛只有这一个常量，`ColdStart` 不另设 `swcBandStartWeek`（第 4 周首日是 21，不是带的起点）。
        public static let establishmentWindowCycles: Int = 28
        /// 规格 5.5「此后 60 日滚动或每 4 周重算」→ 裁定 R-F1（实地核对 1，2026-09-24，取代 R-1-4 的「每 28 天以最近 60 日窗重算」）：
        /// 建立之后**每天**用最近 28 行重算中心与半宽（`rows[t−28..<t]`，不含当夜，≥ 14 个合格夜，下限 0.06、标签剔除与硬件更换下界不变）。
        /// 一眼坡度量「今天相对最近 4 周的常态」（规格 5.5「4 周基线」；Vesterinen 2016、Javaloyes 2019 的 4 周基线）；更长的趋势是长期层与
        /// 行为层的事，在周报里温和地出现。依据：机主的真实数据上旧口径 7 日均值有 56% 的可评估日落在带下、最长连续 11 天，重算当天从 Care
        /// 直接跳 Go 连续 5 天，而机主自述 8 月起没察觉到变化（急性红色那几夜与他记得的作息对得上）；每日 60 日窗仍有 40% 带下，每日 28 日窗 16% / 76% / 8%、最长 2 天，
        /// 是唯一仍有 Go 日、段又短的选项（`docs/replay-results.md` 第 13 节是合成人群上的前后对照）。
        public static let recomputeWindowCycles: Int = 28
        /// 规格 5.5：比较量 = 7 日滚动 ln rMSSD 均值。
        public static let rollingWindowCycles: Int = 7
        /// 规格 5.5、15「7 日窗有效夜 ≥3」。
        public static let rollingMinimumValidNights: Int = 3
        /// 规格 5.5、15：前 8 周 ≥5。
        public static let earlyRollingMinimumValidNights: Int = 5
        /// 「前 8 周」换成周期数：8 × 7 = 56。
        public static let earlyPhaseCycles: Int = 56
        /// 规格 5.5 Kiviniemi 2007 日级触发：单夜 ln rMSSD < 10 日均值 − 1 SD。
        public static let kiviniemiWindowCycles: Int = 10
        public static let kiviniemiSDMultiplier: Double = 1
        /// 规格 5.5 Kiviniemi 2007：或连续 2 天下降。
        public static let kiviniemiDeclineDays: Int = 2
        /// 规格 5.5 末条：带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE 标签的夜不参与带的判定；阶段 7 Task 15 加 ALTITUDE 与 FEELING_UNWELL。
        public static let excludedLabels: Set<ContextLabel> = [.exogenous, .travel, .transientImmune, .altitude, .feelingUnwell]
    }
}
