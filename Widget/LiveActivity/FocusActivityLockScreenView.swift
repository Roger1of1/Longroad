import SwiftUI
import WidgetCore

/// 锁屏上的专注 Live Activity：姿态快照 + 一行说明（进行中是姿态，收尾是成本句）+ 未来天气 + 进度或自评按钮。
struct FocusActivityLockScreenView: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            FocusFigureGlyph(presentation: presentation)
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(presentation.caption(language: WidgetLanguage.current))
                        .font(.headline)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    if let weather = presentation.upcomingWeather, presentation.ending == nil {
                        UpcomingWeatherLabel(weather: weather)
                    }
                }
                FocusActivityDetail(presentation: presentation)
            }
        }
        .padding(14)
    }
}
