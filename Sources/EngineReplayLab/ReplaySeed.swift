import Foundation

/// 回放实验室的种子派生：总体种子 × 用户序号 × 用途流 → 64 位子种子。
///
/// 每个用途（特质、生活计划、效应排期、引擎校准）各用一条独立的流：改一处抽样不牵动别处的随机数，
/// 同一用户在空跑与注入跑里拿到的生活计划逐位相同（成对比较的前提）。
/// 混合函数取 SplitMix64 的终混（Steele、Lea & Flood 2014；与 `SeededGenerator` 播种同一组常数）。
public enum ReplaySeed {

    /// 用途流。原始值进混合，改动会改变全部结果——只许追加。
    public enum Stream: UInt64, Sendable, CaseIterable {
        /// 用户特质（`UserTraits.sample`）。
        case traits = 1
        /// 逐夜生活计划与噪声（`LifePlanner`）。
        case life = 2
        /// 引擎快照的种子（AR(1) 校准，`EngineSnapshot.seed`）。
        case engine = 3
        /// 注入效应的排期与幅度（`EffectSchedule`）。
        case effects = 4
        /// ln rMSSD 月尺度慢波动（`HRVWander`，裁定 R-F3 的慢波动空跑）。单独一条流：加它不动任何既有场景的随机数。
        case hrvWander = 5
        /// 生殖档案（阶段 7 Task 1，`ReproductiveProfile.sample`）：避孕 / 宫内节育器、Bull 周期的个人参数。只在 `phase7` 人群里取。
        case reproductive = 6
        /// 逐个月经周期（阶段 7 Task 1，`BullCycleModel.cycles`）：卵泡与黄体长度、无排卵、登记延迟。只在 `phase7` 人群里取。
        case menstrualCycles = 7
        /// 白天零步心率与 Apple 日间 RHR（阶段 7 Task 2，`DaytimeHeartModel`）。
        case daytimeHeart = 8
        /// 夏令时切换后的睡眠与生理（阶段 7 Task 2，`ClockShift`）。
        case clockShift = 9
        /// 行为真值：journal、登记、晚间咖啡因、晚锻炼、掷币（阶段 7 Task 2，`BehaviorTruth`）。
        case behavior = 10
        /// 感觉打卡（阶段 7 Task 2，`FeelCheckInModel`）。
        case checkIn = 11
        /// 身体不适标签（阶段 7 Task 2，`UnwellTagBehavior`）。
        case unwellTags = 12
        /// 心肺通道：步行平均心率与心率恢复（阶段 7 Task 2，`CardioChannels`）。
        case cardio = 13
        /// 高原行的排期与幅度（阶段 7 Task 2 的 `.altitudeTrips` 场景，`AltitudeTrip`）。
        case altitude = 14
        /// WHOOP 睡眠 RHR 读数阶跃的开始夜（阶段 7 Task 2 的 `.whoopStep` 场景）。
        case whoopStep = 15
        /// Apple 单持的手表档与人内设备常数（阶段 7 车道 I Task 29，`AppleDeviceProfile`）。
        case appleDevice = 16
        /// Apple 单持的逐夜读数噪声与戴表（阶段 7 车道 I Task 29，`AppleReadingModel`）。
        case appleReadings = 17
        /// 记经期的激素避孕 / 宫内节育器使用者在健康 app 记没记避孕方式（阶段 7 Task 12 第二次预注册，裁定 R-P7-M13）。
        case contraceptionLogging = 18
        /// Apple 口径的白天负荷（活动能量）的逐夜噪声（车道 I T33b，`AppleLoadModel`，裁定 R-P7-I24）。
        case appleLoad = 19
        /// TS-6 realism variants (`docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, section 3.8), G1: the
        /// wear class (per person: 1 uniform) and, per night, 3 uniforms (WHOOP short-miss chain, long-gap start, long-gap length).
        /// Shared by both paths, so a person's long gaps fall on the same nights on WHOOP and Apple (`RealismModel`).
        case realismWear = 20
        /// G1, Apple path: the short-miss chain (per night: 1 uniform).
        case realismAppleWear = 21
        /// G2: Student-t scales for the nightly innovations of ln RMSSD, respiratory rate and skin temperature (per night: 24
        /// Gaussians, 8 per channel).
        case realismTails = 22
        /// G2, Apple path: Student-t scales for Apple's ln RMSSD, respiratory-rate and wrist-temperature device noise (per night:
        /// 24 Gaussians, 8 per channel).
        case realismAppleTails = 23
        /// G5 (d): short nights (per person: 1 uniform, the probability; per night: 2 uniforms, whether the night is short and its
        /// length).
        case realismSleep = 24
    }

    /// 同一 (population, user, stream) 永远得到同一个子种子；不同用途流之间统计独立。
    public static func derive(population: UInt64, user: Int, stream: Stream) -> UInt64 {
        var state = mix(population)
        state = mix(state ^ (UInt64(truncatingIfNeeded: user) &* 0x9E37_79B9_7F4A_7C15))
        state = mix(state ^ (stream.rawValue &* 0xD1B5_4A32_D192_ED03))
        return state
    }

    /// SplitMix64 的一步（https://prng.di.unimi.it/splitmix64.c）。
    static func mix(_ value: UInt64) -> UInt64 {
        var z = value &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
