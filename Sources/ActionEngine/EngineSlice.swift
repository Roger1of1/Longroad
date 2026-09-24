import Foundation
import ModelEngine

/// 一天的引擎输出里动作引擎要读的那几位（`DailyEngineOutput` 的切片，阶段 4b 计划「偏离量的来源」表）。
/// 只从 `init(output:)` 构造，保证与引擎输出同一口径；Codable 是因为它随 `ActionDay` 进决定事件与回放夹具。
public struct EngineSlice: Sendable, Equatable, Codable {
    /// 当天运行的检测层（冷启动门控）；W 的长期层来源看 `longTerm`。
    public let activeLayers: ActiveLayers
    /// 急性 R2 候选（当夜黄）。
    public let acuteIsYellow: Bool
    /// 确认层红。R3 撤销由 `TriggerContext.revisedTransientDays` 另给（引擎的逐夜输出不回改）。
    public let cusumIsRed: Bool
    /// 7 日滚动 ln rMSSD 相对 SWC 带的位置（规格 5.5）；带未建立为 `.unavailable`。
    public let band: BandPosition
    /// Kiviniemi 2007 日级触发（规格 5.5）。
    public let kiviniemiTrigger: Bool
    /// 当夜 d_t(ln rMSSD) = y − 先验水平（规格 5.4 专为动作触发定义的偏离量）；当夜无观测为 nil。
    public let lnRMSSDDeviation: Double?
    /// 当夜是否有 ln rMSSD 观测：D 的冷启动门（规格 8.4「约 19 有效夜」）数它。
    public let hasLnRMSSDObservation: Bool
    /// 当天的行为层发现里有步数下降（`behaviorFindings` 含 `.steps`；行为层只报朝坏方向的发现，规格 7.3）。
    public let stepsDecline: Bool
    /// 当天的长期层发现里未好转的有氧指标（`.vo2Max` / `.walkingSpeed` 且 `isImprovement == false`），按 `FeatureKey.allCases` 序、不重复。
    public let aerobicDeclines: [FeatureKey]

    public init(output: DailyEngineOutput) {
        activeLayers = output.activeLayers
        acuteIsYellow = output.acuteIsYellow
        cusumIsRed = output.cusumIsRed
        band = output.band
        kiviniemiTrigger = output.kiviniemiTrigger
        let deviation = output.features[.lnRMSSD]?.deviationFromLevel
        lnRMSSDDeviation = deviation
        hasLnRMSSDObservation = deviation != nil
        stepsDecline = output.behaviorFindings.contains { $0.key == .steps }
        let declined = Set(output.longTermFindings.filter { !$0.isImprovement }.map(\.key))
        aerobicDeclines = FeatureKey.allCases.filter {
            ActionConstants.Triggers.aerobicDeclineKeys.contains($0) && declined.contains($0)
        }
    }
}
