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
    /// The night's labels on its own day; the labels later days read for it are `persistentLabels(relabel:)`.
    public let labels: Set<ContextLabel>
    /// 有输出的特征；非有限、协方差非正定或布局不符的特征当日缺席（见 `Degradation`）。
    public let features: [FeatureKey: FeatureDailyOutput]
    /// 滞后稳健基线的四通道 z（缺基线或缺观测的通道不在字典里）。基线不是层，冷启动期也照常输出。
    public let baselineZ: [AcuteChannel: Double]
    public let acute: AcuteVerdict
    public let acuteIsYellow: Bool
    /// 确认层统计量。确认红色当夜是归零**前**的值；未激活为 0。
    public let cusumStatistic: Double
    public let cusumIsRed: Bool
    /// 确认层确认成立（连续两夜越阈）但次要通道门没开：当夜**不**报红、统计量不清零（规格 7.1 确认层，ModelEngine 2.2.0）。
    /// 门 = 当夜或前 2 夜里呼吸率或皮温的基线 z ≥ 2（`EngineParameters.CUSUM.secondaryGate…`）。复盘「为什么没红」看这一位；
    /// 两个通道在这 3 夜里都没有 z 时另有一条 `cusum.secondaryGateUnassessable` 降级。未激活或未确认为 false。
    public let cusumGateWithheld: Bool
    /// 当夜确认层生效的阈值 = h × R0 倍数（`CUSUMState.threshold` × `AcuteStepOutput.thresholdMultiplier`；带 R0 标签的夜 ×1.5，只有 CLOCK_SHIFT 时 ×1.25）。
    /// 只读出口，不参与任何计算（阶段 4 Task 12：推送层按 PPV 收紧级比较 `cusumStatistic` 与它，`AcutePushPolicy`）。
    /// 确认层未激活的夜为 nil；阶段 4 之前落库的 engineRun JSON 没有这个键，解出 nil。
    public let cusumThreshold: Double?
    /// SWC 带位置（逐日，没有滞回）；未激活为 `.unavailable`。动作 D 的「带下」来源读它（R-A5，不经滞回）。
    public let band: BandPosition
    /// 持续带位置（坡度档滞回，阶段 7 Task 16，ModelEngine 2.13.0，裁定 R-P7-26）：7 日均值越过带沿外 m 个半宽、连续 n 个可评估日才换
    ///（`SustainedBandState`，m、n 见 `EngineParameters.SustainedBand`）。档位读它（`AgeEngine.StatusItem.tier(output:isScored:)`）。
    /// 2.13.0 起的输出恒非 nil：SWC 层未激活或当天不可评估（带未建立、7 日均值不可算）为 `.unavailable`。
    /// nil 只出现在 2.13.0 之前落库的 engineRun JSON（没有这个键）与不设它的替身里，消费方退回 `band`。
    public let sustainedBand: BandPosition?
    /// SWC 带的比较量：`rows[t−6...t]` 有效 ln rMSSD 的均值（规格 5.5，含当夜）。带层未激活或有效夜不足时 nil；
    /// 带未建立时也可能非 nil（有均值、没有带可比）。
    public let swcRolling7Mean: Double?
    /// 规格 5.5 的 Kiviniemi 2007 日级触发：单夜 ln rMSSD < 10 日均值 − 1 SD，或连续 2 天下降。带层未激活时 false。
    /// 与带是否建立无关（`SWCStep.kiviniemiDailyTrigger` 原样写入）。
    public let kiviniemiTrigger: Bool
    /// 通常为空，每 28 天可能非空。
    public let longTermFindings: [LongTermFinding]
    /// 每周第一天可能非空。
    public let behaviorFindings: [BehaviorFinding]
    public let degradations: [Degradation]
    /// δ_level 第 12 周重选的结果（ModelEngine 2.6.0，阶段 4 Task 5）：只在选定日（首个打分日 + 84 天）非 nil。
    /// 当天的 `features` 仍是 0.97 主滤波器算的（重选在第 6 步之后判定），次日起按选定 δ。`EngineService` 另落一条事件。
    public let discountReselection: DiscountReselection?
    /// 规格 12「模型状态损坏」后重新初始化为先验、仍在「校准中」的特征（ModelEngine 2.9.0；`FeatureStateGuard`），按 `FeatureKey.allCases`
    /// 的顺序。这些特征的 `features` 照常输出，但水平是从先验重新学起的，消费方应按「校准中」对待；长期层期间不评估它们。
    /// 没有时为 nil（合成编码对 nil 不写键，正常日子的 JSON 与 2.8.0 同形）；2.9.0 之前落库的 engineRun 没有这个键，解出 nil。
    public let recalibratingFeatures: [FeatureKey]?
    /// 只输出的辅助通道 z（阶段 7 Task 13，裁定 R-P7-38）：目前只有夜前白天零步心率（`AuxiliaryChannel.daytimeRestingHeartRate`，
    /// 同急性层的滞后窗与刻度、下限 1.5 bpm）。只确认——不进任何决定（门的变体除外）；给「有点不对劲」与详情层读。
    /// 没有时为 nil（合成编码不写键：WHOOP 单持、手表不记白天心率的日子与 2.16.0 同形；旧 JSON 解出 nil）。
    public let baselineAuxiliaryZ: [AuxiliaryChannel: Double]?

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
        cusumGateWithheld: Bool = false,
        cusumThreshold: Double? = nil,
        band: BandPosition,
        sustainedBand: BandPosition? = nil,
        swcRolling7Mean: Double? = nil,
        kiviniemiTrigger: Bool = false,
        longTermFindings: [LongTermFinding],
        behaviorFindings: [BehaviorFinding],
        degradations: [Degradation],
        discountReselection: DiscountReselection? = nil,
        recalibratingFeatures: [FeatureKey]? = nil,
        baselineAuxiliaryZ: [AuxiliaryChannel: Double]? = nil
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
        self.cusumGateWithheld = cusumGateWithheld
        self.cusumThreshold = cusumThreshold
        self.band = band
        self.sustainedBand = sustainedBand
        self.swcRolling7Mean = swcRolling7Mean
        self.kiviniemiTrigger = kiviniemiTrigger
        self.longTermFindings = longTermFindings
        self.behaviorFindings = behaviorFindings
        self.degradations = degradations
        self.discountReselection = discountReselection
        self.recalibratingFeatures = recalibratingFeatures
        self.baselineAuxiliaryZ = baselineAuxiliaryZ
    }
}

// MARK: - Codable

/// Encoding is the synthesized one written out, with one change (29 October 2026): `labels` is written sorted by raw value. A
/// `Set` iterates in an order that follows the per-process hash seed, so the synthesized encoding gave the same output different
/// bytes in two launches whenever a night had two or more labels (`engineRun` details, exports). Same JSON shape (an array of
/// strings), optional keys still omitted when nil; decoding accepts any order, as before. No numeric output changes.
///
/// 解码手写，只为后加的键用 `decodeIfPresent`：第二波之前落库的 engineRun 事件 JSON 没有
/// `swcRolling7Mean` / `kiviniemiTrigger`，解出 nil / false；2.2.0 之前的没有 `cusumGateWithheld`，解出 false；
/// 阶段 4 Task 12 之前的没有 `cusumThreshold`，解出 nil（合成编码对 nil 不写键，未激活夜的 JSON 同样没有它）。
/// 2.6.0 之前的没有 `discountReselection`，解出 nil（合成编码对 nil 不写键，非选定日的 JSON 与 2.5.0 同形）。
/// 2.9.0 之前的没有 `recalibratingFeatures`，解出 nil（同上，没有特征在校准中的日子与 2.8.0 同形）。
/// 2.13.0 之前的没有 `sustainedBand`，解出 nil（消费方退回 `band`）。
extension DailyEngineOutput {
    /// The synthesized keys, written out: with both methods hand-written the compiler no longer derives them.
    private enum CodingKeys: String, CodingKey {
        case cycleID, dayIndex, activeLayers, labels, features, baselineZ, acute, acuteIsYellow, cusumStatistic, cusumIsRed
        case cusumGateWithheld, cusumThreshold, band, sustainedBand, swcRolling7Mean, kiviniemiTrigger, longTermFindings
        case behaviorFindings, degradations, discountReselection, recalibratingFeatures, baselineAuxiliaryZ
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cycleID = try container.decode(CycleID.self, forKey: .cycleID)
        dayIndex = try container.decode(Int.self, forKey: .dayIndex)
        activeLayers = try container.decode(ActiveLayers.self, forKey: .activeLayers)
        labels = try container.decode(Set<ContextLabel>.self, forKey: .labels)
        features = try container.decode([FeatureKey: FeatureDailyOutput].self, forKey: .features)
        baselineZ = try container.decode([AcuteChannel: Double].self, forKey: .baselineZ)
        acute = try container.decode(AcuteVerdict.self, forKey: .acute)
        acuteIsYellow = try container.decode(Bool.self, forKey: .acuteIsYellow)
        cusumStatistic = try container.decode(Double.self, forKey: .cusumStatistic)
        cusumIsRed = try container.decode(Bool.self, forKey: .cusumIsRed)
        cusumGateWithheld = try container.decodeIfPresent(Bool.self, forKey: .cusumGateWithheld) ?? false
        cusumThreshold = try container.decodeIfPresent(Double.self, forKey: .cusumThreshold)
        band = try container.decode(BandPosition.self, forKey: .band)
        sustainedBand = try container.decodeIfPresent(BandPosition.self, forKey: .sustainedBand)
        swcRolling7Mean = try container.decodeIfPresent(Double.self, forKey: .swcRolling7Mean)
        kiviniemiTrigger = try container.decodeIfPresent(Bool.self, forKey: .kiviniemiTrigger) ?? false
        longTermFindings = try container.decode([LongTermFinding].self, forKey: .longTermFindings)
        behaviorFindings = try container.decode([BehaviorFinding].self, forKey: .behaviorFindings)
        degradations = try container.decode([Degradation].self, forKey: .degradations)
        discountReselection = try container.decodeIfPresent(DiscountReselection.self, forKey: .discountReselection)
        recalibratingFeatures = try container.decodeIfPresent([FeatureKey].self, forKey: .recalibratingFeatures)
        baselineAuxiliaryZ = try container.decodeIfPresent([AuxiliaryChannel: Double].self, forKey: .baselineAuxiliaryZ)
    }

    /// The synthesized encoding in declaration order, `labels` sorted (see above).
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cycleID, forKey: .cycleID)
        try container.encode(dayIndex, forKey: .dayIndex)
        try container.encode(activeLayers, forKey: .activeLayers)
        try container.encode(labels.sorted { $0.rawValue < $1.rawValue }, forKey: .labels)
        try container.encode(features, forKey: .features)
        try container.encode(baselineZ, forKey: .baselineZ)
        try container.encode(acute, forKey: .acute)
        try container.encode(acuteIsYellow, forKey: .acuteIsYellow)
        try container.encode(cusumStatistic, forKey: .cusumStatistic)
        try container.encode(cusumIsRed, forKey: .cusumIsRed)
        try container.encode(cusumGateWithheld, forKey: .cusumGateWithheld)
        try container.encodeIfPresent(cusumThreshold, forKey: .cusumThreshold)
        try container.encode(band, forKey: .band)
        try container.encodeIfPresent(sustainedBand, forKey: .sustainedBand)
        try container.encodeIfPresent(swcRolling7Mean, forKey: .swcRolling7Mean)
        try container.encode(kiviniemiTrigger, forKey: .kiviniemiTrigger)
        try container.encode(longTermFindings, forKey: .longTermFindings)
        try container.encode(behaviorFindings, forKey: .behaviorFindings)
        try container.encode(degradations, forKey: .degradations)
        try container.encodeIfPresent(discountReselection, forKey: .discountReselection)
        try container.encodeIfPresent(recalibratingFeatures, forKey: .recalibratingFeatures)
        try container.encodeIfPresent(baselineAuxiliaryZ, forKey: .baselineAuxiliaryZ)
    }
}

// MARK: - The night's labels on later days

/// Engines review E1 (9 November 2026). `labels` is the night's set on its own day: it carries the acute layer's provisional
/// EXOGENOUS on an R1 night (`EngineRunner`'s `todayRow` and step 7's `swcOverrides`). From the next day on, the engine's windows
/// read the row's own labels plus the relabels it holds (`FeatureRow.effectiveLabels(relabel:)`), so an R1 night keeps EXOGENOUS
/// only when the next night confirms it (R1b writes `relabels[t] = .exogenous`). These two members give that later set from an
/// output, for readers that rebuild the engine's windows from stored outputs (Insights' rows, `Ingestion.InsightsNightRows`).
/// Computed, not encoded: no stored byte or engine output changes.
extension DailyEngineOutput {
    /// `labels` without the provisional EXOGENOUS of an R1 night (`acute == .exogenousSingleNight`): the night's row labels as every
    /// later day of the engine reads them, before any relabel. Only the acute layer gives EXOGENOUS (R1's provisional label and R1b's
    /// relabel; no row builder or labeller assigns it), so this never removes a label of the row itself. On a forward run
    /// `relabels[t]` is nil on day t, so `labels` holds no relabel either.
    public var persistentLabels: Set<ContextLabel> {
        guard acute == .exogenousSingleNight else { return labels }
        var result = labels
        result.remove(.exogenous)
        return result
    }

    /// `persistentLabels` plus the engine's current relabel of this night (`EngineSnapshot.relabels[dayIndex]`): the labels the
    /// engine's windows read for the night now, the same set as `rows[dayIndex].effectiveLabels(relabel:)` on the engine's own row.
    public func persistentLabels(relabel: ContextLabel?) -> Set<ContextLabel> {
        var result = persistentLabels
        if let relabel {
            result.insert(relabel)
        }
        return result
    }
}
