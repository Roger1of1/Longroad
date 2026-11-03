import SwiftUI
import WidgetKit

/// Research test (2 November 2026): the watercolor figure's walk as transparent pictures over a backdrop drawn as an ordinary
/// image, with the exclusive lane scheme (`FigureOverlayAnimation`). The background is removable, so the widget can also be
/// tried in StandBy.
struct FigureOverlayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: FigureOverlayTile.widgetKind, provider: RunnerProvider()) { entry in
            FigureOverlayWidgetView(entry: entry)
        }
        .configurationDisplayName("Figure Overlay (test)")
        .description("Research test: a transparent figure loop over a separately drawn backdrop.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct FigureOverlayWidgetView: View {
    let entry: RunnerEntry

    var body: some View {
        GeometryReader { geometry in
            let side: CGFloat = min(geometry.size.width, geometry.size.height)
            ZStack(alignment: .topLeading) {
                Image("OverlayBackdrop")
                    .resizable()
                    .frame(width: side, height: side)
                FigureOverlayAnimation(referenceDate: RunnerTiming.referenceDate(for: entry.date),
                                       edge: side * FigureOverlayTile.edge)
                    .offset(x: side * FigureOverlayTile.x, y: side * FigureOverlayTile.y)
            }
            .frame(width: side, height: side, alignment: .topLeading)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .containerBackground(Color(red: 253.0 / 255, green: 252.0 / 255, blue: 248.0 / 255), for: .widget)
    }
}

#Preview(as: .systemSmall) {
    FigureOverlayWidget()
} timeline: {
    RunnerEntry(date: .now)
}
