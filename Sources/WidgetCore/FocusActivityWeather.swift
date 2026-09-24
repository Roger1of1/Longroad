import Foundation
import SceneEngine
import VitalsCore

/// Live Activity 上的一条未来天气转换（规格 10.3「预报窗 3 h」，计划附录 B 第 5 条「灵动岛画几点转雨」）。
public struct FocusActivityWeather: Sendable, Equatable {
    public let at: Date
    public let weather: Weather

    public init(at: Date, weather: Weather) {
        self.at = at
        self.weather = weather
    }

    /// 「转晴 / 转多云 / 转雨」/「Clearing at / Clouds at / Rain at」：与钟点一起读（「15:30 转雨」「Rain at 3:30 PM」）。
    /// 时刻是钟点、不是度量（规格 10.6「无数字原则」针对度量）。
    public func word(language: CopyLanguage) -> String {
        switch weather {
        case .clear: WidgetCopy.turnsClear.text(language)
        case .cloudy: WidgetCopy.turnsCloudy.text(language)
        case .rain: WidgetCopy.turnsRainy.text(language)
        }
    }

    /// 钟点在词前（中文「15:30 转雨」）还是词后（英文「Rain at 3:30 PM」）。
    public static func timeLeads(language: CopyLanguage) -> Bool {
        language == .zhHans
    }
}
