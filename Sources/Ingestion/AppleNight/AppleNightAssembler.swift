import Foundation
import ModelEngine
import VitalsCore

/// Apple 夜 → 与 WHOOP 同形的周期 / 睡眠 / 恢复记录（阶段 7 车道 I，裁定 R-P7-I9）。纯函数、确定性：同一组夜逐位同一产出，
/// 所以逐日推进与全量重放共用它就是「增量 = 全量」。
///
/// - **周期**：`start` = 主睡眠入睡、`end` = 下一个主睡眠入睡（与 WHOOP 周期同义，规格 4.3），最新一条开放；时区取入睡时的偏移；
///   strain 恒 nil（Apple 的负荷不走 strain，裁定 R-P7-I14）；没戴的夜不出周期，下标由 `FeatureRowBuilder` 的占位行补（R-P7-I2）。
///   `updatedAt` is the night's read time, and for a closed cycle the later of its night's and the next night's, so the store
///   records the close (29 October 2026).
/// - **睡眠**：主睡眠一条（`<周期号>-main`）+ 每个小睡一条（`<周期号>-nap-<开始时刻秒>`，重读时不因别的小睡增减而换号）；
///   `sleepNeeded` 恒 nil（Apple 没有，下游按 T35 的替代）；深睡进 `slowWaveTime`。
/// - **恢复**：打分态与校准夜按 `AppleNightScoring`；只有 `SCORED` 带数值（WHOOP 的 score 对象也只在 SCORED 时有）；
///   `hrvRMSSD` 只收 RMSSD，SDNN 不进（裁定 R-P7-I12）。车道 I T38 第二部分：**只有 SDNN 的表**（这台表——按 `watchProductType`——
///   在全部夜里从没写过 RMSSD 样本）的夜另填 `hrvSDNN`（样本数 ≥ `EngineParameters.SWC.sdnnMinimumSamples`），引擎只让它进坡度；
///   写过 RMSSD 的表一夜都不填，两种 HRV 不在同一条带里混。
/// - **换表**：主睡眠区间心率样本的设备型号与上一个已知型号不同 → 这一夜的入睡时刻进 `deviceChanges`，校准夜重新数（R-P7-I16）。
/// - **换来源**（T32 缺口 ②）：`calibrationRestarts`（换到 Apple Watch 的生效时刻，`NightSourceTimeline.starts(of: .appleWatch)`）之后的
///   第一夜起校准夜重新数（R-P7-I15「换来源后的前 4 个打分夜」）；不进 `deviceChanges`（换来源的时刻由时间线另进硬件更换）。缺省空 = 照旧。
public enum AppleNightAssembler {

    public static func assemble(_ nights: [AppleNightRecord], calibrationRestarts: [Date] = []) -> AssembledNights {
        let ordered = deduplicated(nights).sorted {
            ($0.main.start, $0.cycleID.rawValue) < ($1.main.start, $1.cycleID.rawValue)
        }
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var deviceChanges: [Date] = []
        var lastProductType: String?
        var scoredSinceReset = 0
        // 车道 I T38 第二部分：写过 RMSSD 的表（没有型号的夜归一类「未知表」）。
        let rmssdWatches = Set(ordered.filter { $0.rmssdSampleCount > 0 }.map { $0.watchProductType ?? "" })

        var restarts = calibrationRestarts.sorted()[...]
        for (index, night) in ordered.enumerated() {
            if let restart = restarts.first, night.main.start >= restart {
                scoredSinceReset = 0
                restarts = restarts.drop { $0 <= night.main.start }
            }
            if let product = night.watchProductType {
                if let previous = lastProductType, previous != product {
                    deviceChanges.append(night.main.start)
                    scoredSinceReset = 0
                }
                lastProductType = product
            }
            let recoveryState = AppleNightScoring.recoveryState(night)
            let isCalibrating = recoveryState.hasScore && scoredSinceReset < AppleNightScoring.calibratingNights
            if recoveryState.hasScore { scoredSinceReset += 1 }

            let next = index + 1 < ordered.count ? ordered[index + 1] : nil
            // A cycle that closes carries the later of the two nights' read times, as a WHOOP cycle's `updated_at` moves when it
            // closes: the store keeps a cycle only when its stamp is newer (`VitalsStore.ingest(cycle:)`), so a closing cycle
            // stamped with its own night's unchanged read time stayed open in the store for good.
            cycles.append(CycleRecord(
                cycleID: night.cycleID, start: night.main.start, end: next?.main.start,
                timezoneOffset: night.main.timezoneOffset, strain: nil, scoreState: .scored,
                updatedAt: next.map { max(night.fetchedAt, $0.fetchedAt) } ?? night.fetchedAt
            ))

            let mainID = mainSleepID(night.cycleID)
            sleeps.append(sleepRecord(night.main, id: mainID, isNap: false, night: night))
            for nap in night.naps {
                sleeps.append(sleepRecord(nap, id: napSleepID(night.cycleID, start: nap.start), isNap: true, night: night))
            }

            let scored = recoveryState.hasScore
            let sdnnOnlyWatch = !rmssdWatches.contains(night.watchProductType ?? "")
            let sdnn = scored && sdnnOnlyWatch && night.sdnnSampleCount >= EngineParameters.SWC.sdnnMinimumSamples ? night.hrvSDNN : nil
            recoveries[night.cycleID] = RecoveryRecord(
                cycleID: night.cycleID, sleepID: mainID, scoreState: recoveryState, userCalibrating: isCalibrating,
                restingHeartRate: scored ? night.sleepRHR : nil,
                hrvRMSSD: scored ? night.hrvRMSSD : nil,
                spo2Percentage: scored ? night.spo2Percentage : nil,
                skinTempCelsius: scored ? night.wristTemperatureCelsius : nil,
                updatedAt: night.fetchedAt,
                hrvSDNN: sdnn
            )
        }
        return AssembledNights(
            cycles: cycles,
            sleeps: sleeps.sorted { ($0.start, $0.sleepID.rawValue) < ($1.start, $1.sleepID.rawValue) },
            recoveries: recoveries,
            deviceChanges: deviceChanges
        )
    }

    /// 主睡眠的睡眠号：`<周期号>-main`。
    public static func mainSleepID(_ cycleID: CycleID) -> SleepID {
        SleepID(cycleID.rawValue + "-main")
    }

    /// 小睡的睡眠号：`<周期号>-nap-<开始时刻的 Unix 秒>`。
    public static func napSleepID(_ cycleID: CycleID, start: Date) -> SleepID {
        SleepID(cycleID.rawValue + "-nap-" + String(Int(start.timeIntervalSince1970.rounded(.down))))
    }

    // MARK: - 内部

    /// 同一周期号出现多次（调用方拼了新旧两批）时留读取时刻最晚的一条；并列留后出现的。DQ-1's shadow reads the same nights
    /// (`AppleNightQualityShadow.evaluate`).
    static func deduplicated(_ nights: [AppleNightRecord]) -> [AppleNightRecord] {
        var latest: [CycleID: AppleNightRecord] = [:]
        for night in nights {
            if let kept = latest[night.cycleID], kept.fetchedAt > night.fetchedAt { continue }
            latest[night.cycleID] = night
        }
        return Array(latest.values)
    }

    private static func sleepRecord(_ session: SleepSession, id: SleepID, isNap: Bool, night: AppleNightRecord) -> SleepRecord {
        let state = AppleNightScoring.sleepState(night)
        let scored = state.hasScore
        return SleepRecord(
            sleepID: id, start: session.start, end: session.end, timezoneOffset: session.timezoneOffset,
            isNap: isNap, scoreState: state,
            totalSleepTime: scored ? session.asleepTime : nil,
            remTime: scored ? session.remTime : nil,
            slowWaveTime: scored ? session.deepTime : nil,
            awakeTime: scored ? session.awakeTime : nil,
            respiratoryRate: scored && !isNap ? night.respiratoryRate : nil,
            sleepNeeded: nil,
            updatedAt: night.fetchedAt
        )
    }
}
