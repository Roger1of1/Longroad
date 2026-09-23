import SceneRendering
import SwiftUI
import WidgetCore

/// 「几点转雨」：天气符号 + 钟点 + 转成的档（规格 10.3 预报窗、计划附录 B 第 5 条）。钟点不是度量，规格 10.6 的无数字原则不管它。
struct UpcomingWeatherLabel: View {
    let weather: FocusActivityWeather

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: SceneSymbols.weather(weather.weather))
                .symbolRenderingMode(.multicolor)
            Text(weather.at, style: .time)
            Text(weather.word)
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}
