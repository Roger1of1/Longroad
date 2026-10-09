import Foundation

/// 第 t 天的滞后稳健基线评估结果（规格 7.1）。纯值，不持久化。
///
/// 三个字典的键集合满足 `z.keys ⊆ median.keys == mad.keys`：
/// - 通道进 `median` / `mad`：窗内有效值 ≥ `EngineParameters.Baseline.minimumValidNights`（10）且 MAD > 0（基线已建立）。
/// - 通道进 `z`：基线已建立且第 t 行该通道观测非 nil。
///
/// 皮温的 `median` 已加回 t 时刻的 60 日趋势，与原始 skinTemp 同单位。
/// 因此对四个通道统一成立：`z = (x_t − median) / (1.4826 × mad)`，x_t 为原始观测。
public struct BaselineAssessment: Sendable, Equatable {
    /// 各通道的稳健 z 值。缺基线或缺当夜观测的通道不在字典里。
    public let z: [AcuteChannel: Double]
    /// 各通道的窗口中位数（皮温为趋势校正后的原始单位值）。
    public let median: [AcuteChannel: Double]
    /// 各通道的窗口 MAD（未乘 1.4826）。
    public let mad: [AcuteChannel: Double]
    /// 窗内可用夜数（行级）：isScored 且有效标签不含 `excludedLabels` 的行数，与各通道观测是否为 nil 无关。
    public let validNights: Int
    /// 辅助通道（阶段 7 Task 10，`AuxiliaryChannel`）的滞后基线 z 与中位：同一窗、同一刻度来源，只在 `BaselineScale.auxiliary`
    /// 要了时才有。键集合关系与四通道相同（z 的键 ⊆ 中位的键）。只进判据（R1 的 z 基「睡眠变差」），不做检测。
    public let auxiliaryZ: [AuxiliaryChannel: Double]
    public let auxiliaryMedian: [AuxiliaryChannel: Double]
    /// 当夜 z 的分母取自 Qn 干净窗的通道（其余有 z 的通道是 15 夜 MAD）；`BaselineScale.mad15` 时恒空。诊断用（lr-inspect 第 9 节）。
    public let qnChannels: Set<AcuteChannel>
    /// 当夜 z 的分母由绝对下限决定的通道（下限 > 刻度）；诊断用（校准清单第 52 条「下限生效的夜占比」）。
    public let floorBoundChannels: Set<AcuteChannel>

    /// 公开 memberwise 初始化器：自动生成的是 internal，Task 8/14 的测试夹具在别的文件里构造
    /// `BaselineAssessment` 必须要 public（起草期契约修订第 2 条）。阶段 7 Task 10 的四个字段缺省为空。
    public init(
        z: [AcuteChannel: Double],
        median: [AcuteChannel: Double],
        mad: [AcuteChannel: Double],
        validNights: Int,
        auxiliaryZ: [AuxiliaryChannel: Double] = [:],
        auxiliaryMedian: [AuxiliaryChannel: Double] = [:],
        qnChannels: Set<AcuteChannel> = [],
        floorBoundChannels: Set<AcuteChannel> = []
    ) {
        self.z = z
        self.median = median
        self.mad = mad
        self.validNights = validNights
        self.auxiliaryZ = auxiliaryZ
        self.auxiliaryMedian = auxiliaryMedian
        self.qnChannels = qnChannels
        self.floorBoundChannels = floorBoundChannels
    }

    /// 规格 7.1：个人典型范围 = 中位数 ± 2 × MAD（近似 Alavi 2022 的 +3 bpm）。
    ///
    /// `minimumHalfWidth` 是半宽下限，取 `max(2 × MAD, minimumHalfWidth)`。规格 7.1「女性用户」要求皮温通道
    /// 放宽到 ±0.3 °C，调用方按 `UserProfile.sex` 传 `EngineParameters.Baseline.femaleSkinTempMinimumHalfWidth`；
    /// 其他情况传默认 0。皮温的范围与原始 skinTemp 同单位，可直接用 `contains(row.skinTemp)` 判是否在带内。
    /// 与 Task 8 的 `inBandZ = 2 / 1.4826` 同一尺度：|z| < inBandZ ⟺ x 在不放宽的典型范围内。
    ///
    /// 现状（第二波优化核对）：引擎内没有生产调用方。R3 按 R-8-1 用 z 尺度的 `inBandZ` 判回带，不读这个方法；
    /// 规格 307 行「女性用户皮温放宽 ±0.3 °C」已由阶段 3 Task 2 落在 z 的分母上（`BaselineOptions.skinTempScaleFloor`），
    /// 不再经 `minimumHalfWidth`。本方法与 `Baseline.femaleSkinTempMinimumHalfWidth` 按计划 Task 7 接口表保留；
    /// 数据产品的典型范围另由 `Insights.BandCalculator` 算，不经这里。
    ///
    /// 通道无基线时返回 nil。
    public func typicalRange(for channel: AcuteChannel, minimumHalfWidth: Double = 0) -> ClosedRange<Double>? {
        guard let center = median[channel], let scale = mad[channel] else { return nil }
        let halfWidth = max(EngineParameters.Baseline.typicalRangeMADMultiplier * scale, minimumHalfWidth)
        return (center - halfWidth)...(center + halfWidth)
    }
}
