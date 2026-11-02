import Foundation

/// Apple Watch 的一夜（阶段 7 车道 I）：主睡眠与小睡的分段汇总 + 主睡眠区间内的夜间生理汇总。一夜一条原始观测
///（`ObservationKind.appleNight`，键 = `cycleID`），由 `AppleNightAssembler` 翻译成与 WHOOP 同形的周期 / 睡眠 / 恢复记录；
/// 除了翻译方，别处不读本类型的字段（车道 I「唯一来源不变式」）。
public struct AppleNightRecord: Sendable, Equatable, Codable {

    /// Apple 夜的周期号前缀。与 WHOOP 的 UUID、占位行的 `missing-` 都不冲突（裁定 R-P7-I9）。
    public static let cycleIDPrefix = "aw-"

    /// `aw-<夜锚点日>`。
    public let cycleID: CycleID
    public let main: SleepSession
    /// 归到本夜所在周期的小睡（`SleepSessionBuilder.nights`），按开始时刻升序。
    public let naps: [SleepSession]
    /// 睡眠 RHR（bpm，`AppleNightPhysiology.sleepRestingHeartRate`）；桶不够为 nil。
    public let sleepRHR: Double?
    /// 主睡眠区间内有 Apple Watch 心率的 5 分钟桶数。
    public let heartBucketCount: Int
    /// 区间内 `heartRateVariabilityRMSSD` 的中位（毫秒）；本系统没有这个类型或手表不写（Series 12 / Ultra 4 之前）为 nil。
    public let hrvRMSSD: Double?
    public let rmssdSampleCount: Int
    /// 区间内 `heartRateVariabilitySDNN` 的中位（毫秒）。**不进** `lnRMSSD`（构念不同，裁定 R-P7-I12）。
    public let hrvSDNN: Double?
    public let sdnnSampleCount: Int
    public let respiratoryRate: Double?
    /// `appleSleepingWristTemperature`，°C 绝对值。
    public let wristTemperatureCelsius: Double?
    public let spo2Percentage: Double?
    /// 主睡眠区间心率样本的设备型号（`HKSourceRevision.productType`，如 `Watch7,1`）；换表检测用（裁定 R-P7-I16）。
    public let watchProductType: String?
    /// 读取时手表已同步到主睡眠结束之后的心率（至少一条样本的开始晚于 `main.end`）。false = 手表还没把这一夜同步完，
    /// 这一夜按 PENDING（裁定 R-P7-I15）。只记是否，不记最后一条的时刻：否则白天每次重读都算内容变了。
    public let isSyncedAfterWake: Bool
    /// 读取时刻，也是内容的版本戳（内容没变的重读不覆盖，见 `hasSameMeasurements`）。
    public let fetchedAt: Date
    /// How well the night was recorded (HK-4, 1 November 2026: watchOS version, heart-rate coverage of the main sleep and its
    /// halves; since 2 November 2026 also DQ-1's RMSSD over asleep stages; `AppleNightQuality`). Recorded only, read by nothing
    /// that makes output (DQ-1's shadow and lr-inspect read it), and outside `hasSameMeasurements`.
    /// nil in nights stored before HK-4 (the key is absent from their payloads and decodes as nil) and in records built
    /// without a HealthKit read.
    public let quality: AppleNightQuality?

    public init(
        cycleID: CycleID, main: SleepSession, naps: [SleepSession],
        sleepRHR: Double?, heartBucketCount: Int,
        hrvRMSSD: Double?, rmssdSampleCount: Int, hrvSDNN: Double?, sdnnSampleCount: Int,
        respiratoryRate: Double?, wristTemperatureCelsius: Double?, spo2Percentage: Double?,
        watchProductType: String?, isSyncedAfterWake: Bool, fetchedAt: Date, quality: AppleNightQuality? = nil
    ) {
        self.cycleID = cycleID
        self.main = main
        self.naps = naps
        self.sleepRHR = sleepRHR
        self.heartBucketCount = heartBucketCount
        self.hrvRMSSD = hrvRMSSD
        self.rmssdSampleCount = rmssdSampleCount
        self.hrvSDNN = hrvSDNN
        self.sdnnSampleCount = sdnnSampleCount
        self.respiratoryRate = respiratoryRate
        self.wristTemperatureCelsius = wristTemperatureCelsius
        self.spo2Percentage = spo2Percentage
        self.watchProductType = watchProductType
        self.isSyncedAfterWake = isSyncedAfterWake
        self.fetchedAt = fetchedAt
        self.quality = quality
    }

    /// 一夜的周期号：`aw-<夜锚点日>`。
    public static func cycleID(anchorDay: String) -> CycleID {
        CycleID(cycleIDPrefix + anchorDay)
    }

    /// 是否是 Apple 夜的周期号。
    public static func isAppleNight(_ cycleID: CycleID) -> Bool {
        cycleID.rawValue.hasPrefix(cycleIDPrefix)
    }

    /// The same night with a new version stamp (29 October 2026): when the next night was deleted in Apple Health, this
    /// night's cycle changed although its measurements did not (`VitalsStore.removeAppleNights`).
    public func restamped(at date: Date) -> AppleNightRecord {
        replacing(fetchedAt: date, quality: quality)
    }

    /// The same night, same version stamp, with another quality record (HK-4): `VitalsStore.ingest(appleNight:fetchedAt:)`
    /// writes it when a re-read differs from the stored night only in `quality`.
    public func with(quality: AppleNightQuality?) -> AppleNightRecord {
        replacing(fetchedAt: fetchedAt, quality: quality)
    }

    private func replacing(fetchedAt: Date, quality: AppleNightQuality?) -> AppleNightRecord {
        AppleNightRecord(
            cycleID: cycleID, main: main, naps: naps, sleepRHR: sleepRHR, heartBucketCount: heartBucketCount,
            hrvRMSSD: hrvRMSSD, rmssdSampleCount: rmssdSampleCount, hrvSDNN: hrvSDNN, sdnnSampleCount: sdnnSampleCount,
            respiratoryRate: respiratoryRate, wristTemperatureCelsius: wristTemperatureCelsius, spo2Percentage: spo2Percentage,
            watchProductType: watchProductType, isSyncedAfterWake: isSyncedAfterWake, fetchedAt: fetchedAt, quality: quality
        )
    }

    /// 除 `fetchedAt` 之外的全部字段是否相同（存储层据此判断「重读一次、内容没变」，同 `AppleDailyRecord.hasSameMeasurements`）。
    /// `quality` is left out too (HK-4, 1 November 2026): nothing that makes output reads it, so a night that differs only
    /// there (above all every stored night re-read for the first time after HK-4, whose `quality` is nil) is the same version
    /// of the night. Its stamp must not move, because the assembled cycle, sleep and recovery carry it and a newer stamp makes
    /// the settlement store them `.replaced` and replay the engine for nothing. The store writes the new quality in place
    /// instead (`VitalsStore.ingest(appleNight:fetchedAt:)`).
    public func hasSameMeasurements(as other: AppleNightRecord) -> Bool {
        cycleID == other.cycleID
            && main == other.main
            && naps == other.naps
            && sleepRHR == other.sleepRHR
            && heartBucketCount == other.heartBucketCount
            && hrvRMSSD == other.hrvRMSSD
            && rmssdSampleCount == other.rmssdSampleCount
            && hrvSDNN == other.hrvSDNN
            && sdnnSampleCount == other.sdnnSampleCount
            && respiratoryRate == other.respiratoryRate
            && wristTemperatureCelsius == other.wristTemperatureCelsius
            && spo2Percentage == other.spo2Percentage
            && watchProductType == other.watchProductType
            && isSyncedAfterWake == other.isSyncedAfterWake
    }
}
