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
/// It moves (18 November 2026; Roger, after TestFlight 1826.2: "手机桌面上的widget完全不在动"): each drawing plays its own baked loop
/// (`DrawnFigureDrawing.loop`; all six since the night of 18 November) continuously at the still's place, small or medium, with
/// the timer-font technique of `examples/widget-animation-mvp/` (`DrawnFigureLoopView`). Since that night (Roger, after TestFlight
/// 1953.2: "widget还是没动") it plays in every Home Screen style, the tinted and clear ones as a one-ink figure, in StandBy and
/// over a sketch; the still stays only for Reduce Motion, Always-On, and a loop the bundle cannot play (its table, its loop or
/// one of its fonts missing) (`DrawnFigureMotion`). A line at the bottom edge says which, and why (`DrawnFigureDiagnostic`), so
/// a look at the phone tells the cause. The timeline is the scene widget's: the loop needs no reload, and the drawing follows
/// the app's snapshot exactly as the Hillside Walker's figure does (same provider, same entries, same reloads).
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

/// The scene widget's view for the entry, with the entry's drawn still in the environment, its loop where it may move, and the
/// diagnostic line at the bottom edge.
struct DrawnFigureEntryView: View {
    let entry: SceneEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground

    var body: some View {
        let parameters: SceneParameters = entry.content.parameters
        let environment: DrawnFigureMotion.Environment = motionEnvironment
        let drawing = DrawnFigureDrawing(parameters: parameters)
        let wanted: DrawnFigureMotion.Decision = DrawnFigureMotion.decide(drawing: drawing, environment: environment)
        let decision: DrawnFigureMotion.Decision = DrawnFigureMotion.resolve(
            wanted, availability: DrawnFigureArt.availability(drawing.loop)
        )
        let drawn: SceneDrawnFigure? = DrawnFigureArt.figure(for: parameters, decision: decision, date: entry.date)
        let diagnostic = DrawnFigureDiagnostic(
            subject: .prototype, decision: decision, environment: environment, stillMissing: drawn == nil,
            placeholder: entry.content.placeholder
        )
        SceneEntryView(entry: entry)
            .environment(\.sceneDrawnFigure, drawn)
            .overlay(alignment: .bottom) {
                DrawnFigureDiagnosticLine(text: diagnostic.line(WidgetLanguage.current))
            }
    }

    /// What the widget's environment says, for `DrawnFigureMotion`.
    private var motionEnvironment: DrawnFigureMotion.Environment {
        DrawnFigureMotion.Environment.reading(
            family: family, renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
    }
}

extension DrawnFigureMotion.Environment {
    /// The environment from what a widget's view reads (both drawn-figure widgets), with Low Power Mode as the process sees it
    /// when the entry is drawn.
    static func reading(
        family: WidgetFamily, renderingMode: WidgetRenderingMode, luminanceReduced: Bool, reduceMotion: Bool,
        showsContainerBackground: Bool
    ) -> DrawnFigureMotion.Environment {
        let kind: Family
        switch family {
        case .systemSmall: kind = .systemSmall
        case .systemMedium: kind = .systemMedium
        default: kind = .other
        }
        let rendering: Rendering
        if renderingMode == .fullColor {
            rendering = .fullColor
        } else if renderingMode == .accented {
            rendering = .accented
        } else {
            rendering = .vibrant
        }
        return DrawnFigureMotion.Environment(
            family: kind, rendering: rendering, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled
        )
    }
}

/// The diagnostic line (`DrawnFigureDiagnostic`) at a drawn-figure widget's bottom edge: small, on a band of paper so it reads
/// over any sky, at most two lines. Internal and Beta builds only, like both widgets.
struct DrawnFigureDiagnosticLine: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.caption2)
            .foregroundStyle(Color.black)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.78))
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

    /// Whether each loop can play (`DrawnFigureMotion.Availability`): in the table, usable, and every font it draws with registered
    /// (the Internal and Beta widget's `UIAppFonts`; a font that is not would draw the timer's digits). Checked once per process.
    private static let availabilities: [DrawnFigureLoopName: DrawnFigureMotion.Availability] = {
        var found: [DrawnFigureLoopName: DrawnFigureMotion.Availability] = [:]
        for name in DrawnFigureLoopName.allCases {
            found[name] = check(name)
        }
        return found
    }()

    /// Whether the loop `name` can play from this bundle.
    static func availability(_ name: DrawnFigureLoopName) -> DrawnFigureMotion.Availability {
        availabilities[name] ?? .noTable
    }

    /// The drawn figure for `parameters`: its still (`figure(for:)`), carrying its loop when `decision` plays one
    /// (`SceneDrawnFigure.Motion`, its lanes counting from the minute of `date`, the entry's); nil when the still cannot be read.
    static func figure(for parameters: SceneParameters, decision: DrawnFigureMotion.Decision, date: Date) -> SceneDrawnFigure? {
        guard var still = figure(for: parameters) else { return nil }
        if case .play(let name) = decision {
            still.motion = motion(name, date: date)
        }
        return still
    }

    /// The loop `name` as a moving picture, or nil when it cannot play.
    private static func motion(_ name: DrawnFigureLoopName, date: Date) -> SceneDrawnFigure.Motion? {
        guard let loop = playable(name), let loops, let origin = loop.origin else { return nil }
        let side = CGFloat(loop.edgePx)
        let blink: String = loops.blinkFont
        let reference: Date = DrawnFigureLanes.reference(for: date)
        return SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: side, height: side), pixelsPerUnit: loop.pxPerUnit, originPixel: CGPoint(x: origin.x, y: origin.y)
        ) { size in
            // Never stretched (`DrawnFigureTile`): the box is the tile at the still's scale, its natural side on the 170 pt
            // reference (one tile pixel on one device pixel of a 3x screen) and less on every smaller widget, so this only guards a
            // box larger than any iPhone widget gives (the tile would then sit at its natural side in the box's middle).
            let edge: Double = loop.edge(fitting: Double(min(size.width, size.height)))
            return AnyView(DrawnFigureLoopView(loop: loop, blinkFont: blink, reference: reference, edge: CGFloat(edge)))
        }
    }

    /// The loop `name` and the shutter's font, when it can play (the motion test's walk, `MotionTestWidget`).
    static func playable(_ name: DrawnFigureLoopName) -> DrawnFigureLoops.Loop? {
        guard availability(name) == .ready else { return nil }
        return loops?.loop(name)
    }

    /// The shutter's PostScript name, when the table can be read.
    static var blinkFont: String? { loops?.blinkFont }

    /// Whether the loop `name` can play, with a fault logged when the walk cannot (it must: the Internal and Beta widget carries
    /// it) or a loop's fonts are not registered, and a notice when the frames are a stand-in.
    private static func check(_ name: DrawnFigureLoopName) -> DrawnFigureMotion.Availability {
        guard let loops else { return .noTable }
        let label: String = name.rawValue
        let availability: DrawnFigureMotion.Availability = loops.availability(name, isRegistered: isRegistered)
        switch availability {
        case .ready:
            if let standIn = loops.loop(name)?.standIn {
                logger.notice("the \(label, privacy: .public) loop is a stand-in: \(standIn, privacy: .public)")
            }
        case .noTable:
            logger.fault("drawn-loops.json cannot be played: the drawn figure does not move")
        case .notInTable:
            if name == .walk {
                logger.fault("drawn-loops.json has no usable walk loop: the walking drawing does not move")
            } else {
                logger.notice("drawn-loops.json has no \(label, privacy: .public) loop yet: that drawing stays a still")
            }
        case .fontsMissing(let count):
            let missing: [String] = loops.fontNames(name).filter { !isRegistered($0) }
            let names: String = missing.prefix(3).joined(separator: ", ")
            logger.fault("\(count) font(s) of the \(label, privacy: .public) loop are not registered (\(names, privacy: .public)): it does not move")
        }
        return availability
    }

    /// Whether a font of this PostScript name is registered: CoreText answers a missing name with a fallback font. Nonisolated:
    /// the table's `availability(_:isRegistered:)` calls it.
    nonisolated private static func isRegistered(_ postScriptName: String) -> Bool {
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
