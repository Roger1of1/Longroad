import Foundation

/// 天气时刻表里的一个转换点：从 `at` 起天气为 `weather`（规格 10.3「时刻表」；组件 timeline 条目与 Live Activity 内容状态消费）。
public struct WeatherTransition: Sendable, Equatable, Codable {
    public let at: Date
    public let weather: Weather

    public init(at: Date, weather: Weather) {
        self.at = at
        self.weather = weather
    }
}
