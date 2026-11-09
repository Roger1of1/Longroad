import Foundation

/// `RobustBaseline.assess` 的刻度参数（阶段 7 Task 10）：z 的分母从哪来、逐通道下限、干净窗要排除的急性激活夜、要一并算的辅助通道。
/// 由 `AcuteTuning.baselineScale(profile:acuteActiveDays:)` 构造；`.mad15` 是 2.11.0 的行为（`assess` 走原路径，逐位不变）。
public struct BaselineScale: Sendable, Equatable {
    public let source: AcuteTuning.ScaleSource
    /// 逐通道的 z 分母绝对下限（已按档案解析；女性皮温的 0.3 °C 仍在 `BaselineOptions.skinTempScaleFloor`）。
    public let floors: [AcuteChannel: Double]
    /// 「急性激活」的行下标（黄夜、未撤销红夜及其后 6 夜）：Qn 干净窗不收。只在 `source` 为 `.qnClean` 时读。
    public let acuteActiveDays: Set<Int>
    /// 要一并算的辅助通道（`BaselineAssessment.auxiliaryZ` / `auxiliaryMedian`）。
    public let auxiliary: Set<AuxiliaryChannel>
    /// The Apple acute-gap candidates' C5 (Stage A, lab only): when the standard window t−21…t−7 holds fewer than 10 valid nights,
    /// every channel uses rows t−s…t−7 (s = this, 35), with the same median, MAD, floors and per-channel minimum. nil = off (production).
    public let fallbackWindowStart: Int?

    public init(
        source: AcuteTuning.ScaleSource, floors: [AcuteChannel: Double] = [:], acuteActiveDays: Set<Int> = [],
        auxiliary: Set<AuxiliaryChannel> = [], fallbackWindowStart: Int? = nil
    ) {
        self.source = source
        self.floors = floors
        self.acuteActiveDays = acuteActiveDays
        self.auxiliary = auxiliary
        self.fallbackWindowStart = fallbackWindowStart
    }

    /// 2.11.0：15 夜 MAD、无下限、无辅助通道。
    public static let mad15 = BaselineScale(source: .mad15)

    /// 是否就是 2.11.0 的行为（`assess` 走原路径）。Never true in production since ModelEngine 2.14.0: `AcuteTuning.production`
    /// (= `a3Adopted`) sets three floors, so production takes the general path. Only `AcuteTuning.legacy` and the lab's Task 10
    /// cells without floors take this one (hence the name, engines review E13).
    var isTask10Legacy: Bool {
        source == .mad15 && floors.isEmpty && auxiliary.isEmpty && fallbackWindowStart == nil
    }
}
