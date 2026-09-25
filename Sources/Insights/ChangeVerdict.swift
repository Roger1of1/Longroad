import Foundation

/// 变化的判定：走高、走低、变化不够判断、数据不够。
public enum ChangeVerdict: String, Sendable, Codable, CaseIterable {
    case higher
    case lower
    case notEnoughChangeToCall
    case insufficientData
}
