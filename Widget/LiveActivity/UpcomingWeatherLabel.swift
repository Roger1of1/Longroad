import SceneEngine
import SwiftUI
import WidgetCore

/// 下一次天色转变：天气记号 + 词 + 钟点（规格 10.3 预报窗、计划附录 B 第 5 条；样稿 focus-and-feeling p9 `.la-top .wx`、p10 `.xw`）。
/// 钟点不是度量，规格 10.6 的无数字原则不管它；它是印上去的数据，用 Reddit Mono。记号是笔记本的天气记号（不是多色的 SF Symbols），
/// 颜色是墨；词是次一档的墨。词序按语言（阶段 5 copy-en）：中文「15:30 转雨」，英文「Rain at 3:30 PM」；钟点由系统按设备的区域设置排版。
///
/// - `inline`：锁屏那一条的右上，记号 18、词 13.5、钟点 12，一行；放不下缩到 0.8，不截断。
/// - `stacked`：灵动岛展开态的右上，记号 24、词 12.5、钟点 13，靠右竖排。
struct UpcomingWeatherLabel: View {
    enum Arrangement {
        case inline
        case stacked
    }

    let weather: FocusActivityWeather
    let arrangement: Arrangement

    var body: some View {
        switch arrangement {
        case .inline:
            inline
        case .stacked:
            stacked
        }
    }

    private var timeLeads: Bool {
        FocusActivityWeather.timeLeads(language: WidgetLanguage.current)
    }

    private var inline: some View {
        HStack(alignment: .center, spacing: 4) {
            weatherMark
                .frame(width: 18, height: 18)
            if timeLeads {
                time(NotebookFont.fact)
                word(NotebookFont.fine)
            } else {
                word(NotebookFont.fine)
                time(NotebookFont.fact)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }

    private var stacked: some View {
        VStack(alignment: .trailing, spacing: 3) {
            weatherMark
                .frame(width: 24, height: 24)
            if timeLeads {
                time(NotebookFont.listNumber)
                word(NotebookFont.caption)
            } else {
                word(NotebookFont.caption)
                time(NotebookFont.listNumber)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var weatherMark: some View {
        MarkImage(Self.mark(for: weather.weather))
            .foregroundStyle(NotebookColor.ink.color)
    }

    /// The word in `font`, which follows Bold Text (`notebookFont`) where its face has a heavier sibling.
    private func word(_ font: @autoclosure @escaping () -> Font) -> some View {
        Text(weather.word(language: WidgetLanguage.current))
            .notebookFont(font())
            .foregroundStyle(NotebookColor.ink2.color)
    }

    /// The time in `font`, which follows Bold Text (`notebookFont`) where its face has a heavier sibling.
    private func time(_ font: @autoclosure @escaping () -> Font) -> some View {
        Text(weather.at, style: .time)
            .notebookFont(font())
            .foregroundStyle(NotebookColor.ink.color)
    }

    /// 天气档 → 笔记本的天气记号（与首页天气那一条同一套：晴、多云、雨）。
    static func mark(for weather: Weather) -> NotebookMark {
        switch weather {
        case .clear: .weatherClear
        case .cloudy: .weatherCloudy
        case .rain: .weatherRain
        }
    }
}
