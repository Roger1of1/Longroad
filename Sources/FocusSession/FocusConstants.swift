import Foundation
import VitalsCore

/// 专注会话的全部规格常量（规格 10.5、8.2、9.2、15；核对日期 2026-09-19，规格版本 2026-09-12）。
///
/// 规则（阶段 3 计划 Global Constraints「常量集中」）：每条带规格章节号；规格没给数值的加 `// 裁定值，规格未给：<理由>`。
/// 阶段 4 的随机化（规格 9.2）不改这里：节奏由调用方经 `FocusSessionMachine.start(rhythms:)` /
/// `plannedSegments(kind:start:rhythms:)` 注入，这里只是默认表。
public enum FocusConstants {

    // MARK: - 规格 10.5 走动节奏表（由今晨坡度定；Go 50/5 与 Recover 25/10 是锚点，中间两档线性插值、置信低；the slopes drawn since
    // 2 December 2026, D-UI-24: Go downhill, Steady flat, Care uphill, Recover very steep）

    public enum Rhythms {
        /// Go（下坡）：读 50 min / 走 5 min。
        public static let go = Rhythm(readingMinutes: 50, walkingMinutes: 5)
        /// Steady（平地）：读 40 min / 走 5 min；状态档缺失（nil）也取这一档。
        public static let steady = Rhythm(readingMinutes: 40, walkingMinutes: 5)
        /// Care（上坡）：读 30 min / 走 10 min。
        public static let care = Rhythm(readingMinutes: 30, walkingMinutes: 10)
        /// Recover（很陡的坡）：读 25 min / 走 10 min。
        public static let recover = Rhythm(readingMinutes: 25, walkingMinutes: 10)
    }

    // MARK: - 规格 10.5 兜底与通知

    /// 读书专注超过 3 小时自动收尾。
    public static let readingTimeout: TimeInterval = 3 * 3_600
    /// 运动专注 4 小时兜底。
    public static let exerciseTimeout: TimeInterval = 4 * 3_600
    /// 一次会话预约的「起身走走」本地通知 ≤ 8 条（远低于 64 条待发上限）。
    public static let notificationCap = 8
    /// Live Activity 收尾状态保留 15 分钟（自评可在其间一次点击）。
    public static let endStateRetention: TimeInterval = 15 * 60

    // MARK: - 规格 10.5 / 8.2 走动段

    /// 走动段位移按 80 步/分换算（Δu_walk = 分钟数 × 80 步/分 对应的 u 增量）。
    public static let walkStepsPerMinute: Double = 80
    /// 会话内动作 A 的采纳信号：走动段内步数 ≥ 80 × 段长（分钟）；阶段 4 消费。
    public static let walkAdoptionStepsPerMinute: Double = 80

    // MARK: - 规格 9.2 合格读段

    /// 合格读段 ≥ 10 分钟（「未在开始 10 分钟内被用户结束」）且未被 3 小时兜底截断。
    public static let minimumEligibleReadingMinutes = 10

    // MARK: - 规格 10.5 自评

    /// 一到五的自评，一次点击。
    public static let ratingRange: ClosedRange<Int> = 1...5

    // MARK: - 规格 10.5 专注成本四量（不打专注分）

    public enum Cost {
        /// 心率桶长 5 min（规格 4.2 桶粒度，10.4 / 10.5 沿用；取 `VitalsCore.HealthBuckets.length`，与活动识别桶、HealthKit 查询栅格同一个值）。
        public static let bucketLength: TimeInterval = HealthBuckets.length

        /// 高多少 = 会话内心率桶均值 − HR_base：≤ +5 「跟平时一样」。
        public static let elevationSameMax: Double = 5
        /// +6 … +15 「略高」（实数域取 (5, 15]）；> +15 「高不少」。
        public static let elevationSlightMax: Double = 15

        /// 是否一路往上：会话内心率桶对时间的最小二乘斜率 > +2 bpm / 10 min 才说。
        public static let slopeThresholdPer10Min: Double = 2
        /// 斜率的时间单位：10 分钟。
        public static let slopeUnit: TimeInterval = 10 * 60
        /// 最小二乘至少 3 个有心率的桶才算斜率。裁定值，规格未给：两点连线不是趋势，斜率对单桶噪声过敏。
        public static let minimumSlopeBuckets = 3

        /// 走动后回落：走动段结束后心率首次回到 HR_base + 5 以内。
        public static let recoveryTargetAboveBase: Double = 5
        /// 回落分钟 ≤ 5 「落得快」。
        public static let recoveryFastMax: Double = 5
        /// 6–10 「一般」（实数域取 (5, 10]）；> 10 「落得慢」。
        public static let recoveryNormalMax: Double = 10

        /// 心率样本覆盖 < 60% 的桶时只说坐了多久。
        public static let minimumHRCoverage: Double = 0.60

        /// 一句话的长度上限（只数字母与数字，标点与空格不算）：中文 ≤ 20 字（规格 10.5），英文 ≤ 40（阶段 5 copy-en，裁定 R-P5-A1，
        /// `CopyBudget.costSentence`）。按此口径四量任一组合在两种语言下都放得下（测试逐组合钉住：两种语言说同样多的事）；
        /// 超长按尾段丢弃是安全网。
        public static func maxSentenceLength(_ language: CopyLanguage) -> Int {
            CopyBudget.costSentence.limit(language)
        }

        // MARK: 措辞（规格 10.5 分档表；示例「坐了 95 分钟，心率略高，起身后落得快」/ "Sat 95 min, HR a bit high, fast drop after walks"）

        /// 每个分句一整句两种语言（英文的词序与中文不同，不拆前后缀）。`{minutes}` 是读段累计分钟（规格 10.5「坐了多久，直接说」）。
        public enum Wording {
            public static let seated = LocalizedCopy(en: "Sat {minutes} min", zhHans: "坐了 {minutes} 分钟")
            public static let elevationSame = LocalizedCopy(en: "HR as usual", zhHans: "心率跟平时一样")
            public static let elevationSlight = LocalizedCopy(en: "HR a bit high", zhHans: "心率略高")
            public static let elevationMuch = LocalizedCopy(en: "HR quite high", zhHans: "心率高不少")
            public static let rising = LocalizedCopy(en: "HR kept rising", zhHans: "心率一路往上")
            public static let recoveryFast = LocalizedCopy(en: "fast drop after walks", zhHans: "起身后落得快")
            public static let recoveryNormal = LocalizedCopy(en: "usual drop after walks", zhHans: "起身后一般")
            public static let recoverySlow = LocalizedCopy(en: "slow drop after walks", zhHans: "起身后落得慢")
            public static let separator = LocalizedCopy(en: ", ", zhHans: "，")

            /// 目录（目录测试逐条核对两种语言齐全、占位符配对）。
            public static let catalog: [CopyEntry] = [
                CopyEntry("cost.seated", seated),
                CopyEntry("cost.elevation.same", elevationSame),
                CopyEntry("cost.elevation.slight", elevationSlight),
                CopyEntry("cost.elevation.much", elevationMuch),
                CopyEntry("cost.rising", rising),
                CopyEntry("cost.recovery.fast", recoveryFast),
                CopyEntry("cost.recovery.normal", recoveryNormal),
                CopyEntry("cost.recovery.slow", recoverySlow),
                CopyEntry("cost.separator", separator),
            ]
        }
    }

    // MARK: - Live Activity 姿态字符串（= `SceneEngine.Posture.rawValue`；不 import SceneEngine，计划附录 B 第 1 条）

    public enum Posture {
        /// 读段：坐着读书。
        public static let reading = "reading"
        /// 走动段：走路。
        public static let walking = "walking"
        /// 运动会话：戴头巾跑。
        public static let running = "running"
        /// 结束后：站着（会话覆盖解除，姿态交回活动识别）。
        public static let standing = "standing"
    }
}
