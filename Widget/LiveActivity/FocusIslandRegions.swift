import SwiftUI
import WidgetCore

// 灵动岛展开态的四区（样稿 focus-and-feeling p10 `.di.expanded`）：与锁屏那一条同样四部分——左上姿势小人、中间标签与那一句、
// 右上下一次天色转变、底下进度条或评分的脸（底区直接用 `FocusActivityDetail`）。岛永远是黑底，墨在这里变成粉笔色（样稿
// 「On the island the ink turns to paper on black」）：各区经 `focusIslandEnvironment()` 按深色外观取令牌。

extension View {
    /// 灵动岛的一区：文案语言与 `\.locale`（`DynamicIsland` 不是视图，环境只能逐区注入），再按深色外观取 Field Notebook 的令牌——
    /// 墨是粉笔色 #E7E6DF、次一档是 #B5B0A4（the night ink-2 warmed for the pad, D-UI-15 v3），评分的脸外的铅笔圈是夜里的钢笔蓝；
    /// 系统的进度条与圆环也按深色画底槽。
    /// 字号封顶 xLarge（`FocusActivityMetrics.dynamicTypeLimit`，与锁屏同一档）：展开态的高度也由系统封顶 160 pt，底区是固定高的评分的脸行。
    func focusIslandEnvironment() -> some View {
        widgetLanguageEnvironment()
            .environment(\.colorScheme, .dark)
            .dynamicTypeSize(...FocusActivityMetrics.dynamicTypeLimit)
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
/// 底区放评分的脸时（收尾等自评、走动段的分段自评，`showsRatingFigures`）不写标签那一行，把高度让给那一句与脸行：
/// 左上的姿势小人已经说了是站着还是在走，那一句也说了此刻是什么。
struct FocusIslandCaption: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        VStack(spacing: 3) {
            if !presentation.showsRatingFigures {
                Text(presentation.label(language: WidgetLanguage.current))
                    .notebookText(.liveActivityCaption)
                    .lineLimit(1)
            }
            if let say = presentation.say(language: WidgetLanguage.current) {
                Text(say)
                    .notebookFont(NotebookFont.button)
                    .foregroundStyle(NotebookColor.ink.color)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    // 结束句未到、等自评时这一句就是评分的脸那一组的组名：读屏只在组上读一次。
                    .accessibilityHidden(presentation.sayRepeatsRatingQuestion)
                    // Not `privacySensitive`: no sentence here is health data any more (`FocusActivityPresentation.say`).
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
