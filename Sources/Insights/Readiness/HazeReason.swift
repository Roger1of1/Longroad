import Foundation

/// haze 的原因（数据不全时画面变朦胧而不是猜）。与规格 10.6 线稿态表一一对应（`HazeResolver`；对拍在 `AppCoreTests`）。rawValue 是契约。
public enum HazeReason: String, Sendable, Codable, CaseIterable {
    /// 临时结算：WHOOP 还没打分（规格 10.6 PENDING / 临时）。
    case awaitingScore
    /// recovery UNSCORABLE。
    case unscorable
    /// 昨夜没有 WHOOP 睡眠记录。
    case noSleepRecord
    /// TRAVEL：不评估。
    case travelNotAssessed
    /// 7 日均值不可评估（窗内有效 HRV 夜 < 3）。
    case weekWindowThin
    /// SWC 带未建立。
    case bandNotEstablished
    /// 昨天手表佩戴不足。
    case watchWearLow
    /// HealthKit 读不到。
    case appleDataUnavailable
    /// 基准年龄校准中。
    case bodyAgeCalibrating
    /// 快照超过 36 h（`SettlementFreshness.stale`）。
    case stale

    /// 这一原因让坡面虚线、档位不评估（`.full`）；否则坡度照常（`.partial`）: body-age calibration locks the body, and since
    /// SceneEngine 3.10.0 the wear reasons change nothing in the picture (they are said in the details).
    public var isFull: Bool {
        switch self {
        case .awaitingScore, .unscorable, .noSleepRecord, .travelNotAssessed, .weekWindowThin, .bandNotEstablished, .stale: true
        case .watchWearLow, .appleDataUnavailable, .bodyAgeCalibrating: false
        }
    }
}
