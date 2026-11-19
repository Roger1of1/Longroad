#if LONGROAD_FREE
import CoreText
import Foundation
import os
import SceneEngine
import SceneRendering
import Storage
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
///
/// While a loop plays, the picture is light (18 November 2026; Roger, TestFlight 1962.2: the prototype was a black box on his
/// phone, with no crash and no memory kill of the widget, while the motion test, a plain sky and the loop alone, moved): the
/// sky as a plain gradient in the picture's colours, the ground line, the loop at the still's place and scale and the line
/// (`DrawnFigureLightScene`, SceneRendering's `SceneDrawnLightView`), instead of the painted scene with its caption and buttons.
/// The painted scene stays wherever the still is drawn. Each drawn entry leaves a breadcrumb in the App Group
/// (`DrawnFigureBreadcrumb`).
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

/// The scene widget's view for the entry with the entry's drawn still in the environment; where its loop plays, the light picture
/// with the loop instead (`DrawnFigureLightScene`); the diagnostic line at the bottom edge either way.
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
        let sequenceAvailability: DrawnFigureMotion.Availability? = drawing.sequence.map { DrawnFigureArt.availability($0) }
        let decision: DrawnFigureMotion.Decision = DrawnFigureMotion.resolve(
            wanted, drawing: drawing, sequence: sequenceAvailability ?? .notInTable, loop: DrawnFigureArt.availability(drawing.loop)
        )
        let drawn: SceneDrawnFigure? = DrawnFigureArt.figure(for: parameters, decision: decision, date: entry.date)
        let missing: DrawnFigureDiagnostic.SequenceMissing? = Self.sequenceMissing(
            drawing: drawing, wanted: wanted, decision: decision, availability: sequenceAvailability
        )
        let diagnostic = DrawnFigureDiagnostic(
            subject: .prototype, decision: decision, environment: environment, stillMissing: drawn == nil,
            placeholder: entry.content.placeholder, assembledFromLoops: DrawnFigureArt.isAssembled(decision),
            sequenceMissing: missing
        )
        let line: String = diagnostic.line(WidgetLanguage.current)
        let motion: SceneDrawnFigure.Motion? = drawn?.motion
        let _: Void = DrawnFigureBreadcrumb.record(
            .prototype, line: line, picture: motion == nil ? .painted : .light, family: family, entryDate: entry.date
        )
        Group {
            if let motion {
                DrawnFigureLightScene(entry: entry, motion: motion)
            } else {
                SceneEntryView(entry: entry)
                    .environment(\.sceneDrawnFigure, drawn)
            }
        }
        .overlay(alignment: .bottom) {
            DrawnFigureDiagnosticLine(text: line)
        }
    }

    /// The drawing's sequence, when it would have played (the environment let the figure move) but the bundle cannot play it.
    private static func sequenceMissing(
        drawing: DrawnFigureDrawing, wanted: DrawnFigureMotion.Decision, decision: DrawnFigureMotion.Decision,
        availability: DrawnFigureMotion.Availability?
    ) -> DrawnFigureDiagnostic.SequenceMissing? {
        guard case .play = wanted, let name = drawing.sequence, let availability else { return nil }
        if case .playSequence = decision { return nil }
        return DrawnFigureDiagnostic.SequenceMissing(name: name, availability: availability)
    }

    /// What the widget's environment says, for `DrawnFigureMotion`.
    private var motionEnvironment: DrawnFigureMotion.Environment {
        DrawnFigureMotion.Environment.reading(
            family: family, renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
    }
}

/// The prototype's picture while its loop plays (18 November 2026; the painted scene and the 60-lane loop together drew a black
/// box on Roger's phone): SceneRendering's `SceneDrawnLightView`, its backdrop (the sky as a plain gradient in the entry's light,
/// the ground line) and its figure (the loop at the still's place and scale, pixel for pixel at 3x on the 170 pt reference) laid
/// as two views, the figure `.widgetAccentable()`, as `LayeredSceneView` lays the scene; one ink outside full colour. No
/// caption, focus button or age-line button: the whole widget opens the app (`widgetURL`). The entry and its parameters are the
/// scene widget's, so the drawing and its loop follow the app's snapshot as before.
struct DrawnFigureLightScene: View {
    let entry: SceneEntry
    let motion: SceneDrawnFigure.Motion

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let parameters: SceneParameters = entry.content.parameters
        let canvas: SceneCanvas = family == .systemMedium ? .systemMedium : .systemSmall
        let monochrome: Bool = renderingMode != .fullColor
        let daylight = SceneDaylight(at: entry.date, calendar: .autoupdatingCurrent)
        let backdrop: SceneRenderContext = .widget(canvas, monochrome: monochrome, layers: .backdrop, daylight: daylight)
        let figure: SceneRenderContext = .widget(canvas, monochrome: monochrome, layers: .figure, daylight: daylight)
        ZStack {
            SceneDrawnLightView(parameters: parameters, context: backdrop, motion: motion)
            SceneDrawnLightView(parameters: parameters, context: figure, motion: motion)
                .widgetAccentable()
        }
    }
}

/// A breadcrumb the app can read later (18 November 2026: the prototype was a black box on Roger's phone, and the phone's live
/// log could not be read from the Mac): whenever a drawn-figure widget draws an entry it writes what it showed to the App Group's
/// defaults (`VitalsSchema.appGroupIdentifier`, the suite the widget already reads), one dictionary per widget, replaced each
/// time: `widget.drawnFigure.prototype` and `widget.drawnFigure.motionTest`, each with `line` (the diagnostic line as shown),
/// `picture` (`light`: the loop on the light picture; `painted`: the painted scene with the still or the rig's figure; `test`:
/// the motion test), `family`, `entryDate` and `drawnAt` (seconds since 1970). Internal and Beta only (this file is compiled
/// under `LONGROAD_FREE`). Nothing reads it yet; Delete All Data clears it with the rest of the App Group's defaults, and the
/// backup leaves it out (`AppStateBackup` keeps a list of what it takes).
enum DrawnFigureBreadcrumb {
    enum Picture: String {
        case light, painted, test
    }

    /// The defaults key for `subject`'s breadcrumb.
    static func key(_ subject: DrawnFigureDiagnostic.Subject) -> String {
        switch subject {
        case .prototype: "widget.drawnFigure.prototype"
        case .motionTest: "widget.drawnFigure.motionTest"
        }
    }

    /// Writes `subject`'s breadcrumb; nothing when the App Group cannot be opened.
    static func record(
        _ subject: DrawnFigureDiagnostic.Subject, line: String, picture: Picture, family: WidgetFamily, entryDate: Date,
        now: Date = Date()
    ) {
        guard let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) else { return }
        let familyName: String
        switch family {
        case .systemSmall: familyName = "systemSmall"
        case .systemMedium: familyName = "systemMedium"
        default: familyName = "other"
        }
        let crumb: [String: Any] = [
            "line": line, "picture": picture.rawValue, "family": familyName,
            "entryDate": entryDate.timeIntervalSince1970, "drawnAt": now.timeIntervalSince1970,
        ]
        defaults.set(crumb, forKey: key(subject))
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

    /// Whether each sequence can play (19 November 2026), checked once per process.
    private static let sequenceAvailabilities: [DrawnFigureSequenceName: DrawnFigureMotion.Availability] = {
        var found: [DrawnFigureSequenceName: DrawnFigureMotion.Availability] = [:]
        for name in DrawnFigureSequenceName.allCases {
            found[name] = check(name)
        }
        return found
    }()

    /// Whether the loop `name` can play from this bundle.
    static func availability(_ name: DrawnFigureLoopName) -> DrawnFigureMotion.Availability {
        availabilities[name] ?? .noTable
    }

    /// Whether the sequence `name` can play from this bundle.
    static func availability(_ name: DrawnFigureSequenceName) -> DrawnFigureMotion.Availability {
        sequenceAvailabilities[name] ?? .noTable
    }

    /// The sequence `name`, when it can play (the motion test's sequence A, `MotionTestWidget`).
    static func playable(_ name: DrawnFigureSequenceName) -> DrawnFigureLoops.Sequence? {
        guard availability(name) == .ready else { return nil }
        return loops?.sequence(name)
    }

    /// Whether `decision` plays a sequence cut together from the drawn loops (the diagnostic line says so).
    static func isAssembled(_ decision: DrawnFigureMotion.Decision) -> Bool {
        guard case .playSequence(let name) = decision else { return false }
        return playable(name)?.assembledFromLoops != nil
    }

    /// The drawn figure for `parameters`: its still (`figure(for:)`), carrying its loop or sequence when `decision` plays one
    /// (`SceneDrawnFigure.Motion`, its lanes counting from the hour of `date`, the entry's); nil when the still cannot be read.
    static func figure(for parameters: SceneParameters, decision: DrawnFigureMotion.Decision, date: Date) -> SceneDrawnFigure? {
        guard var still = figure(for: parameters) else { return nil }
        if case .play(let name) = decision {
            still.motion = motion(name, date: date)
        } else if case .playSequence(let name) = decision {
            still.motion = motion(name, date: date)
        }
        return still
    }

    /// The sequence `name` as a moving picture, or nil when it cannot play: its W x H tile placed as the still is (its origin
    /// pixel on the figure's origin, at its pixels per unit), at most its natural size (one tile pixel on one device pixel of a 3x
    /// screen on the 170 pt reference), so the whole figure, raised arms included, is in the tile. Its lanes draw its own pulse
    /// shutter (`DrawnFigureSequenceView`), not the loops' blink.
    private static func motion(_ name: DrawnFigureSequenceName, date: Date) -> SceneDrawnFigure.Motion? {
        guard let sequence = playable(name), let origin = sequence.origin else { return nil }
        let reference: Date = DrawnFigureLanes.reference(for: date)
        return SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: sequence.widthPx, height: sequence.heightPx), pixelsPerUnit: sequence.pxPerUnit,
            originPixel: CGPoint(x: origin.x, y: origin.y)
        ) { size in
            let fitted = sequence.size(fittingWidth: Double(size.width), height: Double(size.height))
            let tile = CGSize(width: fitted.width, height: fitted.height)
            return AnyView(DrawnFigureSequenceView(sequence: sequence, reference: reference, size: tile))
        }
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

    /// Whether the sequence `name` can play, with a fault logged when its fonts are not registered, and notices for a sequence
    /// not baked yet, a stand-in or one assembled from the loops.
    private static func check(_ name: DrawnFigureSequenceName) -> DrawnFigureMotion.Availability {
        guard let loops else { return .noTable }
        let label: String = name.rawValue
        let availability: DrawnFigureMotion.Availability = loops.availability(name, isRegistered: isRegistered)
        switch availability {
        case .ready:
            if let standIn = loops.sequence(name)?.standIn {
                logger.notice("the \(label, privacy: .public) sequence is a stand-in: \(standIn, privacy: .public)")
            }
            if let assembled = loops.sequence(name)?.assembledFromLoops {
                logger.notice("the \(label, privacy: .public) sequence is assembled from loops: \(assembled, privacy: .public)")
            }
        case .noTable:
            break
        case .notInTable:
            logger.notice("drawn-loops.json has no \(label, privacy: .public) sequence: its drawings play their loops")
        case .fontsMissing(let count):
            let missing: [String] = loops.fontNames(name).filter { !isRegistered($0) }
            let names: String = missing.prefix(3).joined(separator: ", ")
            logger.fault("\(count) font(s) of the \(label, privacy: .public) sequence are not registered (\(names, privacy: .public))")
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
