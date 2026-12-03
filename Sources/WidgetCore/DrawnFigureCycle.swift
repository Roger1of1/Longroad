import Foundation
import VitalsCore

/// A drawn cycle (2 December 2026; Roger: "主要是现在把微静的很僵硬的动态问题改掉"): a whole minute that rests and acts, for the
/// idle states. Sitting or standing, the drawn widget played a one- or two-second loop for hours, which looks stiff; a cycle
/// holds one picture most of the minute and acts now and then (the plan Roger agreed to: about once a minute the figure stands
/// up, scratches the back of its head, walks a few slow steps, sits back down). Baked by tools/widget-bake/drawn_bake.py
/// (`bake --cycles`, from tools/widget-bake/drawn-cycles/cycles.json) into the loops' table under `cycles` (`DrawnFigureLoops`),
/// keyed by age and an action name of the packs' namespace (`DrawnFigureAction`: `idleTiredSeat`), never the same name as a pack.
///
/// **Why it needs hold lanes.** A minute at 10 frames a second is 600 frames; on relay lanes alone (`DrawnFigureSequenceLanes`)
/// that is 600 lanes and 1,800 timers, where 100 lanes is the most a phone has drawn. So:
/// - A run of frames that all show one picture (a hold, 1.1 s or longer) plays on **hold lanes**: a plain text in a picture font
///   (no timer), masked by two **window shutters**, fonts with a square for `windowSeconds` consecutive seconds values (0 ..< k)
///   and nothing for the others. The one counting from R + o/F shows its square from o/F, the one counting from
///   R + c/F − k until c/F, so the lane is open exactly over [o/F, c/F) of every minute (`Hold`). A window is at most
///   k − `holdMarginSeconds` long and at least `holdMarginSeconds`, so every other edge of either shutter lies at least that far
///   from the window, and only the window's own two edges depend on a timer being on time.
/// - A hold [a, b) keeps the relay lanes a (into it) and b (out of it) and replaces the relay lanes between by two layers of hold
///   lanes, over [a, b − 1) and [a + 1, b), cut where a window would be too long, the two layers' cuts apart. So every moment
///   has exactly two lanes drawing the picture due, as on relay lanes.
/// - Every other frame is an ordinary relay lane of period 60 (`Relay`: the pulse of period 60, a square for the seconds value
///   0), its pictures in chain fonts: lane c of a chain turns from value 2c to 2c + 1 at its frame (its picture timer counts
///   from R + i/F − (2c + 1)), and its font draws 2c as the frame before and 2c + 1 and 2c + 2 as its own, so consecutive lanes
///   share one font and each picture is stored once.
///
/// The relay invariant holds over the whole minute, the holds' edges included (tools/widget-bake/lanes.py plays the baked fonts
/// at 1 ms; `DrawnFigureCycleTests` plays every 10 ms): two lanes draw the picture due at every moment, and with every timer up to
/// one frame late, each on its own, no moment is blank and none shows a picture but the one due or the one before it.
///
/// The cycle's minute is the clock's: R (`DrawnFigureSequenceLanes.reference(for:)`) is a whole minute, so frame 0 is second 0
/// of every minute, and the app's scene Home acts at the same second (SceneRendering's `SceneIdleSchedule`).
public struct DrawnFigureCycle: Sendable, Equatable, Decodable, DrawnFigureTiledPicture {
    /// A relay lane: open [(frame − 1)/F, (frame + 1)/F) of every minute, its picture timer turning from `value` − 1 to `value`
    /// of font `font` at frame/F (the frame before, then its own).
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

    /// A hold lane: open [opens/F, closes/F) of every minute (`closes` past `frames` for a window across the minute's end),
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

    /// A cycle's length: one minute, the seconds field's wrap (lanes.py's `CYCLE_SECONDS`).
    public static let minute = 60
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
    /// For each chain font, the picture (0 ..< `pictures`) each seconds value 0 ... 59 draws, nil for nothing.
    public let values: [[Int?]]
    /// How many distinct pictures the minute shows.
    public let pictures: Int
    /// The minute's frames' pictures, as runs `[count, picture]` from frame 0.
    public let score: [[Int]]
    public let relays: [Relay]
    public let holds: [Hold]
    /// The relay lanes' shutter: the pulse of period 60 (a square for the seconds value 0).
    public let pulseFont: String
    public let pulseFile: String
    /// The hold lanes' shutter: a square for the seconds values 0 ..< `windowSeconds`.
    public let windowFont: String
    public let windowFile: String
    public let windowSeconds: Int
    /// Set when the cycle is a stand-in made of drawings that were not drawn for it (the test cycle of 2 December 2026).
    public let placeholder: String?
    /// The ground levelled under the figure on a slope (3 December 2026, `DrawnFigureLanding`): wide enough for every source the
    /// minute plays; nil in a table baked before it.
    public let landing: DrawnFigureLanding?

    public init(
        fps: Int, seconds: Int = DrawnFigureCycle.minute, frames: Int, scale: Int = DrawnFigureTile.bakedScale, widthPx: Int,
        heightPx: Int, pxPerUnit: Double, originPx: [Double], fonts: [String], files: [String], values: [[Int?]], pictures: Int,
        score: [[Int]], relays: [Relay], holds: [Hold], pulseFont: String, pulseFile: String, windowFont: String,
        windowFile: String, windowSeconds: Int, placeholder: String? = nil, landing: DrawnFigureLanding? = nil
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
        self.landing = landing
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

    /// The picture of every frame of the minute (`score` expanded), nil where the runs do not fill exactly `frames` frames of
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

    /// Whether a hold lane's window covers frame `frame` (0 ..< `frames`) of the minute.
    public func covers(_ hold: Hold, frame: Int) -> Bool {
        (hold.opens <= frame && frame < hold.closes) || (hold.opens <= frame + frames && frame + frames < hold.closes)
    }

    /// Whether it can be played: one minute at `fps`, at most `DrawnFigureSequenceLanes.maxLanes` lanes, its fonts and shutters
    /// named, a tile and an origin, and lanes that draw its score: every relay lane's two values the pictures of its frame and the
    /// one before, every hold lane's value the picture of every frame of its window, every window as long as its shutter allows,
    /// every frame of the minute covered by exactly two lanes, and every frame's start spanned by a lane that is open on both
    /// sides of it (so a timer late there leaves the other lane drawing: two lanes changing at one instant could leave none). A
    /// table that breaks any of it is refused, and the state's pack or drawing plays instead.
    public var isUsable: Bool {
        guard fps >= 3, seconds == Self.minute, frames == fps * seconds, lanes > 0, lanes <= DrawnFigureSequenceLanes.maxLanes else {
            return false
        }
        let fontsNamed: Bool = !fonts.isEmpty && fonts.count == files.count && values.count == fonts.count
        let namesGiven: Bool = !fonts.contains("") && !files.contains("")
        let shuttersNamed: Bool = !pulseFont.isEmpty && !pulseFile.isEmpty && !windowFont.isEmpty && !windowFile.isEmpty
        let tile: Bool = widthPx > 0 && heightPx > 0 && scale > 0 && pxPerUnit.isFinite && pxPerUnit > 0 && origin != nil
        let shutter: Bool = windowSeconds > 2 * Self.holdMarginSeconds && windowSeconds < Self.minute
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
            guard (0..<frames).contains(relay.frame), seen.insert(relay.frame).inserted, (1..<Self.minute).contains(relay.value) else {
                return false
            }
            let before: Int = (relay.frame + frames - 1) % frames
            guard picture(font: relay.font, value: relay.value) == pictures[relay.frame],
                  picture(font: relay.font, value: relay.value - 1) == pictures[before]
            else { return false }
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

    /// Whether a shutter counting from `date` whose square is the seconds values 0 ..< `square` shows it at `now` (the pulse of
    /// period 60 is the square of one second).
    public static func squareShown(at now: Date, countingFrom date: Date, square: Int) -> Bool {
        DrawnFigureSequenceLanes.secondsShown(at: now, countingFrom: date) < square
    }

    /// The picture relay lane `relay` draws at `now` (its picture timer's value through its font) where it is open; nil where it
    /// is shut or draws nothing.
    public static func picture(_ relay: DrawnFigureCycle.Relay, of cycle: DrawnFigureCycle, at now: Date, reference: Date) -> Int? {
        let timers = dates(relay, fps: cycle.fps, reference: reference)
        guard squareShown(at: now, countingFrom: timers.opens, square: 1),
              squareShown(at: now, countingFrom: timers.closes, square: 1) else { return nil }
        return cycle.picture(font: relay.font, value: DrawnFigureSequenceLanes.secondsShown(at: now, countingFrom: timers.picture))
    }

    /// The picture hold lane `hold` draws at `now` where it is open; nil where it is shut.
    public static func picture(_ hold: DrawnFigureCycle.Hold, of cycle: DrawnFigureCycle, at now: Date, reference: Date) -> Int? {
        let timers = dates(hold, fps: cycle.fps, windowSeconds: cycle.windowSeconds, reference: reference)
        guard squareShown(at: now, countingFrom: timers.opens, square: cycle.windowSeconds),
              squareShown(at: now, countingFrom: timers.closes, square: cycle.windowSeconds) else { return nil }
        return cycle.picture(font: hold.font, value: hold.value)
    }

    /// Every picture the cycle's open lanes draw at `now`, the relay lanes' first.
    public static func picturesDrawn(_ cycle: DrawnFigureCycle, at now: Date, reference: Date) -> [Int] {
        let relays: [Int] = cycle.relays.compactMap { picture($0, of: cycle, at: now, reference: reference) }
        let holds: [Int] = cycle.holds.compactMap { picture($0, of: cycle, at: now, reference: reference) }
        return relays + holds
    }

    /// The picture due at `now`: the score's picture of the frame due (F t mod F · 60).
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
    /// The ground levelled under the picture on a slope (3 December 2026); nil: none.
    var landing: DrawnFigureLanding? { get }
}

/// The ground levelled under a drawn clip on a slope (3 December 2026; Roger, 2 December 2026: "人在坐着和走路的时候跟地面的接触要
/// 自然一点"), the table's `landing` for each clip and cycle (tools/widget-bake/drawn_bake.py, measured on the frames it plays by
/// tools/widget-bake/ground_contact.py), in figure units: flat `behind` and `ahead` of the origin (the columns whose ink comes
/// within 31.25 units of the ground in any frame, plus 12.5), eased back into the slope over `blend` on each side. The widget's
/// light picture draws it (SceneRendering's `SceneGroundLanding`); the figure is drawn as it is. An optional key: the table's
/// version stays 2.
public struct DrawnFigureLanding: Sendable, Equatable, Decodable {
    public let behind: Double
    public let ahead: Double
    public let blend: Double

    public init(behind: Double, ahead: Double, blend: Double) {
        self.behind = behind
        self.ahead = ahead
        self.blend = blend
    }

    /// Whether it can be drawn: every width a finite number, none negative, the blend wider than 0.
    public var isUsable: Bool {
        [behind, ahead, blend].allSatisfy(\.isFinite) && behind >= 0 && ahead >= 0 && blend > 0
    }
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
