import Foundation

/// 纵轴刻度（HRV 对数；入睡钟面 24 h 环形；其余线性）。
public enum AxisScale: String, Sendable, Codable, CaseIterable {
    case linear
    case logarithmic
    case circular24h
}
