import Foundation

extension ActionConstants {

    /// 采纳判定的常量（规格 8.2「采纳信号（被动）」列与载体表；阶段 4b 计划 Task 15 规则 A）。
    /// 判定都在窗口关闭之后做；输入缺失判 `unassessable`，不判 `notAdopted`。
    public enum Adoption {

        // MARK: - 窗口（Task 15 规则 A「窗口关闭」列）

        /// A 在决定当地日 20:00、D 在决定当地日 24:00 之后再等 2 小时才判。
        // 裁定值，规格未给：采纳的输入（Apple 步数分桶、当天的锻炼与 WHOOP 打分）要等手表同步到手机、WHOOP 打完分，
        // 窗口在时段终点之后留 2 小时宽限（阶段 4b 计划 Task 15 规则 A）。进校准清单第 36 条。
        public static let closingGraceSeconds: TimeInterval = 2 * 3_600

        // MARK: - A（规格 8.2 A 采纳信号、载体表）

        /// 步数判据的时段：决定当地日 12:00–20:00（规格 8.2 A「当日 12:00–20:00 步数 ≥ 昨日同时段 + N × 100」）。
        public static let walkStepsWindowStartHour: Int = 12

        /// 同上的终点 20:00。
        public static let walkStepsWindowEndHour: Int = 20

        /// 「+ N × 100」：与 N 的换算（`Parameters.walkStepsPerMinute`，规格 8.2 A「达标缺口 / 100 步·min⁻¹」）同一个 100 步 / 分。
        public static let walkStepsPerMinute: Double = Parameters.walkStepsPerMinute

        // 会话日的判据「该日读书会话里已采纳（`walkAdopted`，段内步数 ≥ 80 × 段长）的走动段分钟 ≥ N」、以及两条判据「任一成立
        // 即采纳」是计划 Task 15 规则 A 的读法（规格载体表：会话内用段信号，无会话的日子用原信号）；80 步 / 分在 Experiment 包，
        // 本包只消费已判好的 `walkAdopted`，不另设常量。

        // MARK: - A 的个人基线（`actions-v2`，阶段 7 Task 27，裁定 R-P7-36，缺陷 14）

        /// 对照 = 决定当地日之前 28 天同一时段（12:00–20:00）的步数中位：非 TRAVEL、有数据的天。触发日本来就低（触发 2 是「步数下滑」），
        /// 拿前一日作对照会把「回到平常」当成采纳（均值回归被夸）。
        public static let walkBaselineDays: Int = 28

        /// 基线最少要有数据的天数（窗长的一半，同 `Parameters.typicalStepsMinimumDays`）；不足判不出。
        public static let walkBaselineMinimumDays: Int = 14

        /// 门槛 = 基线 + 0.8 × N × 100（计划 T27 规则「A 采纳」）：多走出 N 分钟的八成才算。
        public static let walkBaselineFraction: Double = 0.8

        // MARK: - B（规格 8.2 B）

        /// 次夜入睡（当地钟点）早于 X + 15 分钟即采纳（规格 8.2 B「WHOOP 入睡时刻早于 X + 15 分钟」），环形差严格 < 15。
        public static let bedtimeToleranceMinutes: Int = 15

        // MARK: - C（规格 8.2 C）

        /// `actions-v1`：次夜 TST ≥ 昨夜 TST + 0.6 M（规格 8.2 C「睡眠时长 ≥ 昨夜 + 0.6 M」）。只判 1.1.0 的旧决定。
        public static let extraSleepFraction: Double = 0.6

        /// `actions-v2`（阶段 7 Task 27）：次夜入睡早于「60 日环形中位 − M/2 + 15 分钟」即采纳——提前了一半以上（再给 15 分钟宽限，同 B）。
        /// 中位 − M/2 = 钟点（中位 − M）+ M/2。
        public static let extraSleepBedtimeFraction: Double = 0.5

        /// 同上的 15 分钟宽限（与 B 的 `bedtimeToleranceMinutes` 同值）。
        public static let extraSleepToleranceMinutes: Int = 15

        // MARK: - D（规格 8.2 D）

        /// 低强度区间 zone 1–2（规格 8.2 D；与 `WorkoutRecord.lowIntensityFraction` 同一口径，测试逐条对拍）。
        public static let easyDayLowZones: [Int] = [1, 2]

        /// 高强度区间 zone 4–5（规格 8.2 D；与 `WorkoutRecord.highIntensitySeconds` 同一口径）。
        public static let easyDayHighZones: [Int] = [4, 5]

        /// 当日各次训练合计的 zone 1–2 占比 ≥ 70%（规格 8.2 D）。
        public static let easyDayMinimumLowFraction: Double = 0.7

        /// 当日各次训练合计的 zone 4–5 < 5 分钟（规格 8.2 D）。
        public static let easyDayMaximumHighSeconds: TimeInterval = 5 * 60

        // MARK: - W（规格 8.2 W）

        /// 送达后 7 天 [deliverAt, deliverAt + 7 d)（规格 8.2 W「7 日内」）。半开：恰在 + 7 天的属于下一周。
        public static let weeklyWindowDays: Int = 7

        /// 户外有氧的锻炼种类（`WorkoutRecord.sport`，HealthKit 的 `HKWorkoutActivityType` 名，比较前转小写）。
        // 裁定值，规格原文「户外走 / 跑」：加上徒步——Apple Watch 的 VO2 max 估计来自户外步行、跑步、徒步，而判据同时要求
        // 窗内有合格 VO2 max 样本（规格「同时产生 VO2 max 观测」），「户外」由这个样本兜住（锻炼记录里没有室内 / 户外位）。
        // 名字与 HealthKitSource 的 `HKWorkoutActivityType.name` 同名（本包看不见 HealthKitSource，Task 16 钉相等）。进校准清单第 37 条。
        public static let weeklySports: Set<String> = ["walking", "running", "hiking"]

        /// 户外有氧 ≥ 20 分钟（规格 8.2 W 参数列「户外走 / 跑 ≥ 20 分钟」）。
        public static let weeklyMinimumWorkoutMinutes: Double = 20

        /// 「zone 4 以上」= zone 4–5（规格 8.2 W「高于 Zone 4 的成分」；计划 Task 15 规则 A 读作 zone 4 起）。
        public static let weeklyHighZones: [Int] = [4, 5]

        /// 区间在时再查 zone 4–5 ≥ 15 分钟（规格 8.2 W「含 15–20 分钟高于 Zone 4 的成分」取下端）。区间取不到（Xcode 27 前的
        /// Apple 锻炼、没有 WHOOP 同一次）时只看种类与时长。
        public static let weeklyMinimumHighZoneMinutes: Double = 15
    }
}
