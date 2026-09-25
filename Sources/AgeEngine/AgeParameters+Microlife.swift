import Foundation
import VitalsCore

extension AgeParameters {

    // MARK: - 规格 6.6 微生命、10.1 位置阶梯、15 参数总表（核对日期 2026-09-19）

    /// 微生命 = 昨日行为项折算的日均预期寿命差额（规格 6.6）。语义严格为「若长期像今天这样生活，按人群研究折算」，
    /// 界面永远不出现「微生命」三个字，也禁用「今天多活/少活了 X 分钟」（规格 10「定位」、6.6）。
    public enum Microlife {

        // MARK: 单位（Spiegelhalter 2012, BMJ 345:e8223）

        /// 1 微生命 = 30 分钟预期寿命。置信 高。
        public static let minutesPerMicrolife: Double = 30
        /// 一年的微生命数：365.25 × (1440 / 30) = 365.25 × 48 = 17,532（k 公式的分子；每一步都精确可表示）。
        public static let microlivesPerYear: Double = daysPerYear * (24 * 60 / minutesPerMicrolife)
        /// k 公式的分母用 365.25 天/年（与 `microlivesPerYear` 同一口径）。
        public static let daysPerYear: Double = 365.25

        // MARK: 截断与粒度（规格 6.6、15「微生命单日截断」）

        /// 单日硬截断 ±5 微生命（Spiegelhalter 表中日常行为量级 ±1 到 ±4，吸烟 −10）。置信 中。
        public static let dailyCap: Double = 5
        /// 显示粒度 0.5 微生命（15 分钟），half away from zero。
        public static let displayGranule: Double = 0.5

        // MARK: 步数当量（规格 6.6 行为项 HR 表、15「步数当量」；Paluch 2022, Lancet Public Health 7:e219；证据等级 A、置信 高）

        public enum Steps {
            /// <60 岁结算表（岁当量，b = 0.09）：≤4,000 +2.2；6,000 0；8,000 −1.7；≥10,000 −2.8 后封顶。
            /// 节点间线性；首点以下为常数（Paluch 最低四分位）。
            public static let knots: [(steps: Double, years: Double)] = [
                (4_000, 2.2),
                (6_000, 0),
                (8_000, -1.7),
                (10_000, -2.8),
            ]
            /// 裁定值，规格未给具体位移：规格 6.6 只说「≥60 岁平台点下移到 6,000–8,000」；取整体 −2,000 步
            ///（≤2,000 +2.2；4,000 0；6,000 −1.7；≥8,000 −2.8），与规格 8.2 动作 A ≥60 岁目标 6,000 一致，
            /// 也与规格 10.1 虚线投影封顶「10,000（≥60 岁 8,000）」一致。
            public static let over60Shift: Double = -2_000
            /// 平移生效的年龄下界（≥60 岁）。
            public static let over60Age: Double = 60
            /// 规格 6.6：w 0.5。
            public static let weight: Double = 0.5
            /// 规格 6.6：r 0.50（0.3–0.6）；反映心肺适能对活动通路的吸收（ACLS）与步数–VO2 max r ≈ 0.3–0.47。
            public static let retention = RetentionTriple(low: 0.3, mid: 0.5, high: 0.6)
        }

        // MARK: 睡眠时长当量（规格 6.6、15「短睡当量」「长睡当量」；UK Biobank 90,398 人设备测量；证据等级 B、置信 中）

        public enum Sleep {
            /// 短睡阈值 6 h。
            public static let shortThreshold: TimeInterval = 6 * 3_600
            /// <6 h：HR 1.27 → +2.7 岁当量 × 0.5 反向因果折扣 = +1.3 岁当量（已含折扣，不再二次打折）。
            public static let shortYears: Double = 1.3
            /// 长睡阈值 8.5 h；6–8.5 h 为 0。
            public static let longThreshold: TimeInterval = 8.5 * 3_600
            /// >8.5 h 第一版 0（长睡侧孟德尔随机化无因果，不惩罚）；常量保留给第二版。
            public static let longYears: Double = 0
            /// 规格 6.6：w 0.4。
            public static let weight: Double = 0.4
            /// 规格 6.6：r 0.85（时长与规律性、体力活动几乎独立；区间两端同值）。
            public static let retention = RetentionTriple(low: 0.85, mid: 0.85, high: 0.85)
        }

        // MARK: 久坐（规格 6.6；证据等级 C、置信 高）

        public enum Sedentary {
            /// 第一版权重 0：Apple「站立小时」是轻活动代理不是久坐时间（JMIR 2024），久坐信号由步数项承载。
            public static let weight: Double = 0
        }

        // MARK: 聚合（规格 6.6「聚合」、15「微生命聚合」；置信 中）

        /// 规格 6.6：TRAVEL 日整体记为「不可评估」（`DailyMicrolives.isEvaluable` = false），不计入 28 天滚动均值
        ///（不记负、不补零）；EXOGENOUS / TRAINING / TRANSIENT_IMMUNE 日行为项照常结算。
        /// 28 天滚动均值本身还没有消费方，等接线的任务按日窗（而不是按条数）实现，常量随它一起加。
        public static let unevaluableLabels: Set<ContextLabel> = [.travel]

        // MARK: 画面版阶梯（规格 10.1「位置公式」、15「位置映射」；产品判断、置信 低）

        public enum Scene {
            /// 画面里 0–4,000 步段改为从 ML_steps(0) 到 ML_steps(4,000) 的线性过渡，ML_steps(0 步) 取 4,000 步当量再加一档：
            /// +2.2 → +3.0 岁当量。只进阶梯；结算、年龄换算与实验仍用原表。
            public static let zeroStepYears: Double = 3.0
        }

        // MARK: 睡眠规律性 SRI（规格 6.3 SRI 行；Phillips 2017, Sci Rep 7:3216 定义；Windred 2024 换算）

        public enum SRI {
            /// 7 天窗（8 个连续睡眠日、7 对相邻日）。
            public static let windowDays: Int = 7
            /// 窗内两日都覆盖的相邻对 ≥ 4 才给周值（阶段 7 Task 6，裁定 R-P7-7：原「有效日 ≥ 5」按对数改写——意义等价，且不再被「隔天戴」钻空子，
            /// 隔天戴有 4 个有效日却一对可比的都没有）。
            public static let minimumComparablePairs: Int = 4
            /// 睡眠日从当地正午起（到次日正午）：与 `FeatureRow.nightAnchorDate`（`cycleStart − 12 h` 的当地日）同一口径，一个睡眠日恰好装下一觉主睡眠
            ///（裁定 R-P7-7）。
            public static let sleepDayStartHour: Int = 12
            /// 最近 4 个非 nil 周的均值。
            public static let smoothingWeeks: Int = 4
            /// 平滑后截断 [60, 95]：就是 HR 表 SRI 行的输入截断（`AgeParameters.Metric.SleepRegularity.clampRange`）。3.4.0 起只是展示护栏：
            /// 剂量曲线两端本来就平坦（`SleepRegularityDose`）。
            public static let clamp: ClosedRange<Double> = Metric.SleepRegularity.clampRange
            /// 一个睡眠日的分钟数（按 1440 分钟/日取样；引擎日历是固定偏移，没有夏令时）。
            public static let minutesPerDay: Int = 1_440

            /// AgeEngine 3.3.0 的口径（`SleepRegularityIndex.legacyCalendarDayWeekly`，只供对照）。
            public enum Legacy {
                /// 窗内有效日 ≥ 5 才给周值（有效日 = 有非小睡记录与该当地日历日相交）。
                public static let minimumValidDays: Int = 5
            }
        }

        // MARK: 寿命表（规格 6.6「RLE 取用户所在地寿命表按性别/年龄的剩余寿命期望」）

        /// 内置区域（中国、美国、日本、英国、全球）以资源为准，见 `LifeTable.bundledRegions`；来源与年份在
        /// `Resources/LifeTables.json` 的 `source` 字段（WHO GHE 2021，指标 LIFE_0000000035 ex，取数 2026-09-19）。
        public enum LifeTables {
            /// 找不到区域时调用方回退的区域。
            public static let fallbackRegion: String = "WORLD"
            /// 资源文件名（不含扩展名）。
            public static let resourceName: String = "LifeTables"
        }
    }
}
