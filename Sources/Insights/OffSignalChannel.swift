import Foundation

/// 超出典型范围的通道（R-P7-28；白天零步心率在 T13 达标才进来）。rawValue 是契约。
public enum OffSignalChannel: String, Sendable, Codable, CaseIterable {
    case restingHeartRateUp
    case respiratoryRateUp
    case skinTemperatureUp
    case hrvDown
    case daytimeHeartRateUp
}
