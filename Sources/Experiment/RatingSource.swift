import Foundation

/// 单元自评的来源（规格 9.2 近端主结局「下一读段结束时的自评」）。
public enum RatingSource: String, Sendable, Codable, CaseIterable {
    /// 会话结束时的一次点击自评，经 `RatingAttribution` 归到结束所在（或刚结束）的读段。
    case sessionEnd
    /// 读段结束、起身时的分段自评（UI 以后接 `ExperimentUnitService.segmentRated`）。
    case segmentPrompt
}
