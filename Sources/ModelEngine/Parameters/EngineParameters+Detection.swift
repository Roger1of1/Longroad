import Foundation
import VitalsCore

// 检测层常量（规格 7.1–7.3、7.5、14）。与 `EngineParameters.swift` 同一条规则：只收规格给了数值的。
extension EngineParameters {

    // MARK: - 规格 7.1 滞后稳健基线

    /// 来源：Miller 2020（刻意滞后以免基线被发病早期抬升吸收）；Alavi 2022。置信 高。
    public enum Baseline {
        /// 规格 7.1、15：基线窗起点 t−21 夜。
        public static let lagStartDays: Int = 21
        /// 规格 7.1、15：基线窗终点 t−7 夜。窗 = `rows[t−21...t−7]`，闭区间，15 个下标（R-1-3）。
        public static let lagEndDays: Int = 7
        /// 最少有效夜 **10**（R-1-3）。规格 7.1 原文 14：在 15 个下标里要求 ≥14 有效，按可穿戴常见的 10% 缺失率，
        /// 基线约 45% 的日子不可用，属规格设计缺陷；规格 7.1 已同步改（本任务 Step 3 末段）。
        public static let minimumValidNights: Int = 10
        /// 阶段 7 Task 13（裁定 R-P7-38）：白天零步心率辅助 z 的分母下限，bpm（计划 T13「下限 1.5 bpm」）。
        public static let daytimeZeroStepHeartRateFloor: Double = 1.5
        /// 规格 7.1：z = (x − median) / (1.4826 × MAD)。
        public static let madToSigma: Double = 1.4826
        /// 规格 7.1、15：个人典型范围 = 中位数 ± 2 × MAD（近似 Alavi 2022 的 +3 bpm）。
        public static let typicalRangeMADMultiplier: Double = 2.0
        /// 规格 7.1：皮温先做 60 日去趋势（减去 60 日滚动中位数）。
        public static let skinTempDetrendWindowDays: Int = 60
    }

    // MARK: - 规格 7.1 急性规则 R0–R4

    /// 全部只用 recovery / sleep / cycle 汇总字段；z 来自 `Baseline`。
    /// 来源：WHOOP 2026 饮酒；SLEEP 2021；Alavi 2022；Miller 2020；Smarr 2020；Hajduczok 2021；BMC Med 2025。置信 中。
    /// R1 里「REM 缩短 / TST 缩短」的幅度规格没给，由 Task 8 在 `extension EngineParameters.AcuteRules` 里补（R-8-3）。
    public enum AcuteRules {
        /// R0：当夜带 TRAVEL / TRAINING / LATE / WEEKEND 时确认层阈值 h × 1.5，且当夜不允许单独触发。
        public static let contextThresholdMultiplier: Double = 1.5
        /// R0 看的标签集合。EXOGENOUS / TRANSIENT_IMMUNE 是急性层自己打的，不参与 R0。
        /// LUTEAL 是阶段 3 Task 2 的裁定追加（规格 7.1 只列前四个）：黄体期 RHR +2.7–3.9 bpm 与 R0 四标签同量级，
        /// 同相位夜不足 10、分层基线退回标准窗时靠它把确认层阈值 ×1.5、当夜不单独触发；校准残差同样剔除
        ///（`Runner.calibrationExcludedLabels` 由本集合派生）。录入 2026-09-18，ModelEngine 2.1.0。
        /// 阶段 7 Task 15：加 ALTITUDE（×1.5）与 CLOCK_SHIFT（×1.25），倍数表在 `EngineParameters.Labels`。
        public static let contextLabels: Set<ContextLabel> = [.travel, .training, .late, .weekend, .luteal, .altitude, .clockShift]
        /// R1 / R2 / R4 共用：RHR_z ≥ 2 视为升高。
        public static let rhrZTrigger: Double = 2.0
        /// R1 / R4 共用：ln rMSSD_z ≤ −2 视为下降。
        public static let lnRMSSDZTrigger: Double = -2.0
        /// R1：RR_z 必须 < 1.5（饮酒不升呼吸率，感染必升）。
        public static let exogenousRespiratoryZCeiling: Double = 1.5
        /// R1：皮温_z 必须 < 1.5。
        public static let exogenousSkinTempZCeiling: Double = 1.5
        /// R1：SpO2 较前一夜下降 ≥0.5 点算睡眠变差。ModelEngine 2.14.0 起生产不再用（被 z 基判据取代：SpO₂ 实测噪声约 2.3 点，
        /// −0.5 点约 44% 的夜偶然满足，审计第 7 项、缺陷 8；裁定 R-P7-16、R-P7-C13），只留给 `AcuteTuning.legacy`（回放实验室的现行行）。
        public static let spo2DropPoints: Double = 0.5
        /// R1 关闭条件：次夜 RHR 回到 < 基线 + 2 bpm。
        public static let exogenousRecoveryMarginBPM: Double = 2.0
        /// R2：RHR ≥ 基线 + 4 bpm（Alavi 2022 阈值）。
        public static let candidateRHRMarginBPM: Double = 4.0
        /// R2：连续 ≥2 夜。
        public static let candidateMinimumStreak: Int = 2
        /// R2 次要通道：RR_z ≥ 2（≈ +1.0 rpm）或皮温_z ≥ 2 至少 1 夜同向。
        public static let secondaryZTrigger: Double = 2.0
        /// R3：R2 推送后第 3–4 夜全部通道回到带内 → TRANSIENT_IMMUNE（疫苗反应 4 夜内回基线）。
        /// 夜序以簇第一夜（`AcuteRuleState.clusterStartDay`）为第 1 夜：第 n 夜的 dayIndex = clusterStartDay + n − 1（Task 8 审查发现 2）。
        public static let transientImmuneWindow: ClosedRange<Int> = 3...4
        /// R3「回到带内」= 回到典型范围 ±2 MAD 之内。z 以 1.4826 × MAD 为单位，
        /// 所以带内阈是 2 / 1.4826 ≈ 1.349，不是 2（R-8-1）。
        public static let inBandZ: Double = Baseline.typicalRangeMADMultiplier / Baseline.madToSigma
        /// R4 热夜：皮温_z ≥ 2。
        public static let hotNightSkinTempZ: Double = 2.0
        /// R4 热夜：RR_z < 1 时不视为发热（卧室 >24 °C 即可产生同样组合）。
        public static let hotNightRespiratoryZCeiling: Double = 1.0
        /// 规格 7.1 推送规则：红色后同一事件 7 天内最多再报 1 次升级。
        /// 引擎不消费（确认红色照常逐次输出）；推送层（阶段 4 Task 12，`AppCore.AcutePushPolicy`）用它做两件事：红夜与上一个红夜
        /// 相隔超过它即新事件；以事件首推日为锚、每它这么多天一个窗、每窗至多一条升级。
        public static let redEscalationWindowDays: Int = 7
    }

    // MARK: - 规格 7.1 确认层 CUSUM

    /// 单变量单边 CUSUM，主通道睡眠 RHR。来源：Siegmund 1985；Mishra 2020（健康期 0.29 次/30 天）。置信 中。
    /// 校准预算（模拟长度、二分轮数、φ 的最少残差数）规格没给，由 Task 10 在 `extension EngineParameters.Calibration` 里补（R-2-4）。
    public enum CUSUM {
        /// 规格 7.1、15：k = 0.5（针对约 1 SD ≈ 2.5–3 bpm 的漂移）。残差是滞后基线的 z 值，k 也以 σ 为单位。
        public static let k: Double = 0.5
        /// 校准前的起始阈值 **3.0**（R-9-2）。规格 7.1 原文「iid 理论 h ≈ 3.4」对应 180 天旧目标；
        /// Siegmund 近似下 k = 0.5、ARL0 = 120 对应 h ≈ 3.0（h = 3.4 对应 181 天）。规格 7.1 已同步改（本任务 Step 3 末段）。
        /// 最终 h 由 AR(1) 模拟校准。
        public static let iidInitialThreshold: Double = 3.0
        /// 规格 7.1、15：目标 ARL0 = 120 天（诚实承认每年约 3 次无意义报警）。
        public static let targetARL0Days: Double = 120
        /// 规格 7.1：设备端 10⁴ 条 AR(1) 序列。
        public static let calibrationSimulations: Int = 10_000
        /// 规格 7.1 推送规则：确认层越阈且**次夜仍越阈**为红 —— 连续 2 夜。
        public static let redConfirmationNights: Int = 2
        /// 规格 7.1 确认层的次要通道门（ModelEngine 2.2.0）：确认成立时，当夜或前 `secondaryGateNights − 1` 夜里呼吸率或皮温的
        /// 基线 z ≥ `secondaryGateZ` 才报红；不成立则不报、不清零，统计量照常累积，等门打开。2.3.0 起急性层判为 R4 热夜的那一夜
        /// 皮温不算门证据、呼吸率照算（`EngineRunner.rememberSecondaryChannels`；报告第 9.4 节、控制者 2026-09-24 裁定）。
        /// 依据：规格 7.1 自己的论证（饮酒不升呼吸率、感染必升；R2 的次要通道同一阈值）与 `docs/replay-results.md` 第 5 节第 1 条的回放
        /// （约 300 人年：红色事件 5.02 → 3.39 / 人年，感染检出 68% → 67%）；控制者 2026-09-24 裁定采纳。窗 3 夜 = 回放实验室
        /// `CUSUMVariant` 评估过的那一个（R2 的「至少 1 夜同向」在 2 夜 streak 内回看，这里多给一夜，容纳感染里呼吸率晚一夜到）。
        public static let secondaryGateNights: Int = 3
        /// 门的 z 阈 = R2 次要通道的阈（`AcuteRules.secondaryZTrigger`，≈ +1.0 rpm）。回放里 1.5 太松（红色事件 4.07）。
        public static let secondaryGateZ: Double = AcuteRules.secondaryZTrigger
        /// 规格 7.1、15：统计量 > 0 期间冻结 DLM 水平更新的上限天数 L——本段统计量连续 > 0 的第 1…L 天冻结，第 L + 1 天起水平
        /// 恢复更新，直到统计量回到 0 或被清零、下一段重新计（`UnivariateCUSUM.step`、`CUSUMState.positiveStreakDays`）；
        /// 统计量照常累积，越阈、确认、门与报红都不看它。按日历天计（缺失夜照计）。
        /// 裁定值（控制者裁定 R4-5-1，2026-09-24；依据 `docs/replay-results.md` 第 11 节回放）：规格原文没有上限，
        /// 2.2.0 的门让「不报红也不清零」成为常态，缓慢持续的 RHR 上升会让统计量长期 > 0、水平被永久冻住。候选 10 / 14 / 21 / 28 / ∞
        /// 在约 300 人年上红色与感染检出逐夜相同（确认层不读 DLM）；取满足「缓慢上升被学到」的最小改动 28：空跑里统计量 > 0 的段
        /// 只有 2% 长过 28 天、感染夜只有 1% 因上限解冻，感染簇的水平抬高与 ∞ 无差别，而 +0.1 bpm/日 × 8 周的上升检出由 ∞ 的
        /// 74% 升到 82%（与 ∞ 成对多检出 10 次、少检出 0 次；睡眠 RHR 数值完好的用户上 82% → 89%）、延迟中位 73 → 65 夜。
        /// 更小的 L 检出差异在区间内，但各有 2–5 次「∞ 检出、它漏掉」，解冻的感染夜与空跑 RHR 发现随 L 变小递增。
        public static let levelFreezeCapDays: Int = 28
    }

    // MARK: - 规格 7.2 长期层

    /// 来源：West & Harrison 趋势 DLM；2.77 × SEM；Perera 2006；Kodama；Alavi。置信 中。
    public enum LongTerm {
        /// 规格 7.2：每 4 周结算一次。
        public static let evaluationIntervalDays: Int = 28
        /// 规格 7.2：检验过去 8 周的累计变化（契约 `LongTermChangeTest`：Δ̂ = 56·β̂）。
        public static let cumulativeWindowDays: Int = 56
        /// 规格 7.2：累计变化的 90% 可信区间不含 0。
        public static let credibleLevel: Double = 0.90
        /// 规格 7.2、15：MDC95 = 2.77 × SEM；MDC95_week = MDC95_single / √n_week。
        public static let mdcMultiplier: Double = 2.77
        /// 规格 7.2：周有效样本 ≥4（R-12-1：按特征换成 n_total/8 ≥ 4 或 n_total ≥ 4）。
        public static let minimumWeeklySamples: Int = 4
        /// 规格 15「MDC95 单次」。`totalSleepTime` 以分钟计（R-4-7），所以是 91 而不是 5460 秒。
        public static let mdc95Single: [FeatureKey: Double] = [
            .vo2Max: 3.3,              // mL/kg/min
            .walkingSpeed: 0.22,       // m/s
            .sleepRHR: 4.7,            // bpm
            .lnRMSSD: 0.23,            // ln ms
            .respiratoryRate: 1.4,     // rpm
            .totalSleepTime: 91,       // 分钟（规格 91 min）
            .walkingHeartRate: EngineParameters.Cardio.walkingHeartRateMDC95,    // bpm（阶段 7 Task 18，裁定值）
            .heartRateRecovery: EngineParameters.Cardio.heartRateRecoveryMDC95,  // bpm（阶段 7 Task 18，裁定值）
        ]
        /// 规格 7.2、15「MCID」。SRI 5 分与 SBP 5 mmHg 不对应任何 `FeatureKey`，记为第二版（R-12-2）。
        /// 不在表里的键不是长期层对象（`LongTermChangeTest.evaluate` 要方向表、本表与 `mdc95Single` 三张表齐全）。
        ///
        /// ln rMSSD 0.075 ln（裁定 R-F2，2026-09-24，ModelEngine 2.11.0；规格 7.2 同步）：运动科学里 HRV 的「最小有意义变化」
        /// SWC = 0.5 × 个体日间 SD（Plews 2013、Buchheit 2014；规格 5.5 的 SWC 带同一定义），取规格 5.6 的 ln rMSSD 观测噪声初值 0.15
        /// 作典型个体日间 SD → 0.075；它高于 WHOOP 对 ECG 的一致性界 ±5.9%（ln 0.057，规格 5.5 的带宽下限 0.06），约等于规格 5.6
        /// 先验表 30–50 岁横断面 4 年的年龄差（每年约 −0.02 ln）。与步速的 0.05 m/s（Perera 2006「小有意义变化」）同一档含义。
        /// MDC95_week = 0.23 / √n_week 在 n_week ≤ 7 时 ≥ 0.087 > 0.075，所以实际的幅度门由 MDC 决定（佩戴越满门越低，0.087–0.115）；
        /// MCID 只在周报的幅度比与 PPV 收紧（(1 + 0.5 L) × MCID）里单独起作用。回放：`docs/replay-results.md` 第 14 节。
        public static let mcid: [FeatureKey: Double] = [
            .vo2Max: 1.0,          // mL/kg/min
            .walkingSpeed: 0.05,   // m/s（Perera 2006 小有意义变化）
            .sleepRHR: 2.0,        // bpm
            .lnRMSSD: 0.075,       // ln ms（R-F2：SWC = 0.5 × 典型日间 SD 0.15）
            .walkingHeartRate: EngineParameters.Cardio.walkingHeartRateMCID,    // bpm（阶段 7 Task 18，裁定值）
            .heartRateRecovery: EngineParameters.Cardio.heartRateRecoveryMCID,  // bpm（阶段 7 Task 18，裁定值）
        ]
    }

    // MARK: - 规格 7.3 行为层

    /// 非重叠日历周均值上的斜率检验。来源：抽样分布。置信 中。
    /// 窗口周数（8）、先验宽度、中点折返锚点规格没给，由 Task 13 补（R-13-1）。回归只有截距与周序斜率
    ///（2.2.0 删除月份哑变量及其自由度门槛，规格 7.3 同步改）。
    public enum Behavior {
        /// 规格 7.3：斜率检验窗口 ≥4 个独立周。
        public static let minimumWeeks: Int = 4
        /// 规格 7.3：P(slope < 0) > 0.95。
        public static let probabilityThreshold: Double = 0.95
        /// 规格 7.3、15：实际意义阈 —— 步数 −1,000 步/日（契约 `evaluate(…, practicalThreshold:)` 的入参）。
        public static let stepsPracticalThreshold: Double = 1_000
        /// 规格 7.3、15：睡眠中点 SD +30 分钟，**秒**。这是行为层周统计量（中点 SD）的阈，
        /// 与 DLM 特征 `sleepOnsetShift` 的小时单位无关。
        public static let sleepMidpointSDPracticalThreshold: TimeInterval = 30 * 60
        /// 规格 7.3：急性红色后 14 天内屏蔽行为层。
        public static let suppressionAfterRedDays: Int = 14
    }

    // MARK: - 规格 5.7、7.5、14 冷启动与重置

    /// 各层启用时间与重置阈值。规格 14 同时用「第 w 周」与「≥N 夜」两种说法，这里两种都给，
    /// 并用 `firstDayIndex(ofWeek:)` 对齐。每层看哪个计数（打分夜数还是首个打分日起的天数）由 Task 13 决定
    ///（`acuteRules` / `behavior` / `longTerm` 看首个打分日起的天数，`swcBand` / `acuteCUSUM` 看打分夜数）。
    /// SWC 带的启用门槛不在这里：规格 14「第 4 周 SWC 带初版」= `SWC.establishmentWindowCycles`（28，R-1-4）。
    public enum ColdStart {
        /// 规格 7.5、14：第 5–8 周急性 R1/R2 判定，只写组件。The gate: days since the first scored day reach
        /// `firstDayIndex(ofWeek: acuteRulesStartWeek)` (R-1-10, `ColdStartGate`).
        public static let acuteRulesStartWeek: Int = 5
        /// Spec 14's other statement of the acute rules' start ("≥28 nights"). Not a gate: the acute rules count days (R-1-10).
        /// Kept so `EngineParametersTests` can check that the spec's two statements name the same day.
        public static let acuteRulesMinimumScoredNights: Int = 28
        /// Spec 7.5, 14: the week the confirmation layer's CUSUM may push from, the week form of `acuteCUSUMMinimumScoredNights`.
        /// Not a gate: the CUSUM counts scored nights (R-1-10). Kept so `EngineParametersTests` can check that both statements
        /// name the same day.
        public static let acuteCUSUMStartWeek: Int = 9
        /// 规格 7.5、14：确认层 CUSUM 可推送的门：打分夜 ≥56（R-1-10, `ColdStartGate`; also the first AR calibration).
        public static let acuteCUSUMMinimumScoredNights: Int = 56
        /// 规格 7.3、7.5：行为层第 9 周起（不推送）。
        public static let behaviorStartWeek: Int = 9
        /// 规格 7.2、7.5：长期层第 27 周起（8 周基线 + 4 个月度窗）。
        public static let longTermStartWeek: Int = 27
        /// 规格 5.1、14：第 12 周折扣因子重选。
        public static let discountReselectionWeek: Int = 12
        /// 规格 5.7 / 7.1：连续缺失 >14 天重置检测器统计量（CUSUM、急性状态机、基线）。
        public static let detectorResetMissingDays: Int = 14
        /// 规格 5.7：连续缺失 >60 天重新进入冷启动。
        public static let coldStartResetMissingDays: Int = 60

        /// 「第 w 周起」换成行下标：第 1 周的第一天是下标 0，第 w 周的第一天是 (w−1)×7。w ≤ 0 视为第 1 周。
        public static func firstDayIndex(ofWeek week: Int) -> Int {
            max(week - 1, 0) * 7
        }
    }
}
