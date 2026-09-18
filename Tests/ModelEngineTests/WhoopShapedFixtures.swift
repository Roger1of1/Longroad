import Foundation
import VitalsCore

/// 按 `Tests/WhoopClientTests/Fixtures/WhoopFixtures.swift` 的真实响应形状构造的两个相邻周期，
/// 已转成 VitalsCore 记录（`ModelEngineTests` 不能 import 别的测试目标）。
///
/// 时间戳按 `FeatureRow` 顶部的对齐图重排（本地时区 +08:00）：
///
///     周期 93845（已闭合、SCORED）：09-10 23:10 入睡 → 09-11 07:00 醒来（recovery）→ 白天 strain 14.2 → 09-11 23:30 入睡
///     周期 93846（进行中、PENDING）：09-11 23:30 入睡 → 09-12 07:05 醒来（recovery，校准期）→ 白天进行中，strain 尚无
///
/// 数值来源：周期取 `cyclePage`；主睡眠 93845 取 `sleepPage` 第一条，小睡取第二条；
/// recovery 分别取 `scoredRecovery`（93845）与 `calibratingRecovery`（93846，`sleep_id` aaaaaaaa…）。
/// fixtures 里没有 aaaaaaaa… 的睡眠体，这里按同样形状补一条，并故意让它慢波只有 25 分钟。
///
/// 注意阶段 1 的 `cyclePage` 把 93845 的 `start` 写成了主睡眠的 `end`（06:00Z，起床划界），那是 R-1-1 之前的
/// 理解；这里的 `cycle.start == mainSleep.start` 才是 WHOOP 模型。`cyclePage` 的 93846 用 −05:00 测 TRAVEL，
/// 与落位无关，这里两个周期都用 +08:00。
enum WhoopShapedFixtures {

    struct BadDate: Error {
        let text: String
    }

    /// 与 fixture JSON 同样写法的 UTC 时间戳，解析失败抛错而不是崩溃。
    static func iso(_ text: String) throws -> Date {
        guard let date = ISO8601DateFormatter().date(from: text) else { throw BadDate(text: text) }
        return date
    }

    static let offsetPlus8: TimeInterval = 8 * 3600

    // MARK: - 周期 93845：已闭合、已打分

    static func cycle93845() throws -> CycleRecord {
        try CycleRecord(
            cycleID: CycleID("93845"),
            start: iso("2026-09-10T15:10:00Z"),   // = 主睡眠入睡时刻（23:10 本地）
            end: iso("2026-09-11T15:30:00Z"),     // = 下一夜入睡时刻（23:30 本地）
            timezoneOffset: offsetPlus8,
            strain: 14.2,
            scoreState: .scored,
            updatedAt: iso("2026-09-11T15:31:00Z")
        )
    }

    static func mainSleep93845() throws -> SleepRecord {
        try SleepRecord(
            sleepID: SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"),
            start: iso("2026-09-10T15:10:00Z"),
            end: iso("2026-09-10T23:00:00Z"),     // 07:00 本地醒来
            timezoneOffset: offsetPlus8,
            isNap: false,
            scoreState: .scored,
            totalSleepTime: 26_400,   // light 14400 + SWS 5400 + REM 6600（stage_summary 毫秒 ÷ 1000）
            remTime: 6_600,
            slowWaveTime: 5_400,
            awakeTime: 1_800,
            respiratoryRate: 14.2,
            sleepNeeded: 28_800,      // baseline 27000000 + debt 1200000 + strain 600000 ms
            updatedAt: iso("2026-09-10T23:10:00Z")
        )
    }

    /// `sleepPage` 第二条：13:00–13:35 本地的小睡，落在 93845 的白天里。
    static func nap93845() throws -> SleepRecord {
        try SleepRecord(
            sleepID: SleepID("11111111-4661-442f-a9a4-f160dd7afae8"),
            start: iso("2026-09-11T05:00:00Z"),
            end: iso("2026-09-11T05:35:00Z"),
            timezoneOffset: offsetPlus8,
            isNap: true,
            scoreState: .scored,
            totalSleepTime: 1_800,
            remTime: 0,
            slowWaveTime: 300,
            awakeTime: 300,
            respiratoryRate: 13.8,
            sleepNeeded: nil,
            updatedAt: iso("2026-09-11T06:00:00Z")
        )
    }

    /// `scoredRecovery`：非校准期。
    static func recovery93845() throws -> RecoveryRecord {
        try RecoveryRecord(
            cycleID: CycleID("93845"),
            sleepID: SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"),
            scoreState: .scored,
            userCalibrating: false,
            restingHeartRate: 52,
            hrvRMSSD: 61.5,
            spo2Percentage: 96.3,
            skinTempCelsius: 33.2,
            updatedAt: iso("2026-09-10T23:10:00Z")
        )
    }

    // MARK: - 周期 93846：进行中、未打分，但清晨 recovery 已打分（校准期）

    static func cycle93846() throws -> CycleRecord {
        try CycleRecord(
            cycleID: CycleID("93846"),
            start: iso("2026-09-11T15:30:00Z"),   // = 主睡眠入睡时刻（23:30 本地）= 93845.end
            end: nil,
            timezoneOffset: offsetPlus8,
            strain: nil,
            scoreState: .pendingScore,
            updatedAt: iso("2026-09-11T23:06:00Z")
        )
    }

    /// `calibratingRecovery` 引用的睡眠 aaaaaaaa…，fixtures 无睡眠体，按 `sleepPage` 形状补齐；慢波 25 分钟。
    static func mainSleep93846() throws -> SleepRecord {
        try SleepRecord(
            sleepID: SleepID("aaaaaaaa-4661-442f-a9a4-f160dd7afae8"),
            start: iso("2026-09-11T15:30:00Z"),
            end: iso("2026-09-11T23:05:00Z"),     // 07:05 本地醒来
            timezoneOffset: offsetPlus8,
            isNap: false,
            scoreState: .scored,
            totalSleepTime: 22_500,   // light 15000 + SWS 1500 + REM 6000
            remTime: 6_000,
            slowWaveTime: 1_500,
            awakeTime: 2_100,
            respiratoryRate: 13.9,
            sleepNeeded: 28_800,
            updatedAt: iso("2026-09-11T23:15:00Z")
        )
    }

    /// `calibratingRecovery`：校准期。
    static func recovery93846() throws -> RecoveryRecord {
        try RecoveryRecord(
            cycleID: CycleID("93846"),
            sleepID: SleepID("aaaaaaaa-4661-442f-a9a4-f160dd7afae8"),
            scoreState: .scored,
            userCalibrating: true,
            restingHeartRate: 54,
            hrvRMSSD: 58.0,
            spo2Percentage: 95.1,
            skinTempCelsius: 33.4,
            updatedAt: iso("2026-09-11T23:15:00Z")
        )
    }
}
