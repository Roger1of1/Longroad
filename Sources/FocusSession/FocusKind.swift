import Foundation

/// 两种专注会话（规格 10.5）：读书 = 「岩台加走动」，运动 = 只起计时、由活动识别自动收尾。
public enum FocusKind: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case reading
    case exercise

    /// 兜底时长：读书 3 h、运动 4 h（规格 10.5）。
    public var timeout: TimeInterval {
        switch self {
        case .reading: FocusConstants.readingTimeout
        case .exercise: FocusConstants.exerciseTimeout
        }
    }
}
