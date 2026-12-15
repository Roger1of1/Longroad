import Foundation
import SwiftUI
import WidgetKit

private struct LRSceneEntry: TimelineEntry {
    let date: Date
    let requestMotion: Bool
}

private struct LRSceneTimeline: TimelineProvider {
    let experimental: Bool

    func placeholder(in context: Context) -> LRSceneEntry {
        LRSceneEntry(date: .now, requestMotion: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (LRSceneEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LRSceneEntry>) -> Void) {
        let now = Date()
        guard experimental else {
            completion(Timeline(entries: [LRSceneEntry(date: now, requestMotion: false)], policy: .never))
            return
        }
        // Ask for a lightweight static first draw. The OS decides when a later entry appears.
        let day = (now.timeIntervalSince1970 / 86400).rounded(.down) * 86400
        let next = Date(timeIntervalSince1970: day + 86400)
        let start = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.up) + 2)
        var entries = [LRSceneEntry(date: now, requestMotion: false), LRSceneEntry(date: start, requestMotion: true)]
        for date in [next, next.addingTimeInterval(86400)] where date > start {
            entries.append(LRSceneEntry(date: date, requestMotion: true))
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(10800))))
    }
}

private struct LRSceneTile: View {
    let entry: LRSceneEntry
    let route: LRScenery
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var hasBackground
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        let medium = family == .systemMedium
        let color = mode == .fullColor && hasBackground && !dimmed
        Group {
            if color {
                LRSceneryActor(route: route, medium: medium, moving: entry.requestMotion && !reduced && redaction.isEmpty,
                               date: entry.date)
            } else {
                // Keep a static, legible silhouette when the system removes or tints the painting.
                VStack(spacing: 9) {
                    Image(systemName: "figure.walk").font(.system(size: 42)).widgetAccentable()
                    Text(verbatim: route.title).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: color ? route.title + "，一位向右走的旅人" : route.title))
        .containerBackground(for: .widget) {
            if mode == .fullColor && !dimmed {
                LRPlate(route: route, medium: medium)
            } else {
                Color.clear
            }
        }
    }
}

@MainActor
private func lrConfiguration(_ scene: LRScenery, control: Bool = false) -> some WidgetConfiguration {
    let kind = "com.longroad.driftlab." + (control ? "Still" : scene.rawValue)
    let title = (control ? "A · " : "B · ") + scene.title
    return StaticConfiguration(kind: kind, provider: LRSceneTimeline(experimental: !control)) { entry in
        LRSceneTile(entry: entry, route: scene)
    }
    .configurationDisplayName(Text(verbatim: title))
    .description(Text(verbatim: control ? "海湾静态对照" : "路面和草坡跟随脚步后移。全彩模式下的动效实验。"))
    .supportedFamilies([.systemSmall, .systemMedium])
    .contentMarginsDisabled()
}

struct LRStillCapeWidget: Widget {
    var body: some WidgetConfiguration { lrConfiguration(.cape, control: true) }
}
struct LRMovingCapeWidget: Widget {
    var body: some WidgetConfiguration { lrConfiguration(.cape) }
}
