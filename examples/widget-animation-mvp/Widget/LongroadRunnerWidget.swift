import SwiftUI
import WidgetKit

@main
struct LongroadRunnerWidgets: WidgetBundle {
    var body: some Widget {
        LongroadRunnerWidget()
        FigureOverlayWidget()
    }
}

struct LongroadRunnerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: RunnerTiming.widgetKind, provider: RunnerProvider()) { entry in
            RunnerWidgetView(entry: entry)
        }
        .configurationDisplayName("Running Person")
        .description("A hand-drawn runner. Experimental timer-font animation targeting 30 FPS.")
        .supportedFamilies([.systemSmall, .systemLarge])
        .contentMarginsDisabled()
        .containerBackgroundRemovable(false)
    }
}

#Preview(as: .systemSmall) {
    LongroadRunnerWidget()
} timeline: {
    RunnerEntry(date: .now)
}
