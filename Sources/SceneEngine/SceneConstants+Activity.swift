import Foundation
import VitalsCore

extension SceneConstants {

    // MARK: - 规格 10.4 活动识别（姿态）、15 参数总表（核对日期 2026-09-19）

    /// 手机端三态活动识别（静坐 / 走路 / 运动）+ 未知，5 分钟桶（沿用规格 4.2 的桶粒度）。
    ///
    /// 判定表见规格 10.4；三态互斥，优先级 `.exercising > .walking > .sedentary`；进入要求连续桶数，退出有宽限。
    /// 阈值全部为初值，置信低（规格 10.4「阈值全部为初值」）；上线后按用户自身 HealthKit 锻炼记录核对
    /// （锻炼时段内「运动」召回 ≥0.90、非锻炼时段误判 ≤1 次/日——这两个数字是实机核对目标，不进 Swift 常量，
    /// 无法在确定性单测里核对，写在这里供 Task 15 方法页与实机清单引用）。
    public enum Activity {

        /// 桶长 5 min（规格 4.2 桶粒度，10.4 沿用；取 `VitalsCore.HealthBuckets.length`，与 HealthKit 查询栅格同一个值）。
        public static let bucketLength: TimeInterval = HealthBuckets.length

        // MARK: 静坐（规格 10.4 判定表；读书、开会、开车都算）

        public enum Sedentary {
            /// < 20 步/5 min。
            public static let maxSteps: Double = 20
            /// ≤ HR_base + 10 bpm。
            public static let maxHRAboveBase: Double = 10
            /// 连续 2 桶（10 min）进入。
            public static let enterBuckets: Int = 2
        }

        // MARK: 走路（规格 10.4；「高尔夫看起来像走路，也对」）

        public enum Walking {
            /// ≥ 100 步/5 min（≥ 20 步/分）。
            public static let minSteps: Double = 100
            /// ≤ HR_base + 25 bpm。
            public static let maxHRAboveBase: Double = 25
            /// 1 桶进入。
            public static let enterBuckets: Int = 1
            /// 1 桶（5 min）退出宽限。
            public static let exitGraceBuckets: Int = 1
        }

        // MARK: 运动（规格 10.4；步数或心率任一满足即可——骑车、划船等无步数活动走心率路径）

        public enum Exercise {
            /// ≥ 650 步/5 min（≥ 130 步/分）。
            public static let minSteps: Double = 650
            /// 心率 ≥ HR_base + 30 bpm；与 `enterBuckets` 结合天然满足「持续 ≥2 桶」。
            public static let minHRAboveBase: Double = 30
            /// 2 桶进入。
            public static let enterBuckets: Int = 2
            /// 通用退出宽限 1 桶（5 min）。
            public static let exitGraceBuckets: Int = 1
            /// 断续活动（高尔夫、网球、球类）退出宽限 4 桶（20 min）。
            public static let intermittentExitGraceBuckets: Int = 4
            /// 运动结束判定的心率量级：< HR_base + 15 bpm（规格 10.4「运动结束的判定」，供 10.5 会话收尾）。
            /// 本引擎把「结束量级」同时当作运动态在状态机里的退出触发条件——表里「退出宽限」这一格就是紧跟在
            /// 判定表后面这句话定义的，两处用的是同一件事，不是两套独立机制（`ActivityRecognizer` 类型注释详述）。
            public static let endHRAboveBase: Double = 15
            /// 且步数 < 100 步/5 min。
            public static let endMaxSteps: Double = 100
        }

        /// 断续活动的 HealthKit 锻炼类型（规格 10.4「断续 = HealthKit 锻炼类型为 golf / tennis / 球类」）。
        /// 裁定值，规格未给完整枚举：按 `HKWorkoutActivityType` 的 case 名列出高尔夫、网球、常见球类与球拍类运动
        /// （停走交替、心率非连续抬升的运动特征）。本包不 import HealthKit，这里只留字符串集合供调用方
        ///（Task 11/12，读 HealthKit 锻炼记录后）对照换算成 `isIntermittentWorkout` 再传入 `step` / `advance`。
        /// The spec's second criterion (spec 10.4: at least two stops of 3 minutes or more within 20 minutes of exercise) is not
        /// implemented: the caller (AppCore `SceneService.isIntermittent`) goes by the workout type alone.
        public static let intermittentSports: Set<String> = [
            "golf", "tennis", "badminton", "squash", "racquetball", "tableTennis",
            "basketball", "soccer", "americanFootball", "baseball", "softball",
            "volleyball", "handball", "cricket", "rugby", "hockey", "lacrosse",
        ]

        /// 最近 15 分钟（3 桶）无心率样本 → 未知（规格 10.4 判定表；手表没戴、没同步、未授权）。
        public static let unknownAfterNoHR: TimeInterval = 15 * 60

        // MARK: 白天基线 HR_base（规格 10.4「白天基线」）

        public enum Baseline {
            /// 过去 14 天。
            public static let windowDays: Int = 14
            /// 不足 14 天回退 7 天。
            public static let fallbackWindowDays: Int = 7
            /// 裁定值，规格未给：窗内「静止」（steps == 0 且有心率）的桶数 < 24（相当于 ≥ 2 小时静止桶）时，
            /// 该窗口视为样本不足，`ActivityRecognizer.baseline` 返回 nil，调用方逐级回退 14 → 7 天 → RHR + 8 bpm。
            public static let windowMinimumBuckets: Int = 24
            /// 都不足时用睡眠 RHR + 8 bpm（第 4.4 节跨源一致性带 [0, +10] 的中点偏上；带是按 WHOOP 定的，
            /// 只戴 Apple Watch 时同一偏移用在 Apple 的睡眠 RHR 上，车道 I T35 的「来源无关」）。
            public static let rhrFallbackOffset: Double = 8
        }

        // MARK: 识别状态 → 姿态（规格 10.4「识别状态 → 姿态」表）

        public enum PostureRule {
            /// 静坐状态持续 < 10 分钟仍画站着看路（刚坐下的过渡，未知态同样画站着看路）。
            public static let standingBelowSedentary: TimeInterval = 10 * 60
            /// 运动后回落窗内 E(t) > 0.1 时静坐画歇着（10.3 两过程模型的 E 项）。
            public static let restingRecoveryThreshold: Double = 0.1
            /// 已过 28 日中位入睡时刻 − 30 分钟时静坐画歇着。
            public static let restingBeforeBedtime: TimeInterval = 30 * 60
            /// Ruled value, the spec gives none (3.9.0, `BasePostureSchedule`): the step at which the schedule looks for E(t)
            /// falling to `restingRecoveryThreshold`. A minute, the resolution of the app's schedule (`SceneSchedule`).
            public static let recoveryScanStep: TimeInterval = 60
        }
    }
}
