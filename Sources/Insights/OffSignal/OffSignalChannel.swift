import Foundation

/// 超出典型范围的通道（R-P7-28）。rawValue 是契约；`daytimeHeartRateUp` 留给白天零步心率——T13 没采纳确认（回放第 33 节），第一版不出。
public enum OffSignalChannel: String, Sendable, Codable, CaseIterable {
    case restingHeartRateUp
    case respiratoryRateUp
    case skinTemperatureUp
    case hrvDown
    case daytimeHeartRateUp
}
