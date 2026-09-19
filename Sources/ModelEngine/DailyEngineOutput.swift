import Foundation
import VitalsCore

/// 一天的引擎输出（契约「引擎快照与每日输出」）。Task 17 把 `labels` 写进 `DailySettlement.contextLabels`（R-17-1），
/// `degradations` 写 `"degraded"` 事件，`longTermFindings` / `behaviorFindings` 写 `"finding"` 事件（R-17-2）。
/// 公开 memberwise init：Task 17 的假引擎与 Storage 测试要构造替身。
public struct DailyEngineOutput: Sendable, Equatable, Codable {
    public let cycleID: CycleID
    public let dayIndex: Int
    public let activeLayers: ActiveLayers
    /// 当夜有效标签：`row.labels` ∪ 急性层追加的（R1 判定夜的临时 EXOGENOUS，R-8-4）∪ `snapshot.relabels[t]`。
    public let labels: Set<ContextLabel>
    /// 有输出的特征；非有限或布局不符的特征当日缺席（见 `Degradation`）。
    public let features: [FeatureKey: FeatureDailyOutput]
    /// 滞后稳健基线的四通道 z（缺基线或缺观测的通道不在字典里）。基线不是层，冷启动期也照常输出。
    public let baselineZ: [AcuteChannel: Double]
    public let acute: AcuteVerdict
    public let acuteIsYellow: Bool
    /// 确认层统计量。确认红色当夜是归零**前**的值；未激活为 0。
    public let cusumStatistic: Double
    public let cusumIsRed: Bool
    /// SWC 带位置；未激活为 `.unavailable`。
    public let band: BandPosition
    /// 通常为空，每 28 天可能非空。
    public let longTermFindings: [LongTermFinding]
    /// 每周第一天可能非空。
    public let behaviorFindings: [BehaviorFinding]
    public let degradations: [Degradation]

    public init(
        cycleID: CycleID,
        dayIndex: Int,
        activeLayers: ActiveLayers,
        labels: Set<ContextLabel>,
        features: [FeatureKey: FeatureDailyOutput],
        baselineZ: [AcuteChannel: Double],
        acute: AcuteVerdict,
        acuteIsYellow: Bool,
        cusumStatistic: Double,
        cusumIsRed: Bool,
        band: BandPosition,
        longTermFindings: [LongTermFinding],
        behaviorFindings: [BehaviorFinding],
        degradations: [Degradation]
    ) {
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.activeLayers = activeLayers
        self.labels = labels
        self.features = features
        self.baselineZ = baselineZ
        self.acute = acute
        self.acuteIsYellow = acuteIsYellow
        self.cusumStatistic = cusumStatistic
        self.cusumIsRed = cusumIsRed
        self.band = band
        self.longTermFindings = longTermFindings
        self.behaviorFindings = behaviorFindings
        self.degradations = degradations
    }
}
