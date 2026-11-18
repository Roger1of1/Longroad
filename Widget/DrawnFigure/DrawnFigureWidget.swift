#if LONGROAD_FREE
import CoreText
import Foundation
import os
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// The drawn-figure widget, a prototype (D-UI-21, 16 November 2026: AI-made frames are allowed for the figure; WidgetCore's
/// `DrawnFigureDrawing`). Compiled and registered only in the Internal and Beta builds (`LONGROAD_FREE`, `LongroadWidgetBundle`):
/// project.yml leaves its drawings, its loops' fonts and their table out of the Release and Debug bundles and gives Internal and
/// Beta the widget Info.plist that registers the fonts (`Info-Prototype.plist`), and tools/check-release-harness.sh looks for its
/// kind and fonts in Release and for its tables, drawings and registered fonts in Internal's and Beta's widget.
///
/// The Hillside Walker's picture (`SceneWidget`: the same provider, entries and views), on the Home Screen only, with the figure
/// drawn as one of six stills instead of the rig's figure (SceneRendering's `sceneDrawnFigure`), chosen by the entry's posture,
/// energy band and `recovering`. Four stills are AI-made; the walking one is the illustrator's own hand-painted child, not
/// generated (`Widget/DrawnFigure/PROVENANCE.md`). The drawn child is shown whatever the day's body is (the grown-up, the older
/// man): only the child is drawn so far. A drawing that cannot be read leaves the rig's figure, with a fault in the log
/// (`DrawnFigureArt`).
///
/// It moves (18 November 2026; Roger, after TestFlight 1826.2: "手机桌面上的widget完全不在动"): where the drawing has a baked loop
/// (walking: the walk; standing: the stand, when the frames include one; `DrawnFigureDrawing.loop`), the loop plays continuously
/// at the still's place while the widget is on a full-colour Home Screen, small or medium (`DrawnFigureMotion`; the timer-font
/// technique of `examples/widget-animation-mvp/`, `DrawnFigureLoopView`). Everywhere else (tinted and clear Home Screens, StandBy,
/// the Lock Screen, Always-On, Reduce Motion, a sketched figure, any other drawing) and whenever the loop's fonts are not
/// registered, the still. The timeline is the scene widget's: the loop needs no reload.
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

/// The scene widget's view for the entry, with the entry's drawn still in the environment, and its loop where it may move.
struct DrawnFigureEntryView: View {
    let entry: SceneEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground

    var body: some View {
        let parameters: SceneParameters = entry.content.parameters
        let decision: DrawnFigureMotion.Decision = DrawnFigureMotion.decide(parameters: parameters, environment: motionEnvironment)
        let drawn: SceneDrawnFigure? = DrawnFigureArt.figure(for: parameters, decision: decision, date: entry.date)
        SceneEntryView(entry: entry)
            .environment(\.sceneDrawnFigure, drawn)
    }

    /// What the widget's environment allows, for `DrawnFigureMotion`.
    private var motionEnvironment: DrawnFigureMotion.Environment {
        let kind: DrawnFigureMotion.Environment.Family
        switch family {
        case .systemSmall: kind = .systemSmall
        case .systemMedium: kind = .systemMedium
        default: kind = .other
        }
        return DrawnFigureMotion.Environment(
            family: kind, fullColor: renderingMode == .fullColor, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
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

    /// The loops' table (`drawn-loops.json`, tools/widget-bake/bake.sh --drawn), read once; nil, with a fault logged, when it is
    /// missing or cannot be read (every drawing then stays a still).
    private static let loops: DrawnFigureLoops? = {
        guard let url = Bundle.main.url(forResource: "drawn-loops", withExtension: "json") else {
            logger.fault("drawn-loops.json is not in the widget's bundle: the drawn figure does not move")
            return nil
        }
        do {
            let table = try DrawnFigureLoops.decode(Data(contentsOf: url))
            if !table.isReadable {
                logger.fault("drawn-loops.json is format \(table.format, privacy: .public) \(table.version): the drawn figure does not move")
                return nil
            }
            return table
        } catch {
            logger.fault("drawn-loops.json cannot be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }()

    /// Whether each loop can play: in the table, usable, and every font it draws with registered (the Internal and Beta widget's
    /// `UIAppFonts`; a font that is not would draw the timer's digits). Checked once per process.
    private static let walkPlays: Bool = plays(.walk)
    private static let standPlays: Bool = plays(.stand)

    /// The drawn figure for `parameters`: its still (`figure(for:)`), carrying its loop when `decision` plays one and that loop can
    /// play (`SceneDrawnFigure.Motion`, its lanes counting from the minute of `date`, the entry's); nil when the still cannot be
    /// read.
    static func figure(for parameters: SceneParameters, decision: DrawnFigureMotion.Decision, date: Date) -> SceneDrawnFigure? {
        guard var still = figure(for: parameters) else { return nil }
        if case .play(let name) = decision {
            still.motion = motion(name, date: date)
        }
        return still
    }

    /// The loop `name` as a moving picture, or nil when it cannot play.
    private static func motion(_ name: DrawnFigureLoopName, date: Date) -> SceneDrawnFigure.Motion? {
        let ready: Bool = switch name {
        case .walk: walkPlays
        case .stand: standPlays
        }
        guard ready, let loops, let loop = loops.loop(name), let origin = loop.origin else { return nil }
        let side = CGFloat(loop.edgePx)
        let blink: String = loops.blinkFont
        let reference: Date = DrawnFigureLanes.reference(for: date)
        return SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: side, height: side), pixelsPerUnit: loop.pxPerUnit, originPixel: CGPoint(x: origin.x, y: origin.y)
        ) { size in
            AnyView(DrawnFigureLoopView(loop: loop, blinkFont: blink, reference: reference, edge: min(size.width, size.height)))
        }
    }

    /// Whether the loop `name` can play, with a fault logged when the walk cannot (it must: the Internal and Beta widget carries
    /// it) or a loop's fonts are not registered, and a notice when the frames are a stand-in.
    private static func plays(_ name: DrawnFigureLoopName) -> Bool {
        guard let loops else { return false }
        let label: String = name.rawValue
        guard let loop = loops.loop(name) else {
            if name == .walk {
                logger.fault("drawn-loops.json has no usable walk loop: the walking drawing does not move")
            }
            return false
        }
        let missing: [String] = loops.fontNames(name).filter { !isRegistered($0) }
        if !missing.isEmpty {
            let names: String = missing.prefix(3).joined(separator: ", ")
            logger.fault("\(missing.count) font(s) of the \(label, privacy: .public) loop are not registered (\(names, privacy: .public)): it does not move")
            return false
        }
        if let standIn = loop.standIn {
            logger.notice("the \(label, privacy: .public) loop is a stand-in: \(standIn, privacy: .public)")
        }
        return true
    }

    /// Whether a font of this PostScript name is registered: CoreText answers a missing name with a fallback font.
    private static func isRegistered(_ postScriptName: String) -> Bool {
        let font: CTFont = CTFontCreateWithName(postScriptName as CFString, 12, nil)
        let found: String = CTFontCopyPostScriptName(font) as String
        return found == postScriptName
    }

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
