import SceneRendering
import SwiftUI
import WidgetCore

/// 灵动岛紧凑态右侧（样稿 focus-and-feeling「Dynamic Island, at size」）：左边永远是此刻姿势的小人，只有右边在变——
/// 读段、走动段是系统计时的圆环、随时间填满；运动会话没有计时，换成下一次天色转变的记号（没有就空着）；收尾是一个勾（直到评分或
/// 15 分钟后撤下）。记号是笔记本的记号、不是多色符号，颜色是墨（按深色外观取，黑底上是粉笔色）。无数字。
struct FocusCompactTrailing: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        if presentation.ending != nil {
            MarkImage(.check)
                .foregroundStyle(NotebookColor.ink.color)
                .frame(width: FocusActivityMetrics.compactTrailing, height: FocusActivityMetrics.compactTrailing)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(WidgetCopy.focusEnded.text(WidgetLanguage.current))
        } else if let timer = presentation.timer, let label = presentation.progressLabel(language: WidgetLanguage.current) {
            FocusTimerBar(timer: timer, label: label, compact: true)
                .frame(width: FocusActivityMetrics.compactTrailing, height: FocusActivityMetrics.compactTrailing)
        } else if let weather = presentation.upcomingWeather {
            MarkImage(UpcomingWeatherLabel.mark(for: weather.weather))
                .foregroundStyle(NotebookColor.ink.color)
                .frame(width: FocusActivityMetrics.compactTrailing, height: FocusActivityMetrics.compactTrailing)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(SceneVocabulary.weatherWord(weather.weather, language: WidgetLanguage.current))
        }
    }
}
