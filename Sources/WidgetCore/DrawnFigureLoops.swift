import Foundation
import SceneEngine

/// The drawn-figure widget prototype's moving loops (18 November 2026, D-UI-21; Roger, after TestFlight 1826.2: "手机桌面上的
/// widget完全不在动"): where a drawing has a baked loop, the Internal and Beta builds' "drawn figure (prototype)" widget plays it on
/// the Home Screen with the timer-font technique (`examples/widget-animation-mvp/`, the exclusive lane scheme of its
/// `FigureOverlayAnimation`: 60 timer glyphs, each a transparent picture of the figure, each open for exactly 1/30 s of every two
/// seconds), at the still's place, and the still everywhere else. The loops are baked from drawn frames by
/// `tools/widget-bake/bake.sh --drawn` into `Widget/DrawnFigure/` (`drawn-loops.json` and its fonts).
///
/// Since the night of 18 November 2026 (Roger, after TestFlight 1953.2: "widget还是没动 … 只要让widget动起来我看到效果") every one of
/// the six drawings has a loop name, so each moves as soon as the table carries its loop; until then that drawing keeps its
/// still and the widget's diagnostic line says so (`DrawnFigureDiagnostic`).
public enum DrawnFigureLoopName: String, Sendable, CaseIterable, Hashable {
    /// One second of the walk, for the walking drawing.
    case walk
    /// One second of standing, for the standing drawing.
    case stand
    /// The standing yawn's loop, for the standing yawn (the tired stand and walk).
    case standYawn
    /// The ground seat's loop, for the seated drawing (resting and reading).
    case seated
    /// The seated yawn's loop, for the seated yawn (the tired seat).
    case seatedYawn
    /// Hands on the knees, catching breath, for the kneeling-over drawing (recovering).
    case knees

    // The fonts' names come only from the table (`Loop.fonts`): WidgetCore is built into every configuration, and the loop
    // fonts' prefix is a Release harness needle (tools/check-release-harness.sh), so no font name is spelled out here. The
    // tests check the bake's naming (DrawnFigureLoopsTests).
}

extension DrawnFigureDrawing {
    /// The loop this drawing plays where it may move: each drawing its own (walking the walk, standing the stand, the yawns,
    /// the seat and the knees theirs). Whether it can play is the table's (`DrawnFigureLoops.availability(_:isRegistered:)`).
    public var loop: DrawnFigureLoopName {
        switch self {
        case .walking: .walk
        case .standing: .stand
        case .standingYawn: .standYawn
        case .seated: .seated
        case .seatedYawn: .seatedYawn
        case .knees: .knees
        }
    }
}

/// The loops' table, `drawn-loops.json` in the widget's bundle (written by tools/widget-bake/drawn_bake.py): for each loop its 30
/// fonts (one transparent square tile each, `edgePx` on a side, baked at `scale` pixels a point), its pixels per figure unit and
/// the tile's pixel at figure space's origin (placed as the drawn stills are: `SceneDrawnFigure`), and the shutter font every lane
/// masks with. Unknown fields are ignored, so the bake can add to it.
public struct DrawnFigureLoops: Sendable, Equatable, Decodable {
    public static let format = "longroad-drawn-loops"
    public static let version = 1

    public struct Loop: Sendable, Equatable, Decodable {
        public let pxPerUnit: Double
        /// `[x, y]`, from the tile's top-left corner.
        public let originPx: [Double]
        public let edgePx: Int
        /// Tile pixels per point of the 170 pt reference (3 since 18 November 2026; the bake has always written it): the tile is
        /// sharpest drawn `edgePx / scale` points on a side (`naturalEdge`, `DrawnFigureTile`).
        public let scale: Int
        public let frames: Int
        /// The PostScript names, frame 0 first.
        public let fonts: [String]
        /// The font files in the bundle (the Internal and Beta widget's `UIAppFonts`).
        public let files: [String]
        /// Set when the frames are a stand-in, not drawn ones (the release harness refuses such a loop in Internal and Beta).
        public let standIn: String?

        public init(
            pxPerUnit: Double, originPx: [Double], edgePx: Int, scale: Int = DrawnFigureTile.bakedScale, frames: Int, fonts: [String],
            files: [String], standIn: String? = nil
        ) {
            self.pxPerUnit = pxPerUnit
            self.originPx = originPx
            self.edgePx = edgePx
            self.scale = scale
            self.frames = frames
            self.fonts = fonts
            self.files = files
            self.standIn = standIn
        }

        /// The origin pixel, when the table gives two finite numbers.
        public var origin: (x: Double, y: Double)? {
            guard originPx.count == 2, originPx[0].isFinite, originPx[1].isFinite else { return nil }
            return (originPx[0], originPx[1])
        }

        /// Whether the loop can be played: one second of 30 frames, a font for each, a positive finite scale, a tile baked at a
        /// positive scale and an origin.
        public var isUsable: Bool {
            let complete: Bool = frames == DrawnFigureLanes.framesPerSecond && fonts.count == frames && files.count == frames
            let tile: Bool = edgePx > 0 && scale > 0
            return complete && !fonts.contains("") && pxPerUnit.isFinite && pxPerUnit > 0 && tile && origin != nil
        }

        /// The tile's side (points) at which one tile pixel lies on one device pixel of a `scale`x screen: the most it is ever
        /// drawn at (`DrawnFigureTile`).
        public var naturalEdge: Double {
            DrawnFigureTile.naturalEdge(edgePx: edgePx, scale: scale)
        }

        /// The side to draw the tile at where `available` points are free: never more than `naturalEdge`.
        public func edge(fitting available: Double) -> Double {
            DrawnFigureTile.edge(edgePx: edgePx, scale: scale, fitting: available)
        }

        /// The font lane `lane` of the 60 draws: frame `lane` mod 30.
        public func fontName(forLane lane: Int) -> String {
            fonts[((lane % fonts.count) + fonts.count) % fonts.count]
        }
    }

    public let format: String
    public let version: Int
    public let fps: Int
    public let lanes: Int
    /// The shutter's PostScript name (an em square on even seconds, nothing on odd ones).
    public let blinkFont: String
    public let blinkFile: String
    public let loops: [String: Loop]

    public init(
        format: String = DrawnFigureLoops.format, version: Int = DrawnFigureLoops.version, fps: Int = DrawnFigureLanes.framesPerSecond,
        lanes: Int = DrawnFigureLanes.count, blinkFont: String, blinkFile: String, loops: [String: Loop]
    ) {
        self.format = format
        self.version = version
        self.fps = fps
        self.lanes = lanes
        self.blinkFont = blinkFont
        self.blinkFile = blinkFile
        self.loops = loops
    }

    /// The table in `data` (the JSON file's bytes).
    public static func decode(_ data: Data) throws -> DrawnFigureLoops {
        try JSONDecoder().decode(DrawnFigureLoops.self, from: data)
    }

    /// A table this reader plays: the format, a version it knows, 30 fps over 60 lanes, a shutter.
    public var isReadable: Bool {
        format == Self.format && version <= Self.version && fps == DrawnFigureLanes.framesPerSecond && lanes == DrawnFigureLanes.count
            && !blinkFont.isEmpty
    }

    /// The loop named `name`, when the table is readable and the loop usable; nil otherwise (the still is drawn).
    public func loop(_ name: DrawnFigureLoopName) -> Loop? {
        guard isReadable, let loop = loops[name.rawValue], loop.isUsable else { return nil }
        return loop
    }

    /// Every PostScript name the loop `name` plays with, the shutter's last: what must be registered before it can play.
    public func fontNames(_ name: DrawnFigureLoopName) -> [String] {
        guard let loop = loop(name) else { return [] }
        return loop.fonts + [blinkFont]
    }

    /// Whether the loop `name` can play from this table, `isRegistered` saying whether a PostScript name is a registered font
    /// (the widget asks CoreText): `.ready`, or why not.
    public func availability(_ name: DrawnFigureLoopName, isRegistered: (String) -> Bool) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        guard loop(name) != nil else { return .notInTable }
        let missing: Int = fontNames(name).filter { !isRegistered($0) }.count
        return missing == 0 ? .ready : .fontsMissing(missing)
    }
}

/// A loop's square tile on screen (18 November 2026; Roger, after TestFlight 1962.2: the motion test moved on his iPhone 17 Pro, a
/// 3x screen, "但是清晰度感觉差（模糊）"). The bake lays `scale` tile pixels on a point of the 170 pt reference (3 since that night;
/// tools/widget-bake/drawn_bake.py), so a tile drawn `edgePx / scale` points on a side puts one tile pixel on one device pixel of a
/// 3x screen. Drawn larger, the renderer stretches its pixels and the figure goes soft: the motion test drew the 2x walk tile (134
/// px) about 119 pt on a side, 2.7 device pixels a tile pixel, and the prototype at the still's scale 1.5. So a tile is never drawn
/// larger than its natural side, only smaller where there is less room (`edge(edgePx:scale:fitting:)`), and the motion test puts
/// its corner on the pixel grid (`snapped(_:displayScale:)`). Pure arithmetic, tested anywhere.
public enum DrawnFigureTile {
    /// The scale the loops are baked at: tile pixels per point, a 3x screen's (drawn_bake.py's `SCALE`).
    public static let bakedScale = 3

    /// The natural side (points): `edgePx` tile pixels at `scale` a point. Zero for an empty tile or a scale that is not positive.
    public static func naturalEdge(edgePx: Int, scale: Int) -> Double {
        guard edgePx > 0, scale > 0 else { return 0 }
        return Double(edgePx) / Double(scale)
    }

    /// The side to draw the tile at where `available` points are free: the natural side, or less where less is free; never more,
    /// so the tile is never stretched. Zero when nothing is free.
    public static func edge(edgePx: Int, scale: Int, fitting available: Double) -> Double {
        guard !available.isNaN, available > 0 else { return 0 }
        return min(naturalEdge(edgePx: edgePx, scale: scale), available)
    }

    /// Device pixels each tile pixel covers when the tile is drawn `edge` points on a side on a screen of `displayScale` pixels a
    /// point: 1 is pixel for pixel, less is scaled down (still sharp), more is stretched (soft). Zero for an empty tile.
    public static func devicePixelsPerTilePixel(edge: Double, edgePx: Int, displayScale: Double) -> Double {
        guard edgePx > 0 else { return 0 }
        return edge * displayScale / Double(edgePx)
    }

    /// `points` on the screen's pixel grid: the nearest whole device pixel at `displayScale` pixels a point (unchanged for a scale
    /// that is not positive), so a tile drawn at its natural side lays its pixels on the screen's rather than between them.
    public static func snapped(_ points: Double, displayScale: Double) -> Double {
        guard displayScale.isFinite, displayScale > 0, points.isFinite else { return points }
        return (points * displayScale).rounded() / displayScale
    }
}

/// Whether the drawn figure moves or stays a still. Since the night of 18 November 2026 (Roger, after TestFlight 1953.2: the widget
/// still did not move on his phone) the loop plays in every Home Screen style, full colour and the accented tinted and clear
/// styles alike (there SceneRendering inks it in one colour, as it inks the still), in StandBy, and over a sketched figure
/// (desaturated and faded, as the still is). The still stays only for Reduce Motion, for Always-On (the system dims the screen
/// and stops animating: a frozen lane could show no figure at all), for a family the prototype does not offer, and for a loop
/// the bundle cannot play (`Availability`).
public enum DrawnFigureMotion {

    /// What the widget's environment says, read by its view (`widgetFamily`, `widgetRenderingMode`, `isLuminanceReduced`,
    /// `accessibilityReduceMotion`, `showsWidgetContainerBackground`, and Low Power Mode from `ProcessInfo`). Free of SwiftUI so
    /// it can be tested anywhere.
    public struct Environment: Sendable, Equatable {
        public enum Family: Sendable, Equatable { case systemSmall, systemMedium, other }

        /// `widgetRenderingMode`: full colour; accented (the tinted and clear Home Screens: two inks, the figure in the accent);
        /// vibrant (the Lock Screen, StandBy at night: one ink by luminance).
        public enum Rendering: Sendable, Equatable { case fullColor, accented, vibrant }

        public var family: Family
        public var rendering: Rendering
        /// `isLuminanceReduced`: Always-On, where the system performs no animation.
        public var luminanceReduced: Bool
        public var reduceMotion: Bool
        /// `showsWidgetContainerBackground`: false in StandBy, which removes the background and scales the widget up.
        public var showsContainerBackground: Bool
        /// Low Power Mode (`ProcessInfo.isLowPowerModeEnabled` when the entry was drawn): not a reason for the still, said on the
        /// diagnostic line because the system may slow its timers.
        public var lowPower: Bool

        public init(
            family: Family = .systemSmall, rendering: Rendering = .fullColor, luminanceReduced: Bool = false,
            reduceMotion: Bool = false, showsContainerBackground: Bool = true, lowPower: Bool = false
        ) {
            self.family = family
            self.rendering = rendering
            self.luminanceReduced = luminanceReduced
            self.reduceMotion = reduceMotion
            self.showsContainerBackground = showsContainerBackground
            self.lowPower = lowPower
        }

        /// A small full-colour Home Screen widget, nothing reduced: where a loop plays.
        public static let homeScreen = Environment()
    }

    /// Why the still is drawn.
    public enum Still: Sendable, Equatable {
        case reduceMotion
        case luminanceReduced
        case family
        /// The loops' table has no usable loop of this name (its frames are not made yet).
        case noLoop(DrawnFigureLoopName)
        /// The loops' table is missing or cannot be read.
        case noTable
        /// This many of the loop's fonts (its frames and the shutter) are not registered (the widget's `UIAppFonts`).
        case fontsMissing(DrawnFigureLoopName, count: Int)
    }

    public enum Decision: Sendable, Equatable {
        case play(DrawnFigureLoopName)
        case still(Still)
    }

    /// Whether the bundle can play a loop: its table, the loop in it and every font registered.
    public enum Availability: Sendable, Equatable {
        case ready
        case noTable
        case notInTable
        case fontsMissing(Int)
    }

    /// The loop `drawing` plays in `environment`, or why the environment keeps the still. The environment is asked first, so a
    /// widget that may not move says why whatever its drawing; then `resolve(_:availability:)` asks the bundle.
    public static func decide(drawing: DrawnFigureDrawing, environment: Environment) -> Decision {
        if environment.reduceMotion { return .still(.reduceMotion) }
        if environment.luminanceReduced { return .still(.luminanceReduced) }
        if environment.family == .other { return .still(.family) }
        return .play(drawing.loop)
    }

    /// The decision for a scene: its drawing (`DrawnFigureDrawing(parameters:)`).
    public static func decide(parameters: SceneParameters, environment: Environment) -> Decision {
        decide(drawing: DrawnFigureDrawing(parameters: parameters), environment: environment)
    }

    /// `decision` with what the bundle holds for the loop it plays (`availability`): a loop that cannot play becomes the still,
    /// saying why. A still stays as it is.
    public static func resolve(_ decision: Decision, availability: Availability) -> Decision {
        guard case .play(let name) = decision else { return decision }
        switch availability {
        case .ready: return decision
        case .noTable: return .still(.noTable)
        case .notInTable: return .still(.noLoop(name))
        case .fontsMissing(let count): return .still(.fontsMissing(name, count: count))
        }
    }

    /// The motion test widget's decision (`Widget/DrawnFigure/MotionTestWidget.swift`): the walk whatever the environment, unless
    /// the bundle cannot play it.
    public static func motionTest(availability: Availability) -> Decision {
        resolve(.play(.walk), availability: availability)
    }
}

/// The exclusive lane scheme's dates (the MVP's `FigureOverlayAnimation`, `RunnerTiming`; tools/widget-bake/lanes.py simulates
/// the same arithmetic on the baked fonts): 60 lanes over two seconds, lane `i` showing frame `i` mod 30 through two shutters, so
/// exactly one lane is open at any moment and the loop plays at 30 frames a second with no timer of the widget's own. A timer
/// glyph shows the seconds counted up from its date; the shutter font draws its square on even seconds.
public enum DrawnFigureLanes {
    public static let framesPerSecond = 30
    public static let count = 60

    /// The reference every lane counts from: the minute of `date` less 60 s, so every timer's date is past (none counts down)
    /// and every entry's lanes are in step.
    public static func reference(for date: Date) -> Date {
        let minute: Double = (date.timeIntervalSince1970 / 60).rounded(.down) * 60
        return Date(timeIntervalSince1970: minute - 60)
    }

    /// Lane `lane`'s three dates: its picture's timer (R + 1 + i/30) and its two shutters, at R + i/30 and R + (i + 1)/30 - 1, so
    /// it is open exactly [i/30, (i + 1)/30) of every two seconds after R.
    public static func dates(lane: Int, reference: Date) -> (picture: Date, opens: Date, closes: Date) {
        let step: Double = 1 / Double(framesPerSecond)
        let i = Double(lane)
        return (
            reference.addingTimeInterval(1 + i * step), reference.addingTimeInterval(i * step),
            reference.addingTimeInterval((i + 1) * step - 1)
        )
    }

    /// Whether a shutter counting from `date` shows its square at `now`: the whole seconds since `date` are even.
    public static func shutterOpen(at now: Date, countingFrom date: Date) -> Bool {
        let seconds: Double = now.timeIntervalSince(date).rounded(.down)
        return seconds.truncatingRemainder(dividingBy: 2) == 0
    }

    /// Whether lane `lane` shows at `now`: both its shutters open.
    public static func isOpen(lane: Int, at now: Date, reference: Date) -> Bool {
        let window = dates(lane: lane, reference: reference)
        return shutterOpen(at: now, countingFrom: window.opens) && shutterOpen(at: now, countingFrom: window.closes)
    }
}
