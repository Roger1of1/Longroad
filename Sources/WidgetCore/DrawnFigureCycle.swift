import Foundation
import VitalsCore

/// A drawn cycle (2 December 2026; Roger: "主要是现在把微静的很僵硬的动态问题改掉"): a period of 20, 30 or 60 seconds that rests and
/// acts, for the idle states. Sitting or standing, the drawn widget played a one- or two-second loop for hours, which looks
/// stiff; a cycle holds one picture most of the period and acts now and then. Since the night of 2 to 3 December 2026 its
/// moves come from the moves table the app plays too (tools/drawn-moves/moves.json; Roger: the figure should change every few
/// seconds, "每隔几秒都要变两下", composed from reusable packs), drawn as the app's `SceneIdleTimeline` draws them, in the period
/// that plays them most often (`seconds`: a shorter period plays the same lanes more often). Baked by
/// tools/widget-bake/drawn_bake.py (`bake --cycles`, from tools/widget-bake/drawn-cycles/cycles.json) into the loops' table under
/// `cycles` (`DrawnFigureLoops`), keyed by age and an action name of the packs' namespace (`DrawnFigureAction`:
/// `idleTiredSeat`), never the same name as a pack.
///
/// **Why it needs hold lanes.** A minute at 10 frames a second is 600 frames, half a minute 300; on relay lanes alone
/// (`DrawnFigureSequenceLanes`) that is a lane and three timers a frame, where 100 lanes is the most a phone has drawn. So:
/// - A run of frames that all show one picture (a hold, 1.1 s or longer) plays on **hold lanes**: a plain text in a picture font
///   (no timer), masked by two **window shutters**, fonts with a square for `windowSeconds` consecutive seconds values of every
///   period (0 ..< k mod P, k at most P/2) and nothing for the others. The one counting from R + o/F shows its square from o/F,
///   the one counting from R + c/F − k until c/F, so the lane is open exactly over [o/F, c/F) of every period (`Hold`). A
///   window is at most k − `holdMarginSeconds` long and at least `holdMarginSeconds`, so every other edge of either shutter
///   lies at least that far from the window, and only the window's own two edges depend on a timer being on time.
/// - A hold [a, b) keeps the relay lanes a (into it) and b (out of it) and replaces the relay lanes between by two layers of hold
///   lanes, over [a, b − 1) and [a + 1, b), cut where a window would be too long, the two layers' cuts apart. So every moment
///   has exactly two lanes drawing the picture due, as on relay lanes.
/// - Every other frame is an ordinary relay lane of the period (`Relay`: the pulse of period P, a square for the seconds values
///   0 mod P), its pictures in chain fonts: a lane turns from value v − 1 (the frame before) to v (its own) at its frame (its
///   picture timer counts from R + i/F − v), and its font draws v + 1 as its own too; the next lane of a chain reads v + 1 and
///   v + 2, so consecutive lanes share one font and each picture is stored once; lanes with the same two pictures share one
///   value, so a move played twice is stored once. A font's values repeat every period (`values`), as its lanes open every
///   period.
///
/// The relay invariant holds over the whole period, the holds' edges included (tools/widget-bake/lanes.py plays the baked fonts
/// at 1 ms; `DrawnFigureCycleTests` plays every 10 ms): two lanes draw the picture due at every moment, and with every timer up to
/// one frame late, each on its own, no moment is blank and none shows a picture but the one due or the one before it.
///
/// The cycle's period is the clock's: R (`DrawnFigureSequenceLanes.reference(for:)`) is a whole minute and the period divides
/// 60, so frame 0 is second 0 of every minute and of every period. (The app's scene Home acted at the same second until
/// 2 December 2026; it now plays its idle moves from each glance on, SceneRendering's `SceneIdleTimeline`.)
public struct DrawnFigureCycle: Sendable, Equatable, Decodable, DrawnFigureTiledPicture {
    /// A relay lane: open [(frame − 1)/F, (frame + 1)/F) of every period, its picture timer turning from `value` − 1 to `value`
    /// of font `font` at frame/F (the frame before, then its own), and from `value` + P − 1 to `value` + P a period later.
    public struct Relay: Sendable, Equatable, Decodable {
        public let frame: Int
        public let font: Int
        public let value: Int

        public init(frame: Int, font: Int, value: Int) {
            self.frame = frame
            self.font = font
            self.value = value
        }
    }

    /// A hold lane: open [opens/F, closes/F) of every period (`closes` past `frames` for a window across the period's end),
    /// drawing font `font`'s picture for the seconds value `value` as a plain text, with no timer.
    public struct Hold: Sendable, Equatable, Decodable {
        public let opens: Int
        public let closes: Int
        public let font: Int
        public let value: Int

        public init(opens: Int, closes: Int, font: Int, value: Int) {
            self.opens = opens
            self.closes = closes
            self.font = font
            self.value = value
        }
    }

    /// The seconds field's wrap, the longest period (lanes.py's `CYCLE_SECONDS`): a cycle's period divides it.
    public static let minute = 60
    /// The periods a cycle may have (lanes.py's `CYCLE_PERIODS`, the night of 2 to 3 December 2026): divisors of 60 whose
    /// window shutter, half the period, leaves windows of several seconds.
    public static let periods: Set<Int> = [20, 30, 60]
    /// How far (seconds) every shutter edge but a hold window's own two lies from it (lanes.py's `HOLD_MARGIN_SECONDS`): a hold
    /// lane's window is at least this long and at most `windowSeconds` less this.
    public static let holdMarginSeconds = 1

    public let fps: Int
    public let seconds: Int
    public let frames: Int
    public let scale: Int
    public let widthPx: Int
    public let heightPx: Int
    public let pxPerUnit: Double
    /// `[x, y]`, from the tile's top-left corner.
    public let originPx: [Double]
    /// The chain fonts' PostScript names and files.
    public let fonts: [String]
    public let files: [String]
    /// For each chain font, the picture (0 ..< `pictures`) each seconds value 0 ... 59 draws, nil for nothing; the same every
    /// `seconds` values.
    public let values: [[Int?]]
    /// How many distinct pictures the period shows.
    public let pictures: Int
    /// The period's frames' pictures, as runs `[count, picture]` from frame 0.
    public let score: [[Int]]
    public let relays: [Relay]
    public let holds: [Hold]
    /// The relay lanes' shutter: the pulse of the period (a square for the seconds values 0 mod `seconds`).
    public let pulseFont: String
    public let pulseFile: String
    /// The hold lanes' shutter: a square for the seconds values s with s mod `seconds` in 0 ..< `windowSeconds`.
    public let windowFont: String
    public let windowFile: String
    public let windowSeconds: Int
    /// Set when the cycle is a stand-in made of drawings that were not drawn for it (the test cycle of 2 December 2026).
    public let placeholder: String?

    public init(
        fps: Int, seconds: Int = DrawnFigureCycle.minute, frames: Int, scale: Int = DrawnFigureTile.bakedScale, widthPx: Int,
        heightPx: Int, pxPerUnit: Double, originPx: [Double], fonts: [String], files: [String], values: [[Int?]], pictures: Int,
        score: [[Int]], relays: [Relay], holds: [Hold], pulseFont: String, pulseFile: String, windowFont: String,
        windowFile: String, windowSeconds: Int, placeholder: String? = nil
    ) {
        self.fps = fps
        self.seconds = seconds
        self.frames = frames
        self.scale = scale
        self.widthPx = widthPx
        self.heightPx = heightPx
        self.pxPerUnit = pxPerUnit
        self.originPx = originPx
        self.fonts = fonts
        self.files = files
        self.values = values
        self.pictures = pictures
        self.score = score
        self.relays = relays
        self.holds = holds
        self.pulseFont = pulseFont
        self.pulseFile = pulseFile
        self.windowFont = windowFont
        self.windowFile = windowFile
        self.windowSeconds = windowSeconds
        self.placeholder = placeholder
    }

    /// Every lane: the relay lanes and the hold lanes.
    public var lanes: Int { relays.count + holds.count }

    /// Every PostScript name the cycle plays with: its chain fonts, then its two shutters.
    public var fontNames: [String] { fonts + [pulseFont, windowFont] }

    /// The names the widget asks CoreText about before it plays the cycle (as `DrawnFigureLoops.Clip.sampledFontNames`): the
    /// first, the middle and the last chain font, and both shutters.
    public var sampledFontNames: [String] {
        var names: [String] = []
        let picked: [String] = fonts.isEmpty ? [] : [fonts[0], fonts[fonts.count / 2], fonts[fonts.count - 1]]
        for name in picked + [pulseFont, windowFont] where !names.contains(name) {
            names.append(name)
        }
        return names
    }

    /// The picture of every frame of the period (`score` expanded), nil where the runs do not fill exactly `frames` frames of
    /// pictures 0 ..< `pictures`.
    public var framePictures: [Int]? {
        var expanded: [Int] = []
        for run in score {
            guard run.count == 2, run[0] > 0, (0..<pictures).contains(run[1]), expanded.count + run[0] <= frames else { return nil }
            expanded += Array(repeating: run[1], count: run[0])
        }
        return expanded.count == frames ? expanded : nil
    }

    /// The picture font `font` draws for the seconds value `value`; nil for nothing or out of range.
    public func picture(font: Int, value: Int) -> Int? {
        guard values.indices.contains(font), values[font].indices.contains(value) else { return nil }
        return values[font][value]
    }

    /// Whether a hold lane's window covers frame `frame` (0 ..< `frames`) of the period.
    public func covers(_ hold: Hold, frame: Int) -> Bool {
        (hold.opens <= frame && frame < hold.closes) || (hold.opens <= frame + frames && frame + frames < hold.closes)
    }

    /// Whether it can be played: a period of `periods` at `fps`, at most `DrawnFigureSequenceLanes.maxLanes` lanes, its fonts
    /// and shutters named, a window shutter of at most half the period (so the two shutters of a window never both show
    /// outside it), a tile and an origin, and lanes that draw its score: every relay lane's two values the pictures of its frame
    /// and the one before in every period of the minute, every hold lane's value the picture of every frame of its window,
    /// every window as long as its shutter allows, every frame of the period covered by exactly two lanes, and every frame's
    /// start spanned by a lane that is open on both sides of it (so a timer late there leaves the other lane drawing: two lanes
    /// changing at one instant could leave none). A table that breaks any of it is refused, and the state's pack or drawing
    /// plays instead.
    public var isUsable: Bool {
        guard fps >= 3, Self.periods.contains(seconds), frames == fps * seconds, lanes > 0,
              lanes <= DrawnFigureSequenceLanes.maxLanes else { return false }
        let fontsNamed: Bool = !fonts.isEmpty && fonts.count == files.count && values.count == fonts.count
        let namesGiven: Bool = !fonts.contains("") && !files.contains("")
        let shuttersNamed: Bool = !pulseFont.isEmpty && !pulseFile.isEmpty && !windowFont.isEmpty && !windowFile.isEmpty
        let tile: Bool = widthPx > 0 && heightPx > 0 && scale > 0 && pxPerUnit.isFinite && pxPerUnit > 0 && origin != nil
        let shutter: Bool = windowSeconds > 2 * Self.holdMarginSeconds && 2 * windowSeconds <= seconds
        guard fontsNamed, namesGiven, shuttersNamed, tile, shutter else { return false }
        let range: Range<Int> = 0..<pictures
        for font in values {
            guard font.count == Self.minute, font.allSatisfy({ value in value.map { range.contains($0) } ?? true }) else { return false }
        }
        guard let drawn = framePictures else { return false }
        return lanesDraw(drawn)
    }

    /// Whether the lanes draw `pictures` (each frame's) on time, two lanes on every frame, a lane across every frame's start
    /// (`isUsable`).
    private func lanesDraw(_ pictures: [Int]) -> Bool {
        var cover: [Int] = Array(repeating: 0, count: frames)
        var spans: [Int] = Array(repeating: 0, count: frames)
        var seen: Set<Int> = []
        for relay in relays {
            guard (0..<frames).contains(relay.frame), seen.insert(relay.frame).inserted, (1..<seconds).contains(relay.value) else {
                return false
            }
            let before: Int = (relay.frame + frames - 1) % frames
            // The lane opens every period, its timer then a period further on: the same two pictures each time.
            for period in stride(from: 0, to: Self.minute, by: seconds) {
                guard picture(font: relay.font, value: relay.value + period) == pictures[relay.frame],
                      picture(font: relay.font, value: relay.value - 1 + period) == pictures[before]
                else { return false }
            }
            cover[before] += 1
            cover[relay.frame] += 1
            spans[relay.frame] += 1
        }
        let shortest: Int = Self.holdMarginSeconds * fps
        let longest: Int = (windowSeconds - Self.holdMarginSeconds) * fps
        for hold in holds {
            let length: Int = hold.closes - hold.opens
            guard (0..<frames).contains(hold.opens), length >= shortest, length <= longest else { return false }
            guard let drawn = picture(font: hold.font, value: hold.value) else { return false }
            for step in hold.opens..<hold.closes {
                let frame: Int = step % frames
                guard pictures[frame] == drawn else { return false }
                cover[frame] += 1
                if step > hold.opens { spans[frame] += 1 }
            }
        }
        return cover.allSatisfy { $0 == 2 } && spans.allSatisfy { $0 >= 1 }
    }

    /// The lane that draws frame `frame` as its own on time, as the font and the value its plain text shows: the relay lane at
    /// that frame, else the hold lane over it (the cold start's still, `startFrame(at:)`).
    public func address(ofFrame frame: Int) -> (font: Int, value: Int)? {
        if let relay = relays.first(where: { $0.frame == frame }) { return (relay.font, relay.value) }
        if let hold = holds.first(where: { covers($0, frame: frame) }) { return (hold.font, hold.value) }
        return nil
    }

    /// The frame this cycle shows at `date` (its moving entry's date), drawn without timers, as `DrawnFigureLoops.Clip`'s
    /// `startFrame(at:)` is for a clip: the frame due, and the font and value of the lane whose own frame it is (a relay lane's
    /// value, or the hold lane's), which the two lanes open then both draw. Nil for a cycle that cannot be played.
    public func startFrame(at date: Date) -> DrawnFigureStartFrame? {
        guard isUsable else { return nil }
        let reference: Date = DrawnFigureSequenceLanes.reference(for: date)
        let frame: Int = DrawnFigureSequenceLanes.frameDue(fps: fps, seconds: seconds, at: date, reference: reference)
        guard let address = address(ofFrame: frame), fonts.indices.contains(address.font) else { return nil }
        return DrawnFigureStartFrame(frame: frame, font: fonts[address.font], value: address.value)
    }
}

/// A cycle's lanes in time (2 December 2026; tools/widget-bake/lanes.py's `cycle_dates` and `simulate_cycle` play the same
/// arithmetic on the baked fonts): their timers' dates, whether a shutter shows its square, and which picture a lane draws. Every
/// lane counts from R, `DrawnFigureSequenceLanes.reference(for:)`, like a clip's.
public enum DrawnFigureCycleLanes {

    /// A relay lane's three dates: its picture timer (R + i/F − v, so it turns from v − 1 to v at i/F) and its two pulse
    /// shutters (R + (i − 1)/F and R + (i + 1)/F − 1 s).
    public static func dates(
        _ relay: DrawnFigureCycle.Relay, fps: Int, reference: Date
    ) -> (picture: Date, opens: Date, closes: Date) {
        let step: Double = 1 / Double(fps)
        let frame = Double(relay.frame)
        return (
            reference.addingTimeInterval(frame * step - Double(relay.value)), reference.addingTimeInterval((frame - 1) * step),
            reference.addingTimeInterval((frame + 1) * step - 1)
        )
    }

    /// A hold lane's two window shutters: R + o/F (its square appears at o/F) and R + c/F − k (its square ends at c/F).
    public static func dates(
        _ hold: DrawnFigureCycle.Hold, fps: Int, windowSeconds: Int, reference: Date
    ) -> (opens: Date, closes: Date) {
        let step: Double = 1 / Double(fps)
        return (
            reference.addingTimeInterval(Double(hold.opens) * step),
            reference.addingTimeInterval(Double(hold.closes) * step - Double(windowSeconds))
        )
    }

    /// Whether a shutter counting from `date` whose square is the seconds values s with s mod `period` in 0 ..< `square` shows
    /// it at `now` (the pulse of period P is the square of one second).
    public static func squareShown(at now: Date, countingFrom date: Date, square: Int, period: Int = DrawnFigureCycle.minute) -> Bool {
        guard period > 0 else { return false }
        return DrawnFigureSequenceLanes.secondsShown(at: now, countingFrom: date) % period < square
    }

    /// The picture relay lane `relay` draws at `now` (its picture timer's value through its font) where it is open; nil where it
    /// is shut or draws nothing.
    public static func picture(_ relay: DrawnFigureCycle.Relay, of cycle: DrawnFigureCycle, at now: Date, reference: Date) -> Int? {
        let timers = dates(relay, fps: cycle.fps, reference: reference)
        guard squareShown(at: now, countingFrom: timers.opens, square: 1, period: cycle.seconds),
              squareShown(at: now, countingFrom: timers.closes, square: 1, period: cycle.seconds) else { return nil }
        return cycle.picture(font: relay.font, value: DrawnFigureSequenceLanes.secondsShown(at: now, countingFrom: timers.picture))
    }

    /// The picture hold lane `hold` draws at `now` where it is open; nil where it is shut.
    public static func picture(_ hold: DrawnFigureCycle.Hold, of cycle: DrawnFigureCycle, at now: Date, reference: Date) -> Int? {
        let timers = dates(hold, fps: cycle.fps, windowSeconds: cycle.windowSeconds, reference: reference)
        guard squareShown(at: now, countingFrom: timers.opens, square: cycle.windowSeconds, period: cycle.seconds),
              squareShown(at: now, countingFrom: timers.closes, square: cycle.windowSeconds, period: cycle.seconds) else { return nil }
        return cycle.picture(font: hold.font, value: hold.value)
    }

    /// Every picture the cycle's open lanes draw at `now`, the relay lanes' first.
    public static func picturesDrawn(_ cycle: DrawnFigureCycle, at now: Date, reference: Date) -> [Int] {
        let relays: [Int] = cycle.relays.compactMap { picture($0, of: cycle, at: now, reference: reference) }
        let holds: [Int] = cycle.holds.compactMap { picture($0, of: cycle, at: now, reference: reference) }
        return relays + holds
    }

    /// The picture due at `now`: the score's picture of the frame due (F t mod F P).
    public static func pictureDue(_ cycle: DrawnFigureCycle, at now: Date, reference: Date) -> Int? {
        let frame: Int = DrawnFigureSequenceLanes.frameDue(fps: cycle.fps, seconds: cycle.seconds, at: now, reference: reference)
        guard let pictures = cycle.framePictures, pictures.indices.contains(frame) else { return nil }
        return pictures[frame]
    }
}

/// A tile placed as the drawn stills are (2 December 2026: a clip's, and a cycle's): `scale` tile pixels a point, `widthPx` x
/// `heightPx`, `pxPerUnit` tile pixels per figure unit, its origin pixel (figure space's origin, the ground point under the
/// standing hip) at `originPx`.
public protocol DrawnFigureTiledPicture: Sendable {
    var scale: Int { get }
    var widthPx: Int { get }
    var heightPx: Int { get }
    var pxPerUnit: Double { get }
    var originPx: [Double] { get }
}

extension DrawnFigureTiledPicture {
    /// The origin pixel, when the table gives two finite numbers.
    public var origin: (x: Double, y: Double)? {
        guard originPx.count == 2, originPx[0].isFinite, originPx[1].isFinite else { return nil }
        return (originPx[0], originPx[1])
    }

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

extension DrawnFigureLoops {

    /// The cycle `pack` names (its age's idle cycle), when the table is readable and the cycle usable; nil otherwise (the
    /// state's pack or drawing plays).
    public func cycle(_ pack: DrawnFigurePack) -> DrawnFigureCycle? {
        guard isReadable, let found = cycles?[pack.age]?[pack.action], found.isUsable else { return nil }
        return found
    }

    /// Every cycle the table holds usable, sorted (`DrawnFigurePack`'s order).
    public var cyclePacks: [DrawnFigurePack] {
        guard isReadable, let cycles else { return [] }
        var found: [DrawnFigurePack] = []
        for (age, actions) in cycles {
            for (action, cycle) in actions where cycle.isUsable {
                found.append(DrawnFigurePack(age, action))
            }
        }
        return found.sorted()
    }

    /// Whether the cycle `pack` can play from this table (as `availability(_:sampled:isRegistered:)` for a pack): its fonts and
    /// both shutters registered.
    public func availability(
        cycle pack: DrawnFigurePack, sampled: Bool = false, isRegistered: (String) -> Bool
    ) -> DrawnFigureMotion.Availability {
        guard isReadable else { return .noTable }
        guard let found = cycle(pack) else { return .notInTable }
        let names: [String] = sampled ? found.sampledFontNames : found.fontNames
        let missing: Int = names.filter { !isRegistered($0) }.count
        return missing == 0 ? .ready : .fontsMissing(missing)
    }
}

extension DrawnFigureMotion {

    /// `decision` with what the bundle holds for the cycle it plays: a cycle that cannot play becomes the still, saying why.
    /// Anything else stays as it is.
    public static func resolve(_ decision: Decision, cycleAvailability availability: Availability) -> Decision {
        guard case .playCycle(let pack) = decision else { return decision }
        switch availability {
        case .ready: return decision
        case .noTable: return .still(.noTable)
        case .notInTable: return .still(.noCycle(pack))
        case .fontsMissing(let count): return .still(.cycleFontsMissing(pack, count: count))
        }
    }

    /// The decision for a play (`DrawnFigurePlays.play`): the environment's still where it keeps one (as for a drawing, in the
    /// same order), else the play's cycle or pack; then `resolve(_:cycleAvailability:)` or `resolve(_:packAvailability:)` asks
    /// the bundle.
    public static func decide(play: DrawnFigurePlay, environment: Environment) -> Decision {
        if let still = environmentStill(environment) { return .still(still) }
        return play.isCycle ? .playCycle(play.pack) : .playPack(play.pack)
    }
}
