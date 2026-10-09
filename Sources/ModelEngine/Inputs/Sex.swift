import Foundation

/// 生理性别。只用于先验表查询（规格 5.6 Natarajan 表按性别分列）与月经周期项开关（规格 5.1、R-5-3）。
/// 不是自我认同；UI 采集与文案见规格 10.6 首次启动。
public enum Sex: String, Sendable, Equatable, Codable, CaseIterable {
    case female
    case male
}
