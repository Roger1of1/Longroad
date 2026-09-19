import SwiftUI
import WidgetKit

/// 占位组件：一行文字，证明 extension 能装机、能被系统加载。Task 14 换成山坡场景。
struct DualVitalsWidget: Widget {
    static let kind = "com.thinkspace.dualvitals.widget.scene"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: PlaceholderProvider()) { entry in
            PlaceholderWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("DualVitals")
        .description("山坡小人。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// 占位时间线条目（伴生类型）。
struct PlaceholderEntry: TimelineEntry {
    let date: Date
}

/// 占位 provider：一条条目、不再刷新。Task 14 换成读 `SceneSnapshot` 的 timeline provider。
struct PlaceholderProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaceholderEntry {
        PlaceholderEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (PlaceholderEntry) -> Void) {
        completion(PlaceholderEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaceholderEntry>) -> Void) {
        completion(Timeline(entries: [PlaceholderEntry(date: .now)], policy: .never))
    }
}

/// 占位视图（伴生类型）。
struct PlaceholderWidgetView: View {
    let entry: PlaceholderEntry

    var body: some View {
        Text("DualVitals")
            .font(.headline)
    }
}
