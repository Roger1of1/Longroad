import AgeEngine
import Foundation
import SceneEngine

/// `kind == "ageWeekly"` 的 detail（阶段 3 计划「命名与版本」表）：一次周更的完整记录——估计、校准门的五个计数、
/// 体型平滑状态。周报与方法页按它回放「那一周为什么显示这个数」。
public struct AgeWeeklyEvent: Sendable, Equatable, Codable {
    public let ageEngineVersion: String
    public let weekIndex: Int
    public let estimate: BaselineAgeEstimate
    public let gate: CalibrationGateInputs
    public let bodyShape: BodyShapeState

    public init(ageEngineVersion: String, weekIndex: Int, estimate: BaselineAgeEstimate, gate: CalibrationGateInputs, bodyShape: BodyShapeState) {
        self.ageEngineVersion = ageEngineVersion
        self.weekIndex = weekIndex
        self.estimate = estimate
        self.gate = gate
        self.bodyShape = bodyShape
    }
}
