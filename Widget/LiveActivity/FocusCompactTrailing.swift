import SceneRendering
import SwiftUI
import WidgetCore

/// 灵动岛紧凑态右侧：进行中是计时圆环（运动会话换成未来天气符号，没有就空着）；收尾是一个对勾。无数字。
struct FocusCompactTrailing: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        if presentation.ending != nil {
            Image(systemName: "checkmark")
                .accessibilityLabel(WidgetCopy.focusEnded.text(WidgetLanguage.current))
        } else if let timer = presentation.timer {
            FocusTimerBar(timer: timer, compact: true)
                .frame(width: 22, height: 22)
        } else if let weather = presentation.upcomingWeather {
            Image(systemName: SceneSymbols.weather(weather.weather))
                .symbolRenderingMode(.multicolor)
                .accessibilityLabel(SceneVocabulary.weatherWord(weather.weather, language: WidgetLanguage.current))
        }
    }
}
