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

/// The drawn prototype's multi-second sequences (19 November 2026; Roger, after TestFlight 1970.2: the one-second walk loop
/// moved, sharp, "但是没有动作变化", and "确保我醒来能看到一个至少有两个动作变化，不卡能动的widget"): L seconds at F frames a second
/// (`DrawnFigureSequenceLanes`), so the figure changes what it does, not only how it steps. Baked by tools/widget-bake/drawn_bake.py
/// (`bake --sequences`) into the loops' table (`DrawnFigureLoops.sequences`) from the drawn sequences
/// (tools/widget-bake/drawn-sequences/); the bake can also cut one together from the drawn loops, and the table then says so
/// (`Sequence.assembledFromLoops`).
public enum DrawnFigureSequenceName: String, Sendable, CaseIterable, Hashable {
    /// Sequence A, ten seconds: walk, stop, stretch. For the fine stand and walk, and the motion test.
    case walkStopStretch
    /// Sequence B, six seconds: the tired yawn, standing. For the tired drawings (the standing and the seated yawn: in this MVP the
    /// seated one stands up to yawn).
    case tiredYawn
}

extension DrawnFigureDrawing {
    /// The sequence this drawing plays where one can (19 November 2026): the fine walk and stand sequence A, the tired yawns
    /// sequence B; the seat and the knees none (they keep their loops).
    public var sequence: DrawnFigureSequenceName? {
        switch self {
        case .walking, .standing: .walkStopStretch
        case .standingYawn, .seatedYawn: .tiredYawn
        case .seated, .knees: nil
        }
    }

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

    /// A multi-second sequence (19 November 2026; `DrawnFigureSequenceName`): `seconds` (L) at `fps` (F), played by `lanes` (F L)
    /// relay lanes, one font each (lane i's holds frames i - 1 and i, `DrawnFigureSequenceLanes`), shuttered by `pulseFont` (the
    /// em square once every L seconds), on a `widthPx` x `heightPx` tile (not a square: the figure is tall) baked at `scale`
    /// pixels a point, its pictures baked for two copies laid on each other (two lanes draw every moment).
    public struct Sequence: Sendable, Equatable, Decodable {
        public let fps: Int
        public let seconds: Int
        public let lanes: Int
        public let frames: Int
        public let scale: Int
        public let widthPx: Int
        public let heightPx: Int
        public let pxPerUnit: Double
        /// `[x, y]`, from the tile's top-left corner.
        public let originPx: [Double]
        /// The PostScript names, lane 0 first.
        public let fonts: [String]
        public let files: [String]
        /// The pulse shutter's PostScript name and file (the em square for seconds values 0 mod L, nothing otherwise); nil in a
        /// table baked before the relay lanes (19 November 2026), whose sequences are then refused (`isUsable`).
        public let pulseFont: String?
        public let pulseFile: String?
        /// Set when the frames are a synthetic stand-in (the release harness refuses it in Internal and Beta).
        public let standIn: String?
        /// Set when the sequence is cut together from the drawn loops (real drawn frames, hard cuts), until the drawn sequence
        /// exists; the diagnostic line says so.
        public let assembledFromLoops: String?

        public init(
            fps: Int, seconds: Int, lanes: Int, frames: Int, scale: Int = DrawnFigureTile.bakedScale, widthPx: Int, heightPx: Int,
            pxPerUnit: Double, originPx: [Double], fonts: [String], files: [String], pulseFont: String?, pulseFile: String?,
            standIn: String? = nil, assembledFromLoops: String? = nil
        ) {
            self.fps = fps
            self.seconds = seconds
            self.lanes = lanes
            self.frames = frames
            self.scale = scale
            self.widthPx = widthPx
            self.heightPx = heightPx
            self.pxPerUnit = pxPerUnit
            self.originPx = originPx
            self.fonts = fonts
            self.files = files
            self.pulseFont = pulseFont
            self.pulseFile = pulseFile
            self.standIn = standIn
            self.assembledFromLoops = assembledFromLoops
        }

        /// The origin pixel, when the table gives two finite numbers.
        public var origin: (x: Double, y: Double)? {
            guard originPx.count == 2, originPx[0].isFinite, originPx[1].isFinite else { return nil }
            return (originPx[0], originPx[1])
        }

        /// Whether it can be played: a plan the relay lanes can play (`DrawnFigureSequenceLanes.isPlayable`), a lane and a font
        /// for every frame, a pulse shutter, a tile and an origin. A table baked before the relay lanes (2F lanes, no pulse) is
        /// refused, and its drawings play their loops.
        public var isUsable: Bool {
            let plan: Bool = DrawnFigureSequenceLanes.isPlayable(fps: fps, seconds: seconds)
            let complete: Bool = lanes == fps * seconds && frames == lanes && fonts.count == lanes && files.count == lanes
            let shutter: Bool = !(pulseFont ?? "").isEmpty && !(pulseFile ?? "").isEmpty
            let tile: Bool = widthPx > 0 && heightPx > 0 && scale > 0
            let placed: Bool = pxPerUnit.isFinite && pxPerUnit > 0 && tile && origin != nil
            return plan && complete && shutter && !fonts.contains("") && placed
        }

        /// The font every lane's two shutters draw (`pulseFont`; empty only where the sequence is not usable).
        public var shutterFont: String { pulseFont ?? "" }

        /// The tile's natural size (points): one tile pixel on one device pixel of a `scale`x screen, the most it is drawn at.
        public var naturalSize: (width: Double, height: Double) {
            guard scale > 0 else { return (0, 0) }
            return (Double(widthPx) / Double(scale), Double(heightPx) / Double(scale))
        }

        /// The size to draw the tile at within `width` x `height` points: the natural size, or less (the same factor both ways)
        /// where less is free; never more, so the tile is never stretched. Zero when nothing is free.
        public func size(fittingWidth width: Double, height: Double) -> (width: Double, height: Double) {
            let natural = naturalSize
            guard natural.width > 0, natural.height > 0, !width.isNaN, !height.isNaN, width > 0, height > 0 else { return (0, 0) }
            let factor: Double = min(1, width / natural.width, height / natural.height)
            return (natural.width * factor, natural.height * factor)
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
    /// The sequences (19 November 2026), keyed by `DrawnFigureSequenceName`; nil in a table baked before them.
    public let sequences: [String: Sequence]?

    public init(
        format: String = DrawnFigureLoops.format, version: Int = DrawnFigureLoops.version, fps: Int = DrawnFigureLanes.framesPerSecond,
        lanes: Int = DrawnFigureLanes.count, blinkFont: String, blinkFile: String, loops: [String: Loop],
        sequences: [String: Sequence]? = nil
    ) {
        self.format = format
        self.version = version
        self.fps = fps
        self.lanes = lanes
        self.blinkFont = blinkFont
        self.blinkFile = blinkFile
        self.loops = loops
        self.sequences = sequences
    }

    /// The sequence named `name`, when the table is readable and the sequence usable; nil otherwise.
    public func sequence(_ name: DrawnFigureSequenceName) -> Sequence? {
        guard isReadable, let sequence = sequences?[name.rawValue], sequence.isUsable else { return nil }
        return sequence
    }

    /// Every PostScript name the sequence `name` plays with, its pulse shutter's last.
    public func fontNames(_ name: DrawnFigureSequenceName) -> [String] {
        guard let sequence = sequence(name) else { return [] }
        return sequence.fonts + [sequence.shutterFont]
    }

    /// Whether the sequence `name` can play from this table (`availability(_:isRegistered:)` for a loop).
    public func availability(_ name: DrawnFigureSequenceName, isRegistered: (String) -> Bool) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        guard sequence(name) != nil else { return .notInTable }
        let missing: Int = fontNames(name).filter { !isRegistered($0) }.count
        return missing == 0 ? .ready : .fontsMissing(missing)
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
        /// A multi-second sequence plays (19 November 2026), where the drawing has one the bundle can play.
        case playSequence(DrawnFigureSequenceName)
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

    /// `decision` with what the bundle holds for `drawing` (19 November 2026): where a loop would play and the drawing has a
    /// sequence the bundle can play (`sequence`), the sequence; otherwise as `resolve(_:availability:)` with the loop's
    /// availability (`loop`), so a sequence that cannot play leaves the loop, not the still. A still stays as it is.
    public static func resolve(
        _ decision: Decision, drawing: DrawnFigureDrawing, sequence: Availability, loop: Availability
    ) -> Decision {
        guard case .play = decision else { return decision }
        if let name = drawing.sequence, sequence == .ready { return .playSequence(name) }
        return resolve(decision, availability: loop)
    }

    /// The motion test widget's decision (`Widget/DrawnFigure/MotionTestWidget.swift`): the walk whatever the environment, unless
    /// the bundle cannot play it.
    public static func motionTest(availability: Availability) -> Decision {
        resolve(.play(.walk), availability: availability)
    }

    /// The motion test's decision since 19 November 2026: sequence A whatever the environment, else the walk loop (as
    /// `motionTest(availability:)`), unless the bundle can play neither.
    public static func motionTest(sequence: Availability, loop: Availability) -> Decision {
        sequence == .ready ? .playSequence(.walkStopStretch) : motionTest(availability: loop)
    }
}

/// The exclusive lane scheme's dates (the MVP's `FigureOverlayAnimation`, `RunnerTiming`; tools/widget-bake/lanes.py simulates
/// the same arithmetic on the baked fonts): 60 lanes over two seconds, lane `i` showing frame `i` mod 30 through two shutters, so
/// exactly one lane is open at any moment and the loop plays at 30 frames a second with no timer of the widget's own. A timer
/// glyph shows the seconds counted up from its date; the shutter font draws its square on even seconds.
public enum DrawnFigureLanes {
    public static let framesPerSecond = 30
    public static let count = 60

    /// The reference every lane counts from: the start of `date`'s hour less 60 s, so every timer's date is past (none counts
    /// down), every entry's lanes are in step, and every entry and reload within the same hour draws the very same timers. Until
    /// 19 November 2026 it was the entry's minute less 60 s: each new entry (the prototype's timeline, every reload) then gave all
    /// its timers new dates, which WidgetKit's change from one entry to the next may animate (Roger, TestFlight 1970.2: "有时候打开
    /// widget会闪烁"; the timers also refuse content transitions now, `DrawnFigureLoopView`). A whole minute either way, so a loop's
    /// or a sequence's phase (L divides 60) is the same. A timer shows MM:SS in its first hour and H:MM:SS after; its last glyph
    /// is its seconds pair either way (tools/widget-bake/lanes.py, `check_timer_tail`, to 50 hours).
    public static func reference(for date: Date) -> Date {
        let hour: Double = (date.timeIntervalSince1970 / 3_600).rounded(.down) * 3_600
        return Date(timeIntervalSince1970: hour - 60)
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

/// A sequence's relay lanes (19 November 2026; tools/widget-bake/lanes.py, "relay sequence", plays the same arithmetic on the baked
/// fonts at 1 ms steps, on time and with every timer late). L seconds at F frames a second, F L lanes, one per frame. Lane `i`
/// is open [(i - 1)/F, (i + 1)/F) of every L seconds, two frames long, by two pulse shutters (the em square for seconds values
/// 0 mod L) counting from R + (i - 1)/F and R + (i + 1)/F - 1; its picture timer counts from R + i/F, so its value turns from
/// L - 1 to 0 (mod L) at i/F, inside the window, and its font draws frame i - 1 before that, frame i after it, and nothing for
/// any other value. So at every moment exactly two lanes are open and both draw the frame due (lane i from i/F, lane i + 1 until
/// (i + 1)/F), the pictures baked so two copies give the drawn frame; and each frame change is one timer's change of glyph.
///
/// Why (Roger, TestFlight 1975.2 on his iPhone 17 Pro: the motion test "闪的很严重", the prototype's yawn too): until then a lane
/// was open exactly one frame of every two seconds and its font held the frames two seconds apart, chosen by its picture
/// timer's seconds value. Every frame change was one lane's shutter closing as the next one's opened, two timers that had to
/// change in the same instant (a blank or a double whenever one was late), and a picture timer that changed late showed a pose
/// from two seconds away. Now any timer may be up to one frame late (`lagTolerance`, 100 ms at 10 fps), each on its own: no
/// moment is without a lane and no frame shows but the one due or the one before it.
public enum DrawnFigureSequenceLanes {
    /// The sequences' frame rate (drawn_bake.py's `SEQUENCE_FPS`): one frame of lag tolerated is 100 ms.
    public static let framesPerSecond = 10
    /// The most lanes a sequence may have (lanes.py's `SEQUENCE_MAX_LANES`): three timers each.
    public static let maxLanes = 120

    /// Whether `seconds` at `fps` can be played: L at least 2 and dividing 60 (the seconds field wraps at 60), F at least 3 (a
    /// window, two frames, inside a second), F L lanes, at most `maxLanes`.
    public static func isPlayable(fps: Int, seconds: Int) -> Bool {
        fps >= 3 && seconds >= 2 && 60 % seconds == 0 && fps * seconds <= maxLanes
    }

    /// How late (seconds) every timer may change, each on its own, before a moment can lack a lane or show a frame other than the
    /// one due or the one before it: one frame.
    public static func lagTolerance(fps: Int) -> Double {
        fps > 0 ? 1 / Double(fps) : 0
    }

    /// Lane `lane`'s three dates at `fps`: its picture's timer (R + i/F) and its two shutters (R + (i - 1)/F and
    /// R + (i + 1)/F - 1).
    public static func dates(lane: Int, fps: Int, reference: Date) -> (picture: Date, opens: Date, closes: Date) {
        let step: Double = 1 / Double(fps)
        let i = Double(lane)
        return (
            reference.addingTimeInterval(i * step), reference.addingTimeInterval((i - 1) * step),
            reference.addingTimeInterval((i + 1) * step - 1)
        )
    }

    /// Whether a pulse shutter of period `seconds` counting from `date` shows its square at `now`: the whole seconds since `date`
    /// are 0 mod L.
    public static func pulseOpen(at now: Date, countingFrom date: Date, seconds: Int) -> Bool {
        seconds > 0 && secondsShown(at: now, countingFrom: date) % seconds == 0
    }

    /// Whether lane `lane` of a sequence of `seconds` at `fps` is open at `now`: both its shutters show their square.
    public static func isOpen(lane: Int, fps: Int, seconds: Int, at now: Date, reference: Date) -> Bool {
        let window = dates(lane: lane, fps: fps, reference: reference)
        return pulseOpen(at: now, countingFrom: window.opens, seconds: seconds)
            && pulseOpen(at: now, countingFrom: window.closes, seconds: seconds)
    }

    /// The seconds value (0...59) a timer counting from `date` shows at `now`.
    public static func secondsShown(at now: Date, countingFrom date: Date) -> Int {
        let whole = Int(now.timeIntervalSince(date).rounded(.down))
        return ((whole % 60) + 60) % 60
    }

    /// The picture a lane's font draws for its timer's seconds value `value` in a sequence of `seconds` (lanes.py's
    /// `sequence_glyph_for_seconds`): 0, the frame before the lane's own, for L - 1 mod L; 1, its own, for 0 mod L; nil (nothing)
    /// for any other value.
    public static func picture(forSecondsValue value: Int, seconds: Int) -> Int? {
        guard seconds > 0 else { return nil }
        let rest: Int = ((value % seconds) + seconds) % seconds
        if rest == 0 { return 1 }
        return rest == seconds - 1 ? 0 : nil
    }

    /// The two frames lane `lane`'s font holds: the one before its own, and its own.
    public static func frames(lane: Int, fps: Int, seconds: Int) -> [Int] {
        let count: Int = max(fps * seconds, 1)
        return [((lane - 1) % count + count) % count, lane]
    }

    /// The frame lane `lane` draws at `now` (its picture timer's seconds value through its font), whether or not it is open; nil
    /// where its font draws nothing.
    public static func frameDrawn(lane: Int, fps: Int, seconds: Int, at now: Date, reference: Date) -> Int? {
        let value: Int = secondsShown(at: now, countingFrom: dates(lane: lane, fps: fps, reference: reference).picture)
        guard let picture = picture(forSecondsValue: value, seconds: seconds) else { return nil }
        return frames(lane: lane, fps: fps, seconds: seconds)[picture]
    }

    /// The frame due `now`: F t mod F L, t the seconds since `reference`.
    public static func frameDue(fps: Int, seconds: Int, at now: Date, reference: Date) -> Int {
        let ticks = Int((now.timeIntervalSince(reference) * Double(fps)).rounded(.down))
        let count: Int = fps * seconds
        return ((ticks % count) + count) % count
    }
}
