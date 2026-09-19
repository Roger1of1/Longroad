import Foundation

/// 三档天气（规格 10.3）：晴 = 好窗口，适合开始一段专注；多云 = 低谷快来了；雨 = 正在低谷里，去走走。
/// `allCases` 按阻力从低到高排列，时刻表里的相邻转换只在相邻档之间发生（`WeatherForecaster`）。
public enum Weather: String, Sendable, Codable, CaseIterable {
    case clear
    case cloudy
    case rain

    /// 在 `allCases` 里的序号（晴 0、多云 1、雨 2），供相邻性断言与排序。
    public var rank: Int {
        switch self {
        case .clear: 0
        case .cloudy: 1
        case .rain: 2
        }
    }
}
