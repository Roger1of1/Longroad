import SwiftUI
import WidgetCore

/// 锁屏上的专注 Live Activity：姿态快照 + 一行说明（进行中是姿态，收尾是成本句）+ 未来天气 + 进度（走动段另有分段自评按钮）
/// 或收尾的自评按钮。
struct FocusActivityLockScreenView: View {
    let presentation: FocusActivityPresentation
    /// `context.attributes.sessionID`：分段自评按钮带上它（`RateSegmentIntent`）。
    let sessionID: UUID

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
                FocusActivityDetail(presentation: presentation, sessionID: sessionID)
            }
        }
        .padding(14)
    }
}
