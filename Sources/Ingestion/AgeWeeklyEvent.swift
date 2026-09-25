import AgeEngine
import Foundation
import SceneEngine

/// `kind == "ageWeekly"` 的 detail（阶段 3 计划「命名与版本」表）：一次周更的完整记录——估计、校准门的五个计数、
/// 体型平滑状态。周报与方法页按它回放「那一周为什么显示这个数」。
///
/// 阶段 7 Task 7 加 `vo2`（高温剔除的留痕与个体单样本 SD，裁定 R-P7-34）：可选，旧事件没有这个键解出 nil；nil 不编码。
public struct AgeWeeklyEvent: Sendable, Equatable, Codable {
    public let ageEngineVersion: String
    public let weekIndex: Int
    public let estimate: BaselineAgeEstimate
    public let gate: CalibrationGateInputs
    public let bodyShape: BodyShapeState
    public let vo2: AgeInputsBuilder.VO2Evidence?

    public init(
        ageEngineVersion: String, weekIndex: Int, estimate: BaselineAgeEstimate, gate: CalibrationGateInputs, bodyShape: BodyShapeState,
        vo2: AgeInputsBuilder.VO2Evidence? = nil
    ) {
        self.ageEngineVersion = ageEngineVersion
        self.weekIndex = weekIndex
        self.estimate = estimate
        self.gate = gate
        self.bodyShape = bodyShape
        self.vo2 = vo2
    }
}
