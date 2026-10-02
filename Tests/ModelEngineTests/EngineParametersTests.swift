import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 规格 13「版本化常量回归测试」：钉死规格给出的每一个数值，并检查它们之间规格明说的关系。
/// 起草期裁定改过的值（R-1-3、R-8-1、R-9-2、R-4-7）按裁定后的值钉。
@Suite("EngineParameters：版本化常量回归")
struct EngineParametersTests {

    private typealias P = EngineParameters

    @Test("折扣因子 0.97 / 0.995 / 0.99 / 0.98；回归项比水平项更慢变；重选网格 0.95–0.98 含 δ_level")
    func discountFactors() {
        #expect(P.FeatureModel.levelDiscount == 0.97)
        #expect(P.FeatureModel.regressionDiscount == 0.995)
        #expect(P.FeatureModel.indicatorDiscount == 0.99)
        #expect(P.FeatureModel.varianceDiscount == 0.98)
        #expect(P.FeatureModel.regressionDiscount > P.FeatureModel.levelDiscount)
        #expect(P.FeatureModel.levelDiscountGrid == 0.95...0.98)
        #expect(P.FeatureModel.levelDiscountGrid.contains(P.FeatureModel.levelDiscount))
    }

    @Test("稳健更新 ν = 4、裁剪 ±3；Fourier 2 阶、默认周期 28 天、回归项 3 个")
    func robustUpdateAndBlocks() {
        #expect(P.FeatureModel.robustDegreesOfFreedom == 4)
        #expect(P.FeatureModel.residualClip == 3)
        #expect(P.FeatureModel.fourierHarmonics == 2)
        #expect(P.FeatureModel.defaultMenstrualCycleLengthDays == 28)
        #expect(P.FeatureModel.regressorCount == 3)
    }

    @Test("ln rMSSD 先验表：20–60 岁步长 5、两列 18 个数值逐位与规格 5.6 相同、两性随年龄严格递减、SD 分档")
    func lnRMSSDPriorTable() {
        let table = P.FeatureModel.lnRMSSDPriorTable
        #expect(table.map { $0.age } == [20, 25, 30, 35, 40, 45, 50, 55, 60])
        // 整列钉死（Double 字面量逐位相等，不需要容差）：改任一格都红。单独的单调性检查挡不住
        // 「女 30 岁 3.81 → 3.85」这类仍然递减的抄错，所以必须整列比。
        #expect(table.map { $0.female } == [4.03, 3.87, 3.81, 3.71, 3.61, 3.50, 3.43, 3.37, 3.33])
        #expect(table.map { $0.male } == [4.19, 3.99, 3.89, 3.76, 3.64, 3.53, 3.43, 3.37, 3.30])
        // 关系检查：两性都随年龄严格递减（整列断言红了时，这条说明是抄错了行序还是单个格）
        for (previous, next) in zip(table, table.dropFirst()) {
            #expect(next.female < previous.female)
            #expect(next.male < previous.male)
        }
        // 45 岁行是 SD 分档的边界；50、55 岁两性相等，60 岁男低于女——规格原表的形状，抄反两列时红
        #expect(table[5].age == P.FeatureModel.lnRMSSDPriorSDAgeBoundary)
        #expect(table[6].female == table[6].male && table[7].female == table[7].male)
        #expect(table[8].male < table[8].female)
        #expect(P.FeatureModel.lnRMSSDTableMinAge == 20)
        #expect(P.FeatureModel.lnRMSSDTableMaxAge == 60)
        #expect(P.FeatureModel.lnRMSSDPriorSDUnder45 == 0.60)
        #expect(P.FeatureModel.lnRMSSDPriorSDFrom45 == 0.55)
        #expect(P.FeatureModel.lnRMSSDPriorSDAgeBoundary == 45)
        #expect(P.FeatureModel.lnRMSSDTrainedShift == 0.25)
        #expect(P.FeatureModel.lnRMSSDEmpiricalReplaceCount == 14)
    }

    @Test("幂律外推：HRV0 / α0 / 参考年龄五个参数逐位钉死；60 岁处与表值衔接（误差 ≤0.06 ln）")
    func powerLawMeetsTableAtSixty() {
        // 规格 5.6：>60 岁 ln(HRV0) + α0·ln(age/30)，女 (43.7, −0.666)、男 (44.8, −0.804)。
        // 五个参数直接钉死（Double 字面量逐位相等）。下面的衔接检查**不能**替代这一步：
        // 男性把 α0 抄成女性的 −0.666 时 60 岁外推 3.341，与 3.30 只差 0.041，仍在 0.06 之内；
        // 抄成 −0.704 时差 0.014，同样逃过。只有反方向（女抄成男的 −0.804，差 0.11）会被衔接检查抓到。
        #expect(P.FeatureModel.lnRMSSDPowerLawFemale.hrv0 == 43.7)
        #expect(P.FeatureModel.lnRMSSDPowerLawFemale.alpha0 == -0.666)
        #expect(P.FeatureModel.lnRMSSDPowerLawMale.hrv0 == 44.8)
        #expect(P.FeatureModel.lnRMSSDPowerLawMale.alpha0 == -0.804)
        #expect(P.FeatureModel.lnRMSSDPowerLawReferenceAge == 30)
        // 衔接检查：60 岁外推 vs 表末行。女 3.316 vs 3.33（差 0.014），男 3.245 vs 3.30（差 0.055）。
        // 容差 0.06 只覆盖规格自身的分段拟合不连续（表值四舍五入到 0.01、Natarajan 的分段在 60 岁不严格连续）；
        // 男性的 0.055 离上限只有 0.005，所以这条是「公式形状没写错」的关系检查，不是对参数的约束。
        let ratio = log(60 / P.FeatureModel.lnRMSSDPowerLawReferenceAge)
        let female = log(P.FeatureModel.lnRMSSDPowerLawFemale.hrv0) + P.FeatureModel.lnRMSSDPowerLawFemale.alpha0 * ratio
        let male = log(P.FeatureModel.lnRMSSDPowerLawMale.hrv0) + P.FeatureModel.lnRMSSDPowerLawMale.alpha0 * ratio
        #expect(abs(female - 3.33) <= 0.06)
        #expect(abs(male - 3.30) <= 0.06)
    }

    @Test("其它特征先验：RHR 7 夜 / 5 bpm，VO2 3 次 / 5.7，步速 28 日 / 0.25 m/s，呼吸率 14 夜 / 1.0 rpm")
    func otherPriors() {
        #expect(P.FeatureModel.sleepRHRWarmupNights == 7)
        #expect(P.FeatureModel.sleepRHRPriorSD == 5)
        #expect(P.FeatureModel.vo2MaxWarmupCount == 3)
        #expect(P.FeatureModel.vo2MaxPriorSD == 5.7)
        #expect(P.FeatureModel.walkingSpeedWarmupDays == 28)
        #expect(P.FeatureModel.walkingSpeedPriorSD == 0.25)
        #expect(P.FeatureModel.respiratoryRateWarmupNights == 14)
        #expect(P.FeatureModel.respiratoryRatePriorSD == 1.0)
    }

    @Test("β 先验：β1 N(−0.03, 0.03²)、β2 N(+0.03, 0.04²)、β3 中心 0、β3' 中心 +0.55（1.1 bpm 的一半）；符号是规格的一部分")
    func betaPriors() {
        #expect(P.FeatureModel.strainBetaPriorMean == -0.03)
        #expect(P.FeatureModel.strainBetaPriorSD == 0.03)
        #expect(P.FeatureModel.totalSleepBetaPriorMean == 0.03)
        #expect(P.FeatureModel.totalSleepBetaPriorSD == 0.04)
        #expect(P.FeatureModel.bedtimeShiftBetaPriorMeanHRV == 0)
        #expect(P.FeatureModel.bedtimeShiftBetaPriorMeanRHR == 0.55)
        // 规格 5.3：高 strain 次夜 HRV 下降，睡得长 HRV 上升，晚睡 RHR 上升
        #expect(P.FeatureModel.strainBetaPriorMean < 0)
        #expect(P.FeatureModel.totalSleepBetaPriorMean > 0)
        #expect(P.FeatureModel.bedtimeShiftBetaPriorMeanRHR > 0)
    }

    @Test("观测噪声初值只含规格给出的 7 个特征，TST 以分钟计（R-4-7），且覆盖全部有 MDC95 的特征")
    func observationNoise() {
        let noise = P.FeatureModel.specifiedObservationNoiseSD
        #expect(Set(noise.keys) == [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .totalSleepTime, .vo2Max, .walkingSpeed])
        #expect(noise[.lnRMSSD] == 0.15)
        #expect(noise[.sleepRHR] == 2.0)
        #expect(noise[.respiratoryRate] == 1.0)
        #expect(noise[.skinTemp] == 0.3)
        #expect(noise[.totalSleepTime] == 33)      // 分钟，不是 1980 秒
        #expect(noise[.vo2Max] == 1.2)
        #expect(noise[.walkingSpeed] == 0.08)
        // 长期层要对有 MDC95 的特征做检验，这些特征的 DLM 必须有观测噪声初值（阶段 7 Task 18 的两个心肺通道在 `Cardio` 表里）
        #expect(Set(P.LongTerm.mdc95Single.keys).isSubset(of: Set(noise.keys).union(P.Cardio.observationNoiseSD.keys)))
        #expect(P.observationNoiseReestimationNights == 30)
        #expect(P.observationNoiseReestimationDifferenceFactor == 0.5)
    }

    @Test("协变量窗口：60 周期 z 化、28 周期中位入睡")
    func covariateWindows() {
        #expect(P.Covariates.zScoreWindowCycles == 60)
        #expect(P.Covariates.bedtimeMedianWindowCycles == 28)
        #expect(P.Covariates.zScoreWindowCycles > P.Covariates.bedtimeMedianWindowCycles)
    }

    @Test("样本质量：慢波阈值与 VitalsCore 同源、噪声方差 ×4、硬件更换 ×10 / 14 天")
    func sampleQuality() {
        #expect(P.minimumSlowWaveForReliableHRV == SleepRecord.minimumSlowWaveForReliableHRV)
        #expect(P.minimumSlowWaveForReliableHRV == 30 * 60)
        #expect(P.shortSlowWaveHRVNoiseVarianceMultiplier == 4)
        #expect(P.calibratingNoiseVarianceMultiplier == 4)
        #expect(P.hardwareChangeProcessNoiseMultiplier == 10)
        #expect(P.hardwareChangeDurationDays == 14)
    }

    @Test("SWC 带：0.5×SD、下限 0.06、28 日建立、此后每天以最近 28 行重算（R-F1）、7 日窗 ≥3（前 56 周期 ≥5）、Kiviniemi 10 日 / 1 SD / 2 天、剔除三种标签")
    func swcBand() {
        #expect(P.SWC.sdMultiplier == 0.5)
        #expect(P.SWC.minimumHalfWidth == 0.06)
        #expect(P.SWC.establishmentWindowCycles == 28)
        #expect(P.SWC.recomputeWindowCycles == 28)
        #expect(P.SWC.rollingWindowCycles == 7)
        #expect(P.SWC.rollingMinimumValidNights == 3)
        #expect(P.SWC.earlyRollingMinimumValidNights == 5)
        #expect(P.SWC.earlyPhaseCycles == 56)
        #expect(P.SWC.earlyPhaseCycles == 8 * 7)
        #expect(P.SWC.earlyRollingMinimumValidNights > P.SWC.rollingMinimumValidNights)
        #expect(P.SWC.earlyRollingMinimumValidNights <= P.SWC.rollingWindowCycles)
        #expect(P.SWC.kiviniemiWindowCycles == 10)
        #expect(P.SWC.kiviniemiSDMultiplier == 1)
        #expect(P.SWC.kiviniemiDeclineDays == 2)
        #expect(P.SWC.excludedLabels == [.exogenous, .travel, .transientImmune, .altitude, .feelingUnwell])
        // 规格 5.5：TRAINING / LATE / WEEKEND 不在剔除之列
        #expect(P.SWC.excludedLabels.isDisjoint(with: [.training, .late, .weekend]))
    }

    @Test("急性基线：t−21..t−7 共 15 个下标、最少 10 夜（R-1-3）、MAD×1.4826、典型范围 ±2 MAD、皮温 60 日去趋势、女性 ±0.3 °C")
    func baseline() {
        #expect(P.Baseline.lagStartDays == 21)
        #expect(P.Baseline.lagEndDays == 7)
        #expect(P.Baseline.lagStartDays - P.Baseline.lagEndDays + 1 == 15)
        #expect(P.Baseline.minimumValidNights == 10)
        #expect(P.Baseline.minimumValidNights < 15)
        #expect(P.Baseline.madToSigma == 1.4826)
        #expect(P.Baseline.typicalRangeMADMultiplier == 2)
        #expect(P.Baseline.skinTempDetrendWindowDays == 60)
        #expect(P.Baseline.femaleSkinTempMinimumHalfWidth == 0.3)
    }

    @Test("急性规则 R0–R4 阈值；R3 带内阈 = 2 MAD 换成 z（R-8-1）；R4 的呼吸率上限严于 R1")
    func acuteRules() {
        #expect(P.AcuteRules.contextThresholdMultiplier == 1.5)
        // 阶段 3 Task 2（2.1.0）：LUTEAL 追加进 R0 集合（裁定，规格 7.1 只列前四个）。
        #expect(P.AcuteRules.contextLabels == [.travel, .training, .late, .weekend, .luteal, .altitude, .clockShift])
        #expect(P.AcuteRules.rhrZTrigger == 2)
        #expect(P.AcuteRules.lnRMSSDZTrigger == -2)
        #expect(P.AcuteRules.exogenousRespiratoryZCeiling == 1.5)
        #expect(P.AcuteRules.exogenousSkinTempZCeiling == 1.5)
        #expect(P.AcuteRules.spo2DropPoints == 0.5)
        #expect(P.AcuteRules.exogenousRecoveryMarginBPM == 2)
        #expect(P.AcuteRules.candidateRHRMarginBPM == 4)
        #expect(P.AcuteRules.candidateMinimumStreak == 2)
        #expect(P.AcuteRules.secondaryZTrigger == 2)
        #expect(P.AcuteRules.transientImmuneWindow == 3...4)
        #expect(P.AcuteRules.hotNightSkinTempZ == 2)
        #expect(P.AcuteRules.hotNightRespiratoryZCeiling == 1)
        #expect(P.AcuteRules.redEscalationWindowDays == 7)
        // R-8-1：inBandZ × 1.4826 = 2（典型范围 ±2 MAD）。容差 1e-12：一次除法一次乘法的舍入。改回 2.0 就差 0.97。
        #expect(abs(P.AcuteRules.inBandZ * P.Baseline.madToSigma - P.Baseline.typicalRangeMADMultiplier) <= 1e-12)
        #expect(abs(P.AcuteRules.inBandZ - 1.349) <= 0.001)
        // 热夜与外源的区分就靠呼吸率上限这一格：R4 的 1.0 必须严于 R1 的 1.5
        #expect(P.AcuteRules.hotNightRespiratoryZCeiling < P.AcuteRules.exogenousRespiratoryZCeiling)
        // 急性层自己打的两个标签不参与 R0
        #expect(P.AcuteRules.contextLabels.isDisjoint(with: [.exogenous, .transientImmune]))
    }

    @Test("确认层 CUSUM：k 0.5、起始阈值 3.0（R-9-2）、ARL0 120 天、10⁴ 条模拟、次夜确认；次要通道门 3 夜、z ≥ 2（= R2 次要通道阈，2.2.0）")
    func cusum() {
        #expect(P.CUSUM.k == 0.5)
        #expect(P.CUSUM.iidInitialThreshold == 3.0)
        #expect(P.CUSUM.targetARL0Days == 120)
        #expect(P.CUSUM.calibrationSimulations == 10_000)
        #expect(P.CUSUM.redConfirmationNights == 2)
        #expect(P.CUSUM.secondaryGateNights == 3)
        #expect(P.CUSUM.secondaryGateZ == 2)
        #expect(P.CUSUM.secondaryGateZ == P.AcuteRules.secondaryZTrigger)
    }

    @Test("长期层：每 28 天检 56 天累计、90% CrI、2.77×SEM、周样本 ≥4、MDC95（TST 以分钟计）与 MCID 表")
    func longTerm() throws {
        #expect(P.LongTerm.evaluationIntervalDays == 28)
        #expect(P.LongTerm.cumulativeWindowDays == 56)
        #expect(P.LongTerm.cumulativeWindowDays == 2 * P.LongTerm.evaluationIntervalDays)
        #expect(P.LongTerm.credibleLevel == 0.90)
        #expect(P.LongTerm.mdcMultiplier == 2.77)
        #expect(P.LongTerm.minimumWeeklySamples == 4)
        #expect(P.LongTerm.mdc95Single == [
            .vo2Max: 3.3, .walkingSpeed: 0.22, .sleepRHR: 4.7, .lnRMSSD: 0.23, .respiratoryRate: 1.4, .totalSleepTime: 91,
            .walkingHeartRate: 6, .heartRateRecovery: 10,
        ])
        // ln rMSSD 0.075：裁定 R-F2（ModelEngine 2.11.0）；两个心肺通道 3 / 3 bpm：阶段 7 Task 18（裁定值）。
        #expect(P.LongTerm.mcid == [
            .vo2Max: 1.0, .walkingSpeed: 0.05, .sleepRHR: 2.0, .lnRMSSD: 0.075, .walkingHeartRate: 3, .heartRateRecovery: 3,
        ])
        // 文献里 MCID 一律小于单次 MDC95；相反就是把两列抄反了
        for (key, value) in P.LongTerm.mcid {
            let mdc = try #require(P.LongTerm.mdc95Single[key])
            #expect(value < mdc)
        }
    }

    @Test("行为层：≥4 周、P(slope<0) > 0.95、步数 −1000/日、睡眠中点 SD +30 分钟（秒）、红色后 14 天屏蔽")
    func behavior() {
        #expect(P.Behavior.minimumWeeks == 4)
        #expect(P.Behavior.probabilityThreshold == 0.95)
        #expect(P.Behavior.stepsPracticalThreshold == 1_000)
        #expect(P.Behavior.sleepMidpointSDPracticalThreshold == 1_800)
        #expect(P.Behavior.suppressionAfterRedDays == 14)
    }

    @Test("冷启动：第 w 周首日下标 = (w−1)×7；第 5 周 = 28 夜、第 9 周 = 56 夜；各层启用周（SWC 带的 28 = 第 5 周首日）；缺失 14 / 60 天重置；引擎版本 2.1.0")
    func coldStart() {
        #expect(P.ColdStart.firstDayIndex(ofWeek: 1) == 0)
        #expect(P.ColdStart.firstDayIndex(ofWeek: 4) == 21)
        #expect(P.ColdStart.firstDayIndex(ofWeek: 5) == 28)
        #expect(P.ColdStart.firstDayIndex(ofWeek: 9) == 56)
        #expect(P.ColdStart.firstDayIndex(ofWeek: 27) == 182)
        #expect(P.ColdStart.firstDayIndex(ofWeek: 0) == 0)
        #expect(P.ColdStart.firstDayIndex(ofWeek: -3) == 0)
        #expect(P.ColdStart.acuteRulesStartWeek == 5)
        #expect(P.ColdStart.acuteRulesMinimumScoredNights == 28)
        #expect(P.ColdStart.acuteCUSUMStartWeek == 9)
        #expect(P.ColdStart.acuteCUSUMMinimumScoredNights == 56)
        #expect(P.ColdStart.behaviorStartWeek == 9)
        #expect(P.ColdStart.longTermStartWeek == 27)
        #expect(P.ColdStart.discountReselectionWeek == 12)
        #expect(P.ColdStart.detectorResetMissingDays == 14)
        #expect(P.ColdStart.coldStartResetMissingDays == 60)
        #expect(P.ColdStart.coldStartResetMissingDays > P.ColdStart.detectorResetMissingDays)
        // 规格 14：第 5 周 = ≥28 夜、第 9 周 = ≥56 夜，两种表述必须指向同一天
        #expect(P.ColdStart.firstDayIndex(ofWeek: P.ColdStart.acuteRulesStartWeek) == P.ColdStart.acuteRulesMinimumScoredNights)
        #expect(P.ColdStart.firstDayIndex(ofWeek: P.ColdStart.acuteCUSUMStartWeek) == P.ColdStart.acuteCUSUMMinimumScoredNights)
        // 规格 14「第 4 周 SWC 带初版」= 满 28 个周期 = 第 5 周首日下标 28（R-1-4）。带的门槛只有
        // `SWC.establishmentWindowCycles` 这一处，不另设 `ColdStart.swcBandStartWeek`（第 4 周首日是 21，不是带的起点）
        #expect(P.SWC.establishmentWindowCycles == P.ColdStart.firstDayIndex(ofWeek: 5))
        // 层的先后：SWC 带（不晚于急性规则）→ 急性规则 → 折扣重选 → CUSUM/行为 → 长期
        #expect(P.SWC.establishmentWindowCycles <= P.ColdStart.firstDayIndex(ofWeek: P.ColdStart.acuteRulesStartWeek))
        #expect(P.ColdStart.acuteRulesStartWeek < P.ColdStart.acuteCUSUMStartWeek)
        #expect(P.ColdStart.acuteCUSUMStartWeek == P.ColdStart.behaviorStartWeek)
        #expect(P.ColdStart.behaviorStartWeek < P.ColdStart.discountReselectionWeek)
        #expect(P.ColdStart.discountReselectionWeek < P.ColdStart.longTermStartWeek)
        // 阶段 3 Task 2：校准夜不进检测器、黄体期分层改变数值结果 → minor 升到 2.1.0（计划「命名与版本」表）。
        // 2026-09-24：确认层次要通道门、行为层去月份项（回放推荐组合，控制者裁定）改变数值结果 → 2.2.0。
        // 同日：R4 热夜的皮温不计入门（回放报告第 9.4 节，控制者裁定）改变数值结果 → 2.3.0。
        // 阶段 4 Task 3：公共假日进 WEEKEND 与工作日二值项（按地区静态休息日表）改变数值结果 → 2.4.0。
        // 阶段 4 Task 4：WHOOP 硬件更换的触发（×10 / 14 天、检测器与 SWC 重置、基线下界）改变有更换行的序列 → 2.5.0。
        // 阶段 4 Task 5：δ_level 第 12 周重选（快照新增 discountSelection）与 R4-4-1（×10 只加在水平那一格）→ 2.6.0。
        // 控制者裁定 R4-5-1：确认层冻结上限 28 天（快照 CUSUMState 新增 positiveStreakDays，回放报告第 11 节）→ 2.7.0。
        // 控制者裁定 R4-5-2：`.regressionOnly` 部分更新改为限制增益的全矩阵 Joseph 形式（跨块协方差随回归块更新，保持正定）→ 2.8.0。
        // 阶段 4 收口：规格 12 模型状态损坏兜底（协方差正定进采纳条件、每周状态与回退 / 重新初始化；快照新增 stateGuards）→ 2.9.0。
        // 实地核对 1，裁定 R-F1：SWC 带建立后每天以最近 28 行重算（取代 R-1-4 的每 28 天以 60 日窗）→ 2.10.0。
        // 裁定 R-F2：长期层加 ln rMSSD（专用趋势滤波器，快照新增 longTermTrends；MCID 0.075）→ 2.11.0。
        // 阶段 7 Task 14，裁定 R-P7-23：协变量缺失改为高斯边缘化（统计量已建立时缺列不再整条丢掉 HRV / 睡眠 RHR 观测）→ 2.12.0
        //（版本按合入先后，R-P7-37 / R-P7-D6：T14 先于 T11 合入）。
        // 阶段 7 Task 16，裁定 R-P7-26：坡度档滞回（SWC 状态新增持续带位置，输出新增 sustainedBand）→ 2.13.0（按合入先后，R-P7-H6）。
        // 阶段 7 车道 I T33a：`UserProfile.nightSource`，Apple Watch 档案的回归块两列、不用慢波 HRV 规则（WHOOP 逐位不变）→ 2.14.0。
        // 阶段 7 Task 11 第四轮（裁定 R-P7-C12、C13）：急性层采纳 A3 的 4-01（逐通道下限 + z 基 R1 判据）→ 2.15.0（Mac 分支上原标 2.14.0，按合入先后顺延）。
        // 阶段 7 车道 I T38 第二部分：只有 SDNN 的 Apple Watch 的坡度（SWC 带读 ln SDNN）→ 2.16.0。
        // 阶段 7 Task 15：生产打 CLOCK_SHIFT 与 FEELING_UNWELL（T15₀；引擎规则不变，升版让旧行按新标签重放一次）→ 2.17.0。
        // 阶段 7 Task 18：长期层加步行平均心率与心率恢复两个通道（其余特征逐位不变）→ 2.18.0。
        // 阶段 7 车道 I T33b：Apple 档案用白天负荷（strain 槽 + 回归块三列，L1；WHOOP 逐位不变）→ 2.19.0。
        #expect(ModelEngine.version == "2.19.0")
    }
}
