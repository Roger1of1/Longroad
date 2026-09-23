import Foundation

/// Live Activity 携带的一条未来天气转换（规格 10.3「预报窗 3 h」的用途，计划附录 B 第 5 条「携带未来 3 h 内的转换条目」）：
/// 时刻 + 转成的档位，灵动岛据此画「几点转雨」——只有时刻画不出。
/// `weather` 是 `SceneEngine.Weather.rawValue`（本包不 import SceneEngine，与 `LiveActivityContent.posture` 同一做法）。
public struct UpcomingWeather: Sendable, Equatable, Codable, Hashable {
    public let at: Date
    public let weather: String

    public init(at: Date, weather: String) {
        self.at = at
        self.weather = weather
    }
}
