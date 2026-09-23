import Foundation
import SceneEngine

/// Live Activity 上的一条未来天气转换（规格 10.3「预报窗 3 h」，计划附录 B 第 5 条「灵动岛画几点转雨」）。
public struct FocusActivityWeather: Sendable, Equatable {
    public let at: Date
    public let weather: Weather

    public init(at: Date, weather: Weather) {
        self.at = at
        self.weather = weather
    }

    /// 「转晴 / 转多云 / 转雨」：跟在时刻后面读（「15:30 转雨」）。时刻是钟点、不是度量（规格 10.6「无数字原则」针对度量）。
    public var word: String {
        switch weather {
        case .clear: "转晴"
        case .cloudy: "转多云"
        case .rain: "转雨"
        }
    }
}
