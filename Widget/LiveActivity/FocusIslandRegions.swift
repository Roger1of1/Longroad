import SwiftUI
import WidgetCore

// 灵动岛展开态的四区（样稿 focus-and-feeling p10 `.di.expanded`）：与锁屏那一条同样四部分——左上姿势小人、中间标签与那一句、
// 右上下一次天色转变、底下进度条或评分小人（底区直接用 `FocusActivityDetail`）。岛永远是黑底，墨在这里变成粉笔色（样稿
// 「On the island the ink turns to paper on black」）：各区经 `focusIslandEnvironment()` 按深色外观取令牌。

extension View {
    /// 灵动岛的一区：文案语言与 `\.locale`（`DynamicIsland` 不是视图，环境只能逐区注入），再按深色外观取 Field Notebook 的令牌——
    /// 墨是粉笔色 #E7E6DF、次一档是 #A9AEB8，评分小人外的铅笔圈是夜里的钢笔蓝；系统的进度条与圆环也按深色画底槽。
    func focusIslandEnvironment() -> some View {
        widgetLanguageEnvironment()
            .environment(\.colorScheme, .dark)
    }
}

/// 展开态左上的姿势小人（样稿 `.xf`，40×51）。
struct FocusIslandFigure: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        FocusPoseMark(presentation: presentation)
            .frame(width: FocusActivityMetrics.islandFigureWidth, height: FocusActivityMetrics.islandFigureHeight)
    }
}

/// 展开态中间：小型大写的标签与那一句（样稿 `.xc`：标签 12、那一句 17）。那一句最多两行，放不下缩到 0.8（岛的高度由系统封顶）。
struct FocusIslandCaption: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        VStack(spacing: 3) {
            Text(presentation.label(language: WidgetLanguage.current))
                .notebookText(.sectionCaption)
                .lineLimit(1)
            if let say = presentation.say(language: WidgetLanguage.current) {
                Text(say)
                    .font(NotebookFont.button)
                    .foregroundStyle(NotebookColor.ink.color)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// 展开态右上：下一次天色转变，靠右竖排（样稿 `.xw`）；收尾或没有转变时空着。
struct FocusIslandWeather: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        if let weather = presentation.upcomingWeather, presentation.ending == nil {
            UpcomingWeatherLabel(weather: weather, arrangement: .stacked)
        }
    }
}
