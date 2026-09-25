import Foundation

/// 个人带的种类（第 4.3 节表的「个人带」列）。rawValue 是契约。
public enum BandKind: String, Sendable, Codable, CaseIterable {
    case swc28
    case laggedTypicalRange
    case personalNeed
    case rollingMedian8Weeks
    case rollingMedianIQR28
    case circularMedian28
    case onParBand
    case none
}
