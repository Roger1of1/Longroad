import Foundation

/// `HazeResolver` 的中立输入：与 `SceneEngine.SettlementFacts` 同义的几个事实位（`Insights` 不依赖 SceneEngine；对拍在 `AppCoreTests`），
/// 外加线稿态表里 `SettlementFacts` 只以「状态档为 nil」表达的两种情形（带未建立、7 日窗太薄）与快照是否过期。
public struct HazeFacts: Sendable, Equatable {
    /// 临时结算（14:00 超时，recovery 还没 SCORED）。
    public let isProvisional: Bool
    /// recovery 已 SCORED。
    public let isScored: Bool
    /// 昨夜有 WHOOP 睡眠记录。
    public let hasSleepRecord: Bool
    /// 当日 TRAVEL。
    public let isTravel: Bool
    /// SWC 带已建立。
    public let bandEstablished: Bool
    /// 7 日均值可评估（窗内有效 HRV 夜 ≥ 3）。
    public let weekWindowEvaluable: Bool
    /// Apple Watch 昨日佩戴充足且有手表来源。
    public let watchWornYesterday: Bool
    /// HealthKit 读得到。
    public let appleDataAvailable: Bool
    /// 基准年龄校准中。
    public let isAgeCalibrating: Bool
    /// 快照超过 36 h。
    public let isStale: Bool

    public init(
        isProvisional: Bool, isScored: Bool, hasSleepRecord: Bool, isTravel: Bool, bandEstablished: Bool,
        weekWindowEvaluable: Bool, watchWornYesterday: Bool, appleDataAvailable: Bool, isAgeCalibrating: Bool, isStale: Bool
    ) {
        self.isProvisional = isProvisional
        self.isScored = isScored
        self.hasSleepRecord = hasSleepRecord
        self.isTravel = isTravel
        self.bandEstablished = bandEstablished
        self.weekWindowEvaluable = weekWindowEvaluable
        self.watchWornYesterday = watchWornYesterday
        self.appleDataAvailable = appleDataAvailable
        self.isAgeCalibrating = isAgeCalibrating
        self.isStale = isStale
    }

    /// 一切正常的一天（测试与调用方在此基础上改一两位）。
    public static let complete = HazeFacts(
        isProvisional: false, isScored: true, hasSleepRecord: true, isTravel: false, bandEstablished: true,
        weekWindowEvaluable: true, watchWornYesterday: true, appleDataAvailable: true, isAgeCalibrating: false, isStale: false
    )
}
