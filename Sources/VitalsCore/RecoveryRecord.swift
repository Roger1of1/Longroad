import Foundation

/// WHOOP API v2 `recovery` 资源的一条记录。
///
/// 字段来源：https://developer.whoop.com/api/ （2026-09-12 核实）
/// 本 app 不使用 `recovery_score` —— 它在校准期基于人群常模而非个人基线（规格 5.7）。
public struct RecoveryRecord: Sendable, Codable, Equatable {
    public let cycleID: CycleID
    public let sleepID: SleepID
    public let scoreState: ScoreState
    /// WHOOP 仍在用人群常模而非个人基线时为 true。连续 4 次 recovery 后转 false。
    public let userCalibrating: Bool
    /// 睡眠期静息心率，bpm。向最后一段慢波睡眠加权。
    public let restingHeartRate: Double?
    /// 睡眠期 rMSSD，毫秒。
    public let hrvRMSSD: Double?
    public let spo2Percentage: Double?
    /// 皮肤温度绝对值，摄氏度。不是相对基线的偏差。
    public let skinTempCelsius: Double?
    public let updatedAt: Date
    /// 只有 SDNN 的 Apple Watch（Series 8–11 / Ultra 1–3、SE）那一夜的 SDNN，毫秒（阶段 7 车道 I T38 第二部分）：`AppleNightAssembler`
    /// 只在这台表从没写过 RMSSD 时填，引擎只让它进坡度（SWC 带）。WHOOP 与写 RMSSD 的表恒 nil——合成编码缺键，WHOOP 的记录逐字节不变。
    public let hrvSDNN: Double?

    public init(
        cycleID: CycleID, sleepID: SleepID, scoreState: ScoreState,
        userCalibrating: Bool, restingHeartRate: Double?, hrvRMSSD: Double?,
        spo2Percentage: Double?, skinTempCelsius: Double?, updatedAt: Date, hrvSDNN: Double? = nil
    ) {
        self.cycleID = cycleID
        self.sleepID = sleepID
        self.scoreState = scoreState
        self.userCalibrating = userCalibrating
        self.restingHeartRate = restingHeartRate
        self.hrvRMSSD = hrvRMSSD
        self.spo2Percentage = spo2Percentage
        self.skinTempCelsius = skinTempCelsius
        self.updatedAt = updatedAt
        self.hrvSDNN = hrvSDNN
    }

    /// 规格 5.7：只有 SCORED 才入模。校准期仍入模但降权。
    public var isUsableForModelling: Bool {
        scoreState.hasScore && restingHeartRate != nil && hrvRMSSD != nil
    }

    /// 规格 5.7：校准期观测噪声方差 ×4。
    public var observationNoiseMultiplier: Double {
        userCalibrating ? 4.0 : 1.0
    }

    /// 规格 5.7：校准期不进入任何检测器。
    public var isUsableForDetection: Bool {
        isUsableForModelling && !userCalibrating
    }
}
