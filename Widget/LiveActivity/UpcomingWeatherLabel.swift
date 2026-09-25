import SceneRendering
import SwiftUI
import WidgetCore

/// 「几点转雨」：天气符号 + 钟点 + 转成的档（规格 10.3 预报窗、计划附录 B 第 5 条）。钟点不是度量，规格 10.6 的无数字原则不管它。
/// 词序按语言（阶段 5 copy-en）：中文「15:30 转雨」，英文「Rain at 3:30 PM」；钟点由系统按设备的区域设置排版。
struct UpcomingWeatherLabel: View {
    let weather: FocusActivityWeather

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: SceneSymbols.weather(weather.weather))
                .symbolRenderingMode(.multicolor)
            if FocusActivityWeather.timeLeads(language: WidgetLanguage.current) {
                Text(weather.at, style: .time)
                Text(weather.word(language: WidgetLanguage.current))
            } else {
                Text(weather.word(language: WidgetLanguage.current))
                Text(weather.at, style: .time)
            }
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}
