import Foundation

/// 存储单位（R-P7-39：SI 与规格单位；显示单位制由 UI 用 `Measurement` 转，数据层不转）。rawValue 是契约。
public enum MetricUnit: String, Sendable, Codable, CaseIterable {
    case milliseconds
    case beatsPerMinute
    case breathsPerMinute
    case degreesCelsiusDelta
    case percent
    case hours
    case sriPoints
    case minuteOfDay
    case steps
    case stepEquivalents
    case mlPerKgPerMin
    case metersPerSecond
    case years
}
