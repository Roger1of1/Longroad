import AgeEngine
import Foundation
import ModelEngine

extension ActionConstants {

    /// 触发源判定的常量（规格 8.1、8.2 候选条件列；阶段 4b 计划 Task 13 规则 A 与裁定 R-A1、R-A5、R-A6、R-A8、R-A14、R-A16）。
    /// 窗口 [t − k, t] 按 `dayIndex` 取；「窗长 n 天」指含今天在内的 n 个下标。
    public enum Triggers {

        // MARK: - 规格 8.1 触发 2：昨日行为项岁当量（R-A1）

        /// θ₂：昨日行为项等效年龄偏移 ≥ +1.5 岁（规格 8.1 触发 2）。口径是**表岁当量**——规格 6.6 行为项 HR 表「换算（b = 0.09）」列之和
        /// Y = stepsYears + sleepYears，不乘 r·w（裁定 R-A1：按 Σ r·w·years 的口径上界只有 0.99 岁，最宽角 1.17，1.5 永远到不了）。
        /// 健康期触发率由 Task 15 在首 60 天回放校准（`TriggerThresholds` 是可校准的那份，这里是规格值）。
        public static let behaviorAgeYears: Double = 1.5

        /// 「连续 2 天」：今天与上一个计数日都 ≥ θ₂（规格 8.1 触发 2）。
        public static let behaviorAgeConsecutiveDays: Int = 2

        /// 触发 2 往前找「上一个计数日」的上限：距今 ≤ 14 天，超出视为断链（规格 8.1 禁忌「计数器暂停而非清零」的可执行形式）。
        // 裁定值，规格未给：与规格 12 / 5.7「连续缺失 > 14 天重置检测器」同一时间尺度——暂停两周以上的计数不该和今天连成「连续 2 天」。
        public static let behaviorAgeChainMaxGapDays: Int = 14

        // MARK: - 规格 8.1 触发 3：微生命 7 日均值相对 60 日中位

        /// m₃：7 日滚动均值 < 个人 60 日中位数 − 1.0 微生命（规格 8.1 触发 3）。
        public static let microlifeMargin: Double = 1.0

        /// 「7 日滚动均值」的样本数：最近 7 个计数日（规格 8.1 触发 3）。暂停日跳过、往前补。
        public static let microlifeRecentCount: Int = 7

        /// 往前补的范围：[t − 13, t]（14 个下标）里的最近 7 个计数日。
        // 裁定值，规格未给：两个 7 日窗长——暂停超过一周就不再往前补，免得「7 日均值」其实是两三周前的日子。
        public static let microlifeRecentSpanDays: Int = 14

        /// 7 日均值最少样本数；不足为不可评估。
        // 裁定值，规格未给：与规格 5.5「7 日窗有效夜 ≥ 5（前 8 周）」同一比例（7 取 5）。
        public static let microlifeRecentMinimum: Int = 5

        /// 60 日中位数的窗：[t − 59, t]（规格 8.1 触发 3「个人 60 日中位数」）。
        public static let microlifeReferenceWindowDays: Int = 60

        /// 60 日中位数最少样本数；不足为不可评估。
        // 裁定值，规格未给：窗长的一半 ≥ 28，与规格 6.6「28 天滚动均值」同一尺度；冷启动前 6 周本来就开放不了 A。
        public static let microlifeReferenceMinimum: Int = 28

        // MARK: - 急性激活（规格 8.1 禁忌「急性层 R2 激活期间」；R-A16）

        /// 急性激活 = 当夜黄，或 [t − 6, t]（7 个下标）内有未被 R3 撤销的红夜。
        // 裁定值，规格未给：激活期边界，与 Task 12 急性事件「相隔 > 7 天即新事件」同一时间尺度（裁定 R-A16）。
        public static let acuteRedLookbackDays: Int = 7

        // MARK: - 步数行为漂移（规格 8.2 A「步数行为漂移」；R-A14）

        /// 行为层 `.steps` 发现当天起 7 天（[t − 6, t]）有效。行为层周更，仍在漂移下周会再出发现。
        // 裁定值，规格未给：到下一次周评估为止（裁定 R-A14）。
        public static let stepsDriftValidDays: Int = 7

        // MARK: - 入睡偏离（规格 8.2 B；R-A8）

        /// 昨夜入睡**晚于** 60 日环形中位 > 60 分钟（规格 8.2 B；只认晚于是裁定 R-A8）。
        public static let lateOnsetThresholdMinutes: Int = 60

        /// 中位入睡的窗：[t − 60, t − 1]（规格 8.2 B「60 日中位数」，不含昨夜本身）。
        public static let onsetMedianWindowDays: Int = 60

        /// 窗内有入睡时刻的夜最少数；不足为不可评估。与 LATE 标签 / bedtimeShift 的 28 日中位同一门槛（R-5-2）。
        public static let onsetMedianMinimumNights: Int = EngineParameters.Covariates.bedtimeMedianMinimumCount

        // MARK: - 睡眠不足（规格 8.2 C、8.1 禁忌）

        /// WHOOP `sleep_needed` − 昨夜 TST ≥ 30 分钟（规格 8.2 C）；TRAVEL 夜不给 C（规格 8.1 禁忌「旅行期 β2 不可信」）。
        public static let sleepDebtThresholdMinutes: Double = 30

        // MARK: - HRV（规格 5.4、5.5、6.5；R-A5）

        /// Kiviniemi 日级触发须同时 d_t(ln rMSSD) ≤ −0.23 才算 D 的来源（裁定 R-A5）。0.23 = 规格 6.5「单夜 ln rMSSD 变化 < 0.23
        ///（单夜 MDC95）不作为任何组件文案的依据」、规格 15「MDC95 单次 ln rMSSD 0.23」（= `EngineParameters.LongTerm.mdc95Single[.lnRMSSD]`，
        /// 测试钉住相等）。d_t 是规格 5.4 专为「动作触发」定义的偏离量。
        public static let hrvDailyDropMaximumDeviation: Double = -0.23

        // MARK: - 连续高强度（规格 8.2 D 参数列「连续中高强度日 ≤ 2」；R-A6）

        /// 前 2 个白天的 strain 都 ≥ 个人 P90 → 今天 D（Javaloyes 2019 的 HRV 引导训练读法，裁定 R-A6）。
        public static let consecutiveHardDays: Int = 2

        /// P90 的分位 0.9：与 TRAINING 标签同一阈值（规格 5.2「Strain ≥ 个人 90 分位」）。本包不依赖 Ingestion，
        /// 与 `ContextLabelSequencer.strainPercentile` 的相等由 Task 16 的常量相等测试钉住。
        // 裁定值，规格未给「中高强度」的阈：取 TRAINING 的 P90 而不另立 P75，不新增参数（裁定 R-A6，进校准清单第 29 条）。
        public static let strainPercentile: Double = 0.9

        /// P90 的窗：{前一白天 strain(s) : s ∈ [t − 59, t]} = 周期 t − 60 … t − 1 自己白天的 strain，
        /// 恰是 `ContextLabelSequencer.strainPercentile90(rows:at: t)` 的窗（R-17-3，= 规格 5.3 的 60 日 z 化窗）。
        public static let strainPercentileWindowDays: Int = EngineParameters.Covariates.zScoreWindowCycles

        /// P90 最少样本数（R-17-3「最少 14 个样本」= `ContextLabelSequencer.strainPercentileMinimumCount`）。
        public static let strainPercentileMinimumCount: Int = EngineParameters.Covariates.zScoreMinimumCount

        // MARK: - W 的两个来源（规格 8.2 W；只在周选择里评估，Task 14）

        /// 长期层有氧指标：VO2 max 或步速长期变点向下（规格 8.2 W），按 `FeatureKey.allCases` 序。
        /// 阶段 7 Task 27：加 Task 18 的两个心肺通道（步行心率走高、心率恢复走低，同一优先级）；AppCore 只认已进周报的通道
        ///（`AppCoreConstants.Weekly.longTermDigestExcludedKeys` 之外；AD 表判定之前两键都在排除集里，W 与 1.1.0 逐位相同，
        /// 2026-10-02 第 34 节两通道都过（macOS run #47 正式确认，与 Linux 预览逐数相同）、排除集清空，两键起作用）。
        public static let aerobicDeclineKeys: [FeatureKey] = [.vo2Max, .walkingSpeed, .walkingHeartRate, .heartRateRecovery]

        /// VO2 max 超 4 周无合格样本（规格 8.2 W）：the 28 days of spec 6.4, which only this action still reads (AgeEngine 3.8.0).
        public static let vo2StaleAfterDays: Int = AgeParameters.Metric.VO2Max.staleAfterDays
    }
}
