import Foundation
import VitalsCore

/// 月经周期在引擎里的全部可换部件（阶段 7 Task 12）：相位规则（决定 Fourier 形式与引擎读哪一份周期输入）与黄体期效应的扣法。
/// `EngineRunner.replay` / `advance` 的 `menstrual:` 缺省 `.production`；别的值只给回放实验室的预注册网格（V 表）与测试。
/// 同一条快照逐日推进时必须始终传同一个值（增量 = 全量只在同一设置下成立，与 `AcuteTuning`、`levelFreezeCapDays` 同一约定）。
///
/// 计划把 `menstrual` 写成 `AcuteTuning` 的一个字段（第 4.7 节草图）；T10 / T11 与本任务在两条车道上并行，放成独立的一个值免得两边互相改同一个
/// 类型，合入后语义相同（裁定 R-P7-M7）。
public struct MenstrualTuning: Sendable, Hashable {

    public enum PhaseRule: String, Sendable, Hashable, CaseIterable {
        /// ModelEngine 2.12.0：`MenstrualAnchor`（最近一次开始按档案周期长取模、周期后半为黄体）、旋转 Fourier。引擎读 `snapshot.anchor`。
        case legacyModulo
        /// 阶段 7 Task 12：`CycleModel`（从预测下次往回数、超期变未知、门控）、锚定的回归 Fourier。引擎读 `snapshot.cycleModel`。
        case anchoredCycle
    }

    public let phaseRule: PhaseRule
    public let handling: MenstrualHandling

    public init(phaseRule: PhaseRule, handling: MenstrualHandling) {
        self.phaseRule = phaseRule
        self.handling = handling
    }

    /// ModelEngine 2.12.0 的月经处理（T12 之前）：旧相位、旋转 Fourier、分层窗 + LUTEAL 入 R0。
    public static let legacy = MenstrualTuning(phaseRule: .legacyModulo, handling: .stratifiedR0)

    /// 唯一的生产值（见 `docs/replay-results.md` 本任务一节与裁定 R-P7-M*）。
    public static let production = legacy

    /// Fourier 块的形式随相位规则走：旧相位配旋转块，锚定相位配回归块。
    public var fourierForm: FourierForm {
        switch phaseRule {
        case .legacyModulo: .rotation
        case .anchoredCycle: .anchoredRegression
        }
    }
}
