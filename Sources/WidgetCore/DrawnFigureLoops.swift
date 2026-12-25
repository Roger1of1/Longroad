import Foundation
import VitalsCore

/// The drawn-figure widget's moving loops (18 November 2026, D-UI-21; Roger, after TestFlight 1826.2: "手机桌面上的
/// widget完全不在动"): where a drawing has a baked loop, the Internal and Beta builds' drawn-figure widget plays it on
/// the Home Screen with the timer-font technique (`examples/widget-animation-mvp/`) at the still's place, and the still
/// everywhere else. Since 20 November 2026 (the outside review's W-1) a loop plays on relay lanes as the sequences do
/// (`DrawnFigureSequenceLanes`): its drawn second twice over two seconds at 10 frames a second, 20 lanes and 60 timers, where the
/// exclusive lanes of the October MVP (60 lanes each open exactly 1/30 s, every frame change two shutters meeting in one instant)
/// had 180 and flickered on Roger's phone. The loops are baked from drawn frames by `tools/widget-bake/bake.sh --drawn` into
/// `Widget/DrawnFigure/` (`drawn-loops.json` and its fonts).
///
/// Since the night of 18 November 2026 (Roger, after TestFlight 1953.2: "widget还是没动 … 只要让widget动起来我看到效果") every one of
/// the six drawings has a loop name, so each moves as soon as the table carries its loop; until then that drawing keeps its
/// still and the widget's diagnostic line says so.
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

    // The fonts' names come only from the table (`Clip.fonts`): WidgetCore is built into every configuration, and the loop
    // fonts' prefix is a Release harness needle (tools/check-release-harness.sh), so no font name is spelled out here. The
    // tests check the bake's naming (DrawnFigureLoopsTests).
}

/// The drawn prototype's multi-second sequences (19 November 2026; Roger, after TestFlight 1970.2: the one-second walk loop
/// moved, sharp, "但是没有动作变化", and "确保我醒来能看到一个至少有两个动作变化，不卡能动的widget"): L seconds at F frames a second
/// (`DrawnFigureSequenceLanes`), so the figure changes what it does, not only how it steps. Baked by tools/widget-bake/drawn_bake.py
/// (`bake --sequences`) into the loops' table (`DrawnFigureLoops.sequences`) from the drawn sequences
/// (tools/widget-bake/drawn-sequences/); the bake can also cut one together from the drawn loops, and the table then says so
/// (`Clip.assembledFromLoops`).
public enum DrawnFigureSequenceName: String, Sendable, CaseIterable, Hashable {
    /// Sequence A, ten seconds: walk, stop, stretch. For the fine stand and the motion test (the fine walk's too until 25 December 2026).
    case walkStopStretch
    /// Sequence B, six seconds: the tired yawn, standing. For the tired drawings (the standing and the seated yawn: in this MVP the
    /// seated one stands up to yawn).
    case tiredYawn
}

/// The probes (23 November 2026; tools/widget-bake/drawn_bake.py's `PROBES`): clips no drawing plays, only the motion test's
/// medium size, beside the clip they are a variant of, so Roger can compare them on his phone. The table holds them under
/// `probes`; a table without them plays as before.
public enum DrawnFigureProbeName: String, Sendable, CaseIterable, Hashable {
    /// The seated loop at 15 fps (its drawn second twice on 30 relay lanes, a frame of lag tolerated is 67 ms), beside the seated
    /// loop at 10 fps ("10 fps" and "15 fps" under them).
    case seated15
}

extension DrawnFigureDrawing {
    /// The sequence this drawing plays where one can (19 November 2026): the fine stand sequence A, the tired yawns sequence B; the
    /// walk, the seat and the knees none (they keep their loops).
    ///
    /// The walk had sequence A too until 25 December 2026 (D-UI-25). The sequence walks, stops and stretches: he stands still for 3.5 of
    /// every 10 seconds, and a person who looks up in one of them sees a widget that does not move. By day he walks now
    /// (`SceneParameters.walkingByDay(focusActive:)`), so his walk is the loop that never stops, and his 20 lanes are a fifth of the
    /// sequence's 100.
    public var sequence: DrawnFigureSequenceName? {
        switch self {
        case .standing: .walkStopStretch
        case .standingYawn, .seatedYawn: .tiredYawn
        case .walking, .seated, .knees: nil
        }
    }

    /// The loop this drawing plays where it may move: each drawing its own (walking the walk, standing the stand, the yawns,
    /// the seat and the knees theirs). Whether it can play is the table's (`DrawnFigureLoops.availability(_:sampled:isRegistered:)`).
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

/// The loops' table, `drawn-loops.json` in the widget's bundle (written by tools/widget-bake/drawn_bake.py): its loops and its
/// sequences, each a relay clip (`Clip`). Unknown fields are ignored, so the bake can add to it; an entry that cannot be read is
/// left out and named (`unreadable`), so one bad entry does not stop the others (the review's W-18).
public struct DrawnFigureLoops: Sendable, Equatable, Decodable {
    public static let format = "longroad-drawn-loops"
    /// 2 since 20 November 2026: the loops are relay clips like the sequences, and the table has no `fps`, `lanes` or blink
    /// shutter of its own (drawn_bake.py's VERSION). A table of version 1 (the exclusive lanes) is refused (`isReadable`).
    public static let version = 2
    /// The oldest version this reader plays.
    public static let oldestReadable = 2

    /// A loop or a sequence (19 November 2026; the loops since 20 November): `seconds` (L) at `fps` (F), played by `lanes` (F L)
    /// relay lanes, one font each (lane i's holds frames i - 1 and i, `DrawnFigureSequenceLanes`), shuttered by `pulseFont` (the
    /// em square once every L seconds), on a `widthPx` x `heightPx` tile (not a square: the figure is tall; never wider than high,
    /// so the em square covers it) baked at `scale` pixels a point, its pictures baked for two copies laid on each other (two
    /// lanes draw every moment). A loop is its drawn second twice: L = 2 (`DrawnFigureSequenceLanes.loopSeconds`). A drawn pack
    /// (`ages`, 28 November 2026) is a loop of 2 or 3 s: everything that plays a clip reads its period from the clip (`seconds`,
    /// `lanes`, its own `pulseFont`), never from `loopSeconds`.
    public struct Clip: Sendable, Equatable, Decodable, DrawnFigureTiledPicture {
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
        /// table baked before the relay lanes (19 November 2026), whose clips are then refused (`isUsable`).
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

        /// The font every lane's two shutters draw (`pulseFont`; empty only where the clip is not usable).
        public var shutterFont: String { pulseFont ?? "" }

        /// Every PostScript name the clip plays with, its pulse shutter's last.
        public var fontNames: [String] { fonts + [shutterFont] }

        /// The names the widget asks CoreText about before it plays the clip (the review's W-5: every name of every clip, 343
        /// fonts, was created once per widget process to see whether it is registered): the first, the middle and the last lane's
        /// font and the shutter. The release harness checks that every font the table names is bundled and registered
        /// (tools/check-release-harness.sh), so a sample tells a bundle that registers the fonts from one that does not.
        public var sampledFontNames: [String] {
            guard !fonts.isEmpty else { return [shutterFont] }
            var names: [String] = []
            for name in [fonts[0], fonts[fonts.count / 2], fonts[fonts.count - 1], shutterFont] where !names.contains(name) {
                names.append(name)
            }
            return names
        }

        // Its origin, natural size and size fitting a box: `DrawnFigureTiledPicture` (DrawnFigureCycle.swift), a cycle's too.
    }

    public let format: String
    public let version: Int
    /// The loops, keyed by `DrawnFigureLoopName`.
    public let loops: [String: Clip]
    /// The sequences (19 November 2026), keyed by `DrawnFigureSequenceName`; nil in a table baked before them.
    public let sequences: [String: Clip]?
    /// The probes (23 November 2026), keyed by `DrawnFigureProbeName`; nil in a table baked before them.
    public let probes: [String: Clip]?
    /// The drawn packs (28 November 2026, `DrawnFigurePack`, `DrawnFigurePlays`): each age's clips keyed by action name (open:
    /// any name the bake writes); nil in a table baked before them, which plays exactly as before. Read leniently (`ByAgeEntry`).
    public let ages: [FigureAgeLevel: [DrawnFigureAction: Clip]]?
    /// The cycles (2 December 2026, `DrawnFigureCycle`): each age's periods that rest and act, keyed by an action name of the
    /// packs' namespace (`idleTiredSeat`); nil in a table baked before them, which plays exactly as before. Read leniently, as
    /// `ages`. An optional key, as `probes` and `ages` were: the table's version stays 2.
    public let cycles: [FigureAgeLevel: [DrawnFigureAction: DrawnFigureCycle]]?
    /// The entries the file has that could not be read as a clip or a cycle (`loops.<name>`, `sequences.<name>`,
    /// `probes.<name>`, `ages.<age>.<action>`, `cycles.<age>.<action>`), sorted: left out, the others play (the widget logs
    /// them).
    public let unreadable: [String]

    public init(
        format: String = DrawnFigureLoops.format, version: Int = DrawnFigureLoops.version, loops: [String: Clip],
        sequences: [String: Clip]? = nil, probes: [String: Clip]? = nil,
        ages: [FigureAgeLevel: [DrawnFigureAction: Clip]]? = nil,
        cycles: [FigureAgeLevel: [DrawnFigureAction: DrawnFigureCycle]]? = nil, unreadable: [String] = []
    ) {
        self.format = format
        self.version = version
        self.loops = loops
        self.sequences = sequences
        self.probes = probes
        self.ages = ages
        self.cycles = cycles
        self.unreadable = unreadable
    }

    private enum CodingKeys: String, CodingKey {
        case format, version, loops, sequences, probes, ages, cycles
    }

    /// One entry of `loops` or `sequences`, nil where it cannot be read as a clip.
    private struct Entry: Decodable {
        let clip: Clip?

        init(from decoder: any Decoder) throws {
            clip = try? Clip(from: decoder)
        }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let loopEntries: [String: Entry] = try container.decodeIfPresent([String: Entry].self, forKey: .loops) ?? [:]
        let sequenceEntries: [String: Entry]? = try container.decodeIfPresent([String: Entry].self, forKey: .sequences)
        let probeEntries: [String: Entry]? = try? container.decodeIfPresent([String: Entry].self, forKey: .probes)
        let ageEntries: ByAgeEntry<Clip>? = try? container.decodeIfPresent(ByAgeEntry<Clip>.self, forKey: .ages)
        let cycleEntries: ByAgeEntry<DrawnFigureCycle>? = try? container.decodeIfPresent(
            ByAgeEntry<DrawnFigureCycle>.self, forKey: .cycles
        )
        let badLoops: [String] = loopEntries.filter { $0.value.clip == nil }.map { "loops." + $0.key }
        let badSequences: [String] = (sequenceEntries ?? [:]).filter { $0.value.clip == nil }.map { "sequences." + $0.key }
        let badProbes: [String] = (probeEntries ?? [:]).filter { $0.value.clip == nil }.map { "probes." + $0.key }
        self.format = try container.decode(String.self, forKey: .format)
        self.version = try container.decode(Int.self, forKey: .version)
        self.loops = loopEntries.compactMapValues(\.clip)
        self.sequences = sequenceEntries?.compactMapValues(\.clip)
        self.probes = probeEntries?.compactMapValues(\.clip)
        self.ages = ageEntries?.clips
        self.cycles = cycleEntries?.clips
        let badAges: [String] = (ageEntries?.unreadable ?? []).map { "ages." + $0 }
        let badCycles: [String] = (cycleEntries?.unreadable ?? []).map { "cycles." + $0 }
        self.unreadable = (badLoops + badSequences + badProbes + badAges + badCycles).sorted()
    }

    /// The table in `data` (the JSON file's bytes).
    public static func decode(_ data: Data) throws -> DrawnFigureLoops {
        try JSONDecoder().decode(DrawnFigureLoops.self, from: data)
    }

    /// A table this reader plays: the format and a version it knows (relay clips, `oldestReadable` on).
    public var isReadable: Bool {
        format == Self.format && version >= Self.oldestReadable && version <= Self.version
    }

    /// The loop named `name`, when the table is readable and the loop usable; nil otherwise (the still is drawn).
    public func loop(_ name: DrawnFigureLoopName) -> Clip? {
        guard isReadable, let loop = loops[name.rawValue], loop.isUsable else { return nil }
        return loop
    }

    /// The sequence named `name`, when the table is readable and the sequence usable; nil otherwise.
    public func sequence(_ name: DrawnFigureSequenceName) -> Clip? {
        guard isReadable, let sequence = sequences?[name.rawValue], sequence.isUsable else { return nil }
        return sequence
    }

    /// The probe named `name`, when the table is readable and the probe usable; nil otherwise (the motion test then shows the
    /// clip it is a variant of alone).
    public func probe(_ name: DrawnFigureProbeName) -> Clip? {
        guard isReadable, let probe = probes?[name.rawValue], probe.isUsable else { return nil }
        return probe
    }

    /// The tile the motion test lays its figure on, from this table alone (26 November 2026): sequence A's, else the walk
    /// loop's, the clips `DrawnFigureMotion.motionTest` plays, in that order; nil when the table has neither. Where the test
    /// draws the walking still (its first seconds, Reduce Motion, the kill switch) the still stands at this tile's place and
    /// scale, so it is where the moving figure will be, and no font is asked about: a still needs none, and asking CoreText
    /// for a clip's fonts is work a cold start should not do before its first picture.
    public var motionTestTile: Clip? {
        sequence(.walkStopStretch) ?? loop(.walk)
    }

    /// Whether the probe `name` can play from this table (as `availability(_:sampled:isRegistered:)` for a loop).
    public func availability(
        _ name: DrawnFigureProbeName, sampled: Bool = false, isRegistered: (String) -> Bool
    ) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        return Self.availability(of: probe(name), sampled: sampled, isRegistered: isRegistered)
    }

    /// Every PostScript name the loop `name` plays with, the shutter's last: what must be registered before it can play.
    public func fontNames(_ name: DrawnFigureLoopName) -> [String] {
        loop(name)?.fontNames ?? []
    }

    /// Every PostScript name the sequence `name` plays with, its pulse shutter's last.
    public func fontNames(_ name: DrawnFigureSequenceName) -> [String] {
        sequence(name)?.fontNames ?? []
    }

    /// Whether the loop `name` can play from this table, `isRegistered` saying whether a PostScript name is a registered font
    /// (the widget asks CoreText): `.ready`, or why not. `sampled`: only `Clip.sampledFontNames` are asked about (the widget's
    /// way), else every one.
    public func availability(
        _ name: DrawnFigureLoopName, sampled: Bool = false, isRegistered: (String) -> Bool
    ) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        return Self.availability(of: loop(name), sampled: sampled, isRegistered: isRegistered)
    }

    /// Whether the sequence `name` can play from this table (as `availability(_:sampled:isRegistered:)` for a loop).
    public func availability(
        _ name: DrawnFigureSequenceName, sampled: Bool = false, isRegistered: (String) -> Bool
    ) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        return Self.availability(of: sequence(name), sampled: sampled, isRegistered: isRegistered)
    }

    static func availability(
        of clip: Clip?, sampled: Bool, isRegistered: (String) -> Bool
    ) -> DrawnFigureMotion.Availability {
        guard let clip else { return .notInTable }
        let names: [String] = sampled ? clip.sampledFontNames : clip.fontNames
        let missing: Int = names.filter { !isRegistered($0) }.count
        return missing == 0 ? .ready : .fontsMissing(missing)
    }
}

/// A clip's tile on screen (18 November 2026; Roger, after TestFlight 1962.2: the motion test moved on his iPhone 17 Pro, a 3x
/// screen, "但是清晰度感觉差（模糊）"). The bake lays `scale` tile pixels on a point of the 170 pt reference (3 since that night;
/// tools/widget-bake/drawn_bake.py), so a tile drawn `widthPx / scale` points wide puts one tile pixel on one device pixel of a
/// 3x screen. Drawn larger, the renderer stretches its pixels and the figure goes soft: the motion test drew the 2x walk tile (134
/// px) about 119 pt on a side, 2.7 device pixels a tile pixel, and the prototype at the still's scale 1.5. So a tile is never drawn
/// larger than its natural size, only smaller where there is less room (`Clip.size(fittingWidth:height:)`), and the motion test
/// puts its corner on the pixel grid (`snapped(_:displayScale:)`). Pure arithmetic, tested anywhere.
public enum DrawnFigureTile {
    /// The scale the clips are baked at: tile pixels per point, a 3x screen's (drawn_bake.py's `SCALE`).
    public static let bakedScale = 3

    /// Device pixels each tile pixel covers when a tile `pixels` wide is drawn `points` wide on a screen of `displayScale`
    /// pixels a point: 1 is pixel for pixel, less is scaled down (still sharp), more is stretched (soft). Zero for an empty tile.
    public static func devicePixelsPerTilePixel(points: Double, pixels: Int, displayScale: Double) -> Double {
        guard pixels > 0 else { return 0 }
        return points * displayScale / Double(pixels)
    }

    /// `points` on the screen's pixel grid: the nearest whole device pixel at `displayScale` pixels a point (unchanged for a scale
    /// that is not positive), so a tile drawn at its natural size lays its pixels on the screen's rather than between them.
    public static func snapped(_ points: Double, displayScale: Double) -> Double {
        guard displayScale.isFinite, displayScale > 0, points.isFinite else { return points }
        return (points * displayScale).rounded() / displayScale
    }
}

/// Whether the drawn figure moves or stays a still. Since the night of 18 November 2026 (Roger, after TestFlight 1953.2: the widget
/// still did not move on his phone) the clip plays in every Home Screen style, full colour and the accented tinted and clear
/// styles alike (there the widget inks it in one colour, as SceneRendering inks the still), in StandBy, under Low Power Mode,
/// over a sketched figure and over a placeholder (Roger, 20 November 2026, on the outside review's W-3: "w3不要停，别管低电量":
/// keep it moving). The still stays only for the kill switch (`switchedOff`, the review's W-4), Reduce Motion, Always-On (the
/// system dims the screen and stops animating: a frozen lane could show no figure at all), a family the prototype does not
/// offer, and a clip the bundle cannot play (`Availability`).
public enum DrawnFigureMotion {

    /// What the widget's environment says, read by its view (`widgetFamily`, `widgetRenderingMode`, `isLuminanceReduced`,
    /// `accessibilityReduceMotion`, `showsWidgetContainerBackground`, Low Power Mode from `ProcessInfo`, and the kill switch from
    /// the App Group). Free of SwiftUI so it can be tested anywhere.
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
        /// `showsWidgetContainerBackground`: false in StandBy, which removes the background and scales the widget up. Not a reason
        /// for the still (Roger, 20 November 2026), said on the diagnostic line.
        public var showsContainerBackground: Bool
        /// Low Power Mode (`ProcessInfo.isLowPowerModeEnabled` when the entry was drawn): not a reason for the still (Roger, 20
        /// November 2026), said on the diagnostic line because the system may slow its timers.
        public var lowPower: Bool
        /// The kill switch (the review's W-4): the beta builds' Settings row that turns the moving figure off, read from the App
        /// Group before anything else, so a figure that misbehaves on a tester's phone can be stopped without a new build.
        public var switchedOff: Bool

        public init(
            family: Family = .systemSmall, rendering: Rendering = .fullColor, luminanceReduced: Bool = false,
            reduceMotion: Bool = false, showsContainerBackground: Bool = true, lowPower: Bool = false, switchedOff: Bool = false
        ) {
            self.family = family
            self.rendering = rendering
            self.luminanceReduced = luminanceReduced
            self.reduceMotion = reduceMotion
            self.showsContainerBackground = showsContainerBackground
            self.lowPower = lowPower
            self.switchedOff = switchedOff
        }

        /// A small full-colour Home Screen widget, nothing reduced: where a clip plays.
        public static let homeScreen = Environment()
    }

    /// Why the still is drawn.
    public enum Still: Sendable, Equatable {
        /// The kill switch is on (the beta builds' Settings).
        case switchedOff
        case reduceMotion
        case luminanceReduced
        case family
        /// The loops' table has no usable loop of this name (its frames are not made yet).
        case noLoop(DrawnFigureLoopName)
        /// The loops' table is missing or cannot be read.
        case noTable
        /// This many of the loop's fonts (of those asked about: `Clip.sampledFontNames`) are not registered (the widget's
        /// `UIAppFonts`).
        case fontsMissing(DrawnFigureLoopName, count: Int)
        /// The first seconds of a timeline the widget has not drawn moving yet (23 November 2026; Roger, TestFlight 2062.2: "一开始
        /// 下载进去会黑屏，卡住好几秒才正常"): the still, one picture and no timers, while the system prepares the moving entry that
        /// follows (`DrawnFigureTimeline.warmUp`). Never a renewal's.
        case startingUp
        /// The pack (28 November 2026, `DrawnFigurePack`) is not in the table (only where the table was asked after it said it
        /// held the pack; a pack missing from the table otherwise leaves today's choice).
        case noPack(DrawnFigurePack)
        /// This many of the pack's fonts (of those asked about) are not registered.
        case packFontsMissing(DrawnFigurePack, count: Int)
        /// The cycle (2 December 2026, `DrawnFigureCycle`) is not in the table, or cannot be played from it.
        case noCycle(DrawnFigurePack)
        /// This many of the cycle's fonts (of those asked about) are not registered.
        case cycleFontsMissing(DrawnFigurePack, count: Int)
    }

    public enum Decision: Sendable, Equatable {
        case play(DrawnFigureLoopName)
        /// A multi-second sequence plays (19 November 2026), where the drawing has one the bundle can play.
        case playSequence(DrawnFigureSequenceName)
        /// A drawn pack plays (28 November 2026, `DrawnFigurePlays`): an age's action, such as the grown-up's walk or the child's run.
        case playPack(DrawnFigurePack)
        /// A cycle plays (2 December 2026, `DrawnFigureCycle`): an age's period that rests and acts, such as the tired seated
        /// child's.
        case playCycle(DrawnFigurePack)
        case still(Still)

        /// Something moves: every decision but a still.
        public var plays: Bool {
            if case .still = self { return false }
            return true
        }
    }

    /// Whether the bundle can play a clip: its table, the clip in it and its fonts registered.
    public enum Availability: Sendable, Equatable {
        case ready
        case noTable
        case notInTable
        case fontsMissing(Int)
    }

    /// The loop `drawing` plays in `environment`, or why the environment keeps the still. The environment is asked first, so a
    /// widget that may not move says why whatever its drawing; then `resolve(_:availability:)` asks the bundle.
    public static func decide(drawing: DrawnFigureDrawing, environment: Environment) -> Decision {
        if let still = environmentStill(environment) { return .still(still) }
        return .play(drawing.loop)
    }

    /// Why `environment` keeps the still whatever the clip, or nil where a clip may play: the kill switch, Reduce Motion,
    /// Always-On and a family the prototype does not offer, in that order.
    static func environmentStill(_ environment: Environment) -> Still? {
        if environment.switchedOff { return .switchedOff }
        if environment.reduceMotion { return .reduceMotion }
        if environment.luminanceReduced { return .luminanceReduced }
        if environment.family == .other { return .family }
        return nil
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

    /// The motion test widget's decision (`Widget/DrawnFigure/MotionTestWidget.swift`): sequence A, else the walk loop, unless
    /// the bundle can play neither, in every rendering mode, StandBy and Always-On on purpose (it is a test, and its line says
    /// so); but the kill switch and Reduce Motion keep it still (the review's W-12: the Beta build carries it too, and a tester
    /// who asked for less motion gets less).
    public static func motionTest(environment: Environment, sequence: Availability, loop: Availability) -> Decision {
        if environment.switchedOff { return .still(.switchedOff) }
        if environment.reduceMotion { return .still(.reduceMotion) }
        return sequence == .ready ? .playSequence(.walkStopStretch) : resolve(.play(.walk), availability: loop)
    }

    /// Whether the motion test's entry is drawn as its first seconds' still (`Still.startingUp`, `DrawnFigureTimeline.warmUp`):
    /// an entry that starts still (a cold timeline's first one, the placeholder, the gallery's) in an environment where the test
    /// would move. The kill switch and Reduce Motion keep their own still and say so (`motionTest`). Decided before the bundle
    /// is asked about any clip (26 November 2026): the first seconds draw one picture and ask CoreText for no font, so nothing
    /// slow stands between adding the widget and its first finished picture.
    public static func motionTestStartsStill(_ startsStill: Bool, environment: Environment) -> Bool {
        startsStill && !environment.switchedOff && !environment.reduceMotion
    }
}

/// The relay lanes every clip plays on (19 November 2026 for the sequences, 20 November for the loops; tools/widget-bake/lanes.py,
/// "relay sequence", plays the same arithmetic on the baked fonts at 1 ms steps, on time, with every timer late, and a little
/// early). L seconds at F frames a second, F L lanes, one per frame. Lane `i` is open [(i - 1)/F, (i + 1)/F) of every L seconds,
/// two frames long, by two pulse shutters (the em square for seconds values 0 mod L) counting from R + (i - 1)/F and
/// R + (i + 1)/F - 1; its picture timer counts from R + i/F, so its value turns from L - 1 to 0 (mod L) at i/F, inside the window,
/// and its font draws frame i - 1 before that, frame i after it, and nothing for any other value. So at every moment exactly two
/// lanes are open and both draw the frame due (lane i from i/F, lane i + 1 until (i + 1)/F), the pictures baked so two copies give
/// the drawn frame; and each frame change is one timer's change of glyph.
///
/// Why (Roger, TestFlight 1975.2 on his iPhone 17 Pro: the motion test "闪的很严重", the prototype's yawn too): until then a lane
/// was open exactly one frame of every two seconds (the October MVP's exclusive lanes, which the loops kept until 20 November
/// 2026). Every frame change was one lane's shutter closing as the next one's opened, two timers that had to change in the same
/// instant (a blank or a double whenever one was late), and a picture timer that changed late showed a pose from two seconds
/// away. Now any timer may be up to one frame late (`lagTolerance`, 100 ms at 10 fps), each on its own: no moment is without a
/// lane and no frame shows but the one due or the one before it.
public enum DrawnFigureSequenceLanes {
    /// The clips' frame rate (drawn_bake.py's `SEQUENCE_FPS`): one frame of lag tolerated is 100 ms.
    public static let framesPerSecond = 10
    /// A loop's period (drawn_bake.py's `LOOP_SECONDS`): its drawn second twice, the shortest a pulse shutter can mask.
    public static let loopSeconds = 2
    /// The most lanes a clip may have (lanes.py's `SEQUENCE_MAX_LANES`): sequence A's 100, three timers each, the most a phone
    /// has drawn (TestFlight 1980.2). 120 until 20 November 2026 (the review's W-7): nothing longer is baked or played before a
    /// phone has shown that WidgetKit draws it.
    public static let maxLanes = 100

    /// Whether `seconds` at `fps` can be played: L at least 2 and dividing 60 (the seconds field wraps at 60), F at least 3 (a
    /// window, two frames, inside a second), F L lanes, at most `maxLanes`.
    public static func isPlayable(fps: Int, seconds: Int) -> Bool {
        fps >= 3 && seconds >= 2 && 60 % seconds == 0 && fps * seconds <= maxLanes
    }

    /// The reference every lane counts from: the start of `date`'s day (UTC) less 60 s, so every timer's date is past (none
    /// counts down), every entry's lanes are in step, and every entry and reload within the same day draws the very same timers.
    /// Until 19 November 2026 it was the entry's minute less 60 s, then the hour's: each entry whose reference moved gave all its
    /// timers new dates, which WidgetKit's change from one entry to the next may animate (Roger, TestFlight 1970.2: "有时候打开
    /// widget会闪烁"; the timers also refuse content transitions, `DrawnFigureLoopView.swift`), once an hour (the review's W-20);
    /// now once a day. A whole minute either way, so a clip's phase (L divides 60) is the same. A timer shows MM:SS in its first
    /// hour and H:MM:SS after; its last glyph is its seconds pair either way (tools/widget-bake/lanes.py, `check_timer_tail`, every
    /// value to 3 hours, sampled to 50 and sparsely to 1,000, for an entry the widget keeps on screen for weeks).
    public static func reference(for date: Date) -> Date {
        let day: Double = (date.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400
        return Date(timeIntervalSince1970: day - 60)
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
