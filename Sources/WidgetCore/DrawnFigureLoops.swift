import Foundation
import SceneEngine

/// The drawn-figure widget prototype's moving loops (18 November 2026, D-UI-21; Roger, after TestFlight 1826.2: "手机桌面上的
/// widget完全不在动"): where a drawing has a baked loop, the Internal and Beta builds' "drawn figure (prototype)" widget plays it on
/// the Home Screen with the timer-font technique (`examples/widget-animation-mvp/`, the exclusive lane scheme of its
/// `FigureOverlayAnimation`: 60 timer glyphs, each a transparent picture of the figure, each open for exactly 1/30 s of every two
/// seconds), at the still's place, and the still everywhere else. The loops are baked from drawn frames by
/// `tools/widget-bake/bake.sh --drawn` into `Widget/DrawnFigure/` (`drawn-loops.json` and its fonts).
public enum DrawnFigureLoopName: String, Sendable, CaseIterable, Hashable {
    /// One second of the walk, for the walking drawing.
    case walk
    /// One second of standing, for the standing drawing (played only when the frames include one).
    case stand
}

extension DrawnFigureDrawing {
    /// The loop this drawing plays where it may move: the walk for walking (the fine column's walk and run), the stand for
    /// standing; nil for the others, which stay stills.
    public var loop: DrawnFigureLoopName? {
        switch self {
        case .walking: .walk
        case .standing: .stand
        case .standingYawn, .knees, .seated, .seatedYawn: nil
        }
    }
}

/// The loops' table, `drawn-loops.json` in the widget's bundle (written by tools/widget-bake/drawn_bake.py): for each loop its 30
/// fonts (one transparent square tile each, `edgePx` on a side), its pixels per figure unit and the tile's pixel at figure space's
/// origin (placed as the drawn stills are: `SceneDrawnFigure`), and the shutter font every lane masks with. Unknown fields are
/// ignored, so the bake can add to it.
public struct DrawnFigureLoops: Sendable, Equatable, Decodable {
    public static let format = "longroad-drawn-loops"
    public static let version = 1

    public struct Loop: Sendable, Equatable, Decodable {
        public let pxPerUnit: Double
        /// `[x, y]`, from the tile's top-left corner.
        public let originPx: [Double]
        public let edgePx: Int
        public let frames: Int
        /// The PostScript names, frame 0 first.
        public let fonts: [String]
        /// The font files in the bundle (the Internal and Beta widget's `UIAppFonts`).
        public let files: [String]
        /// Set when the frames are a stand-in, not drawn ones (the release harness refuses such a loop in Internal and Beta).
        public let standIn: String?

        public init(
            pxPerUnit: Double, originPx: [Double], edgePx: Int, frames: Int, fonts: [String], files: [String], standIn: String? = nil
        ) {
            self.pxPerUnit = pxPerUnit
            self.originPx = originPx
            self.edgePx = edgePx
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

        /// Whether the loop can be played: one second of 30 frames, a font for each, a positive finite scale, a tile and an origin.
        public var isUsable: Bool {
            let complete: Bool = frames == DrawnFigureLanes.framesPerSecond && fonts.count == frames && files.count == frames
            return complete && !fonts.contains("") && pxPerUnit.isFinite && pxPerUnit > 0 && edgePx > 0 && origin != nil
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
}

/// Whether the drawn figure moves or stays a still (the widget animation plan's fallbacks, docs/plans/2026-11-02-widget-animation-
/// plan.md: motion only on a full-colour Home Screen, small or medium).
public enum DrawnFigureMotion {

    /// What the widget's environment says, read by its view (`widgetFamily`, `widgetRenderingMode`, `isLuminanceReduced`,
    /// `accessibilityReduceMotion`, `showsWidgetContainerBackground`). Free of SwiftUI so it can be tested anywhere.
    public struct Environment: Sendable, Equatable {
        public enum Family: Sendable, Equatable { case systemSmall, systemMedium, other }

        public var family: Family
        /// `widgetRenderingMode == .fullColor`: tinted and clear Home Screens (accented), the Lock Screen and StandBy at night
        /// (vibrant) are drawn in one ink, which a picture tile cannot take.
        public var fullColor: Bool
        /// `isLuminanceReduced`: Always-On, where the system performs no animation.
        public var luminanceReduced: Bool
        public var reduceMotion: Bool
        /// `showsWidgetContainerBackground`: false in StandBy, which removes the background and scales the widget up.
        public var showsContainerBackground: Bool

        public init(
            family: Family = .systemSmall, fullColor: Bool = true, luminanceReduced: Bool = false, reduceMotion: Bool = false,
            showsContainerBackground: Bool = true
        ) {
            self.family = family
            self.fullColor = fullColor
            self.luminanceReduced = luminanceReduced
            self.reduceMotion = reduceMotion
            self.showsContainerBackground = showsContainerBackground
        }

        /// A small full-colour Home Screen widget, nothing reduced: where a loop plays.
        public static let homeScreen = Environment()
    }

    /// Why the still is drawn.
    public enum Still: Sendable, Equatable {
        /// The drawing has no loop (seated, kneeling, yawning).
        case noLoop(DrawnFigureDrawing)
        /// The figure is sketched (today is not known): the still is drawn colourless and faded, which a tile cannot be.
        case sketch
        case reduceMotion
        case luminanceReduced
        case notFullColor
        case noContainerBackground
        case family
    }

    public enum Decision: Sendable, Equatable {
        case play(DrawnFigureLoopName)
        case still(Still)
    }

    /// The loop `drawing` plays in `environment`, or why the still is drawn. The environment is asked first, so a widget that
    /// cannot move says why whatever its drawing.
    public static func decide(drawing: DrawnFigureDrawing, figureSketch: Bool, environment: Environment) -> Decision {
        if environment.reduceMotion { return .still(.reduceMotion) }
        if environment.luminanceReduced { return .still(.luminanceReduced) }
        if !environment.fullColor { return .still(.notFullColor) }
        if !environment.showsContainerBackground { return .still(.noContainerBackground) }
        if environment.family == .other { return .still(.family) }
        if figureSketch { return .still(.sketch) }
        guard let loop = drawing.loop else { return .still(.noLoop(drawing)) }
        return .play(loop)
    }

    /// The decision for a scene: its drawing (`DrawnFigureDrawing(parameters:)`) and whether its figure is sketched.
    public static func decide(parameters: SceneParameters, environment: Environment) -> Decision {
        decide(
            drawing: DrawnFigureDrawing(parameters: parameters), figureSketch: parameters.sketch.contains(.figureSketch),
            environment: environment
        )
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
