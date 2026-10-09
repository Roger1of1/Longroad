import Foundation

/// 一个数来自哪台设备（R-P7-39：每个点带来源设备与设备代次）。rawValue 是契约（编码与测试钉住，不许重排）。
public enum SourceDevice: String, Sendable, Codable, CaseIterable {
    case whoop
    case appleWatch
    case iPhone
    case userLogged
    case derived
}
