#if LONGROAD_FREE
import Foundation
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// The drawn-figure widget, a prototype (D-UI-21, 16 November 2026: AI-made frames are allowed for the figure; WidgetCore's
/// `DrawnFigureDrawing`). Compiled and registered only in the Internal and Beta builds (`LONGROAD_FREE`, `LongroadWidgetBundle`):
/// project.yml leaves its drawings out of the Release and Debug bundles, and tools/check-release-harness.sh looks for its kind in
/// Release.
///
/// The Hillside Walker's picture (`SceneWidget`: the same provider, entries and views), on the Home Screen only, with the figure
/// drawn as one of four stills instead of the rig's figure (SceneRendering's `sceneDrawnFigure`): a widget cannot animate, so the
/// still is chosen by the entry's posture, energy band and `recovering`. The drawn child is shown whatever the day's body is
/// (the grown-up, the older man): only the child is drawn so far. A drawing that cannot be read leaves the rig's figure.
struct DrawnFigureWidget: Widget {
    static let kind = "com.longroad.app.widget.drawn-prototype"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SceneTimelineProvider()) { entry in
            DrawnFigureEntryView(entry: entry)
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName(WidgetCopy.drawnPrototypeName.text(WidgetLanguage.current))
        .description(WidgetCopy.drawnPrototypeDescription.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// The scene widget's view for the entry, with the entry's drawn still in the environment.
struct DrawnFigureEntryView: View {
    let entry: SceneEntry

    var body: some View {
        let drawn: SceneDrawnFigure? = DrawnFigureArt.figure(for: entry.content.parameters)
        SceneEntryView(entry: entry)
            .environment(\.sceneDrawnFigure, drawn)
    }
}

/// The drawings in the widget's bundle (`drawn-figure.json` and its PNGs, from `Widget/DrawnFigure/`): the table read once, each
/// drawing read when first asked for and kept for the process's life (four pictures of about 0.5 MB each once decoded, well
/// inside a widget's memory budget).
@MainActor
enum DrawnFigureArt {
    private static let manifest: DrawnFigureManifest? = {
        guard let url = Bundle.main.url(forResource: "drawn-figure", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? DrawnFigureManifest.decode(data)
    }()

    private static var loaded: [DrawnFigureDrawing: SceneDrawnFigure] = [:]

    /// The drawn still for `parameters` (WidgetCore's `DrawnFigureDrawing`), or nil when its drawing cannot be read.
    static func figure(for parameters: SceneParameters) -> SceneDrawnFigure? {
        let drawing = DrawnFigureDrawing(parameters: parameters)
        if let known = loaded[drawing] { return known }
        guard let entry = manifest?.entry(drawing), let origin = entry.origin,
              let url = Bundle.main.url(forResource: entry.resource.name, withExtension: entry.resource.extension)
        else { return nil }
        let originPixel = CGPoint(x: origin.x, y: origin.y)
        guard let figure = SceneDrawnFigure.load(contentsOf: url, pixelsPerUnit: entry.pxPerUnit, originPixel: originPixel) else {
            return nil
        }
        loaded[drawing] = figure
        return figure
    }
}
#endif
