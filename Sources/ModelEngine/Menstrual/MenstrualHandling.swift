import Foundation
import VitalsCore

/// 黄体期效应在急性层怎么扣（阶段 7 Task 12，裁定 R-P7-19；计划第 4.7 节契约）。四种都作用在打了 LUTEAL 的夜上：
/// - `stratifiedR0`（现行，ModelEngine 2.1.0 起）：黄体夜改用同相位分层窗（≥ 10 夜，否则标准窗），LUTEAL 在 R0 集合里（确认层阈值 ×1.5、
///   当夜不单独触发、校准残差剔除）。
/// - `stratifiedNoR0`：分层窗，LUTEAL 移出 R0。
/// - `offsetNoR0`：不分层；黄体夜的当夜值与窗里黄体夜的值都先扣个人相位偏移（`PhaseOffsets`），位置与刻度都在扣后的值上算；LUTEAL 移出 R0。
/// - `offsetR0`：扣偏移，LUTEAL 仍在 R0。
/// 取哪一种由 V 表的预注册选择决定（计划 Task 12）；翻转成本 = `MenstrualTuning.production` 一处。
public enum MenstrualHandling: String, Sendable, Hashable, CaseIterable {
    case stratifiedR0
    case stratifiedNoR0
    case offsetNoR0
    case offsetR0

    /// 黄体夜用同相位分层窗。
    public var stratifies: Bool {
        self == .stratifiedR0 || self == .stratifiedNoR0
    }

    /// 黄体夜先扣相位偏移。
    public var subtractsOffsets: Bool {
        self == .offsetNoR0 || self == .offsetR0
    }

    /// LUTEAL 留在 R0 集合里。
    public var lutealInR0: Bool {
        self == .stratifiedR0 || self == .offsetR0
    }

    /// 这种处理下 R0 看的标签（`EngineParameters.AcuteRules.contextLabels`，LUTEAL 视处理去留）。
    public var r0Labels: Set<ContextLabel> {
        lutealInR0 ? EngineParameters.AcuteRules.contextLabels : EngineParameters.AcuteRules.contextLabels.subtracting([.luteal])
    }

    /// 校准残差剔除的标签：R0 集合 ∪ EXOGENOUS ∪ TRANSIENT_IMMUNE ∪ FEELING_UNWELL（`EngineParameters.Runner.calibrationExcludedLabels` 的同一派生）。
    public var calibrationExcludedLabels: Set<ContextLabel> {
        r0Labels.union([.exogenous, .transientImmune, .feelingUnwell])
    }
}
