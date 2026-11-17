#if LONGROAD_FREE
import Foundation
import os
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// The drawn-figure widget, a prototype (D-UI-21, 16 November 2026: AI-made frames are allowed for the figure; WidgetCore's
/// `DrawnFigureDrawing`). Compiled and registered only in the Internal and Beta builds (`LONGROAD_FREE`, `LongroadWidgetBundle`):
/// project.yml leaves its drawings out of the Release and Debug bundles, and tools/check-release-harness.sh looks for its kind in
/// Release and for its table and drawings in Internal's and Beta's widget.
///
/// The Hillside Walker's picture (`SceneWidget`: the same provider, entries and views), on the Home Screen only, with the figure
/// drawn as one of five stills instead of the rig's figure (SceneRendering's `sceneDrawnFigure`): a widget cannot animate, so the
/// still is chosen by the entry's posture, energy band and `recovering`. Four stills are AI-made; the walking one is the
/// illustrator's own hand-painted child, not generated (`Widget/DrawnFigure/PROVENANCE.md`). The drawn child is shown whatever
/// the day's body is (the grown-up, the older man): only the child is drawn so far. A drawing that cannot be read leaves the rig's
/// figure, with a fault in the log (`DrawnFigureArt`).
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
/// drawing read the first time it is asked for and kept for the process's life (five pictures of 0.45–0.75 MB each once
/// decoded, well inside a widget's memory budget). One immutable `static let` per drawing, as `WatercolorFigure.partImages`:
/// Swift initialises each lazily and exactly once, so there is no cache to mutate. A table or drawing that cannot be read logs a
/// fault (subsystem com.longroad.app.widget, category drawn-figure; visible in Console) once per process, and the rig's figure is
/// drawn instead.
@MainActor
enum DrawnFigureArt {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure")

    private static let manifest: DrawnFigureManifest? = {
        guard let url = Bundle.main.url(forResource: "drawn-figure", withExtension: "json") else {
            logger.fault("drawn-figure.json is not in the widget's bundle: the rig's figure is drawn instead")
            return nil
        }
        do {
            return try DrawnFigureManifest.decode(Data(contentsOf: url))
        } catch {
            logger.fault("drawn-figure.json cannot be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }()

    private static let standing: SceneDrawnFigure? = load(.standing)
    private static let standingYawn: SceneDrawnFigure? = load(.standingYawn)
    private static let walking: SceneDrawnFigure? = load(.walking)
    private static let knees: SceneDrawnFigure? = load(.knees)
    private static let seated: SceneDrawnFigure? = load(.seated)
    private static let seatedYawn: SceneDrawnFigure? = load(.seatedYawn)

    /// The drawn still for `parameters` (WidgetCore's `DrawnFigureDrawing`), or nil when its drawing cannot be read.
    static func figure(for parameters: SceneParameters) -> SceneDrawnFigure? {
        switch DrawnFigureDrawing(parameters: parameters) {
        case .standing: standing
        case .standingYawn: standingYawn
        case .walking: walking
        case .knees: knees
        case .seated: seated
        case .seatedYawn: seatedYawn
        }
    }

    /// `drawing` read from the bundle as the table places it; nil, with a fault logged, when it cannot be (a missing table has
    /// already logged its own).
    private static func load(_ drawing: DrawnFigureDrawing) -> SceneDrawnFigure? {
        guard let manifest else { return nil }
        let name: String = drawing.rawValue
        guard let entry = manifest.entry(drawing), let origin = entry.origin else {
            logger.fault("drawn-figure.json has no usable entry for \(name, privacy: .public): the rig's figure is drawn instead")
            return nil
        }
        guard let url = Bundle.main.url(forResource: entry.resource.name, withExtension: entry.resource.extension) else {
            logger.fault("\(entry.file, privacy: .public) (\(name, privacy: .public)) is not in the widget's bundle")
            return nil
        }
        let originPixel = CGPoint(x: origin.x, y: origin.y)
        guard let figure = SceneDrawnFigure.load(contentsOf: url, pixelsPerUnit: entry.pxPerUnit, originPixel: originPixel) else {
            logger.fault("\(entry.file, privacy: .public) (\(name, privacy: .public)) cannot be read as an image")
            return nil
        }
        return figure
    }
}
#endif
