import SwiftUI
import WidgetKit

struct RunnerWidgetView: View {
    let entry: RunnerEntry

    var body: some View {
        // GeometryReader is used here to size the font's square glyph to the widget.
        GeometryReader { geometry in
            RunnerAnimation(referenceDate: RunnerTiming.referenceDate(for: entry.date),
                            edge: min(geometry.size.width, geometry.size.height))
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .containerBackground(Color(red: 253.0 / 255, green: 252.0 / 255, blue: 248.0 / 255), for: .widget)
    }
}
