import Foundation
import VitalsCore

/// Where a clip of the drawn figure begins and where it ends (26 December 2026, D-UI-31): the one picture two neighbours share, so that
/// what he does is a chain in which each clip's `to` is the next one's `from` and nothing jumps where they meet.
public enum DrawnFigurePosture: String, Sendable, Codable, CaseIterable, Hashable {
    /// The walk's first picture (W in the plan).
    case walk
    /// The run's first picture.
    case run
    /// The standing rest (S).
    case stand
    /// The seated rest (T).
    case seat
    /// His hands on his knees, out of breath after a workout.
    case knees
    /// Seated and asleep, the eyes closed.
    case sleep
    /// He walks on and looks at us: the walk's own legs, by the same clock, under a head that is turned. Only a finger brings it
    /// (`DrawnFigureLooks`): no scene, nothing of the day and nothing on Home. In the two below, his scenes too look at us.
    case faceWalk
    /// The standing rest, his head turned to us.
    case faceStand
    /// The seated rest, his head turned to us.
    case faceSeat

    /// The clip that shows him in this posture for as long as one likes: a loop or a rest.
    public var action: DrawnFigureAction { DrawnFigureAction(rawValue: rawValue) }
}

/// One clip of the drawn figure as the Home Screen widget plays it (docs/handoffs/living-widget.md, "The engine"): ten pictures a second on
/// at most `lanesAtMost` relay lanes, however long it is.
///
/// **Pictures.** A clip of N frames (`frames`, tenths of a second) shows the pictures 0 ... N. Picture 0 is the posture it begins in and
/// picture N the one it ends in, pixel for pixel the pictures its neighbours draw: a clip that begins at tenth a has picture q due during
/// tenth a + q, and the next one begins at a + N. A loop goes round, always in the clock's step: picture t mod N is due at tenth t of
/// the minute. A rest is one picture.
///
/// **Windows and lanes.** The change from picture q - 1 to picture q is one lane's window, two tenths long, open during a + q - 1 and
/// a + q: its picture timer turns in the middle, so two lanes draw the picture due at every moment, and any timer may be 100 ms late
/// without a moment that is blank or shows anything but the picture due or the one before it. Lane j of an act has the windows
/// q = j + 1, j + 21, j + 41 ...; between two of them its next picture stands ready 0.9 s before the window opens.
///
/// **Places.** `lanes[j]` says where lane j reads: a font, and the seconds value at which it shows picture j + 1. The value before shows
/// picture j; two values on is the next window's picture. A loop's lane i takes the tenths i + 20 k, its value the one it shows at tenth i.
/// Several lanes read one font, and a font repeats its values every `every` seconds.
public struct DrawnFigureClip: Sendable, Equatable {

    public enum Kind: String, Sendable, Codable {
        /// Goes round by itself: the walk, the run, the breath with his hands on his knees.
        case loop
        /// One picture, held for as long as the minute asks: he stands, he sits, he sleeps.
        case rest
        /// Goes once from a posture to a posture.
        case act
    }

    /// Where a lane reads its pictures: the font (an index into `fonts`) and the seconds value of its first window's own picture.
    public struct Place: Sendable, Equatable {
        public let font: Int
        public let value: Int

        public init(font: Int, value: Int) {
            self.font = font
            self.value = value
        }
    }

    /// How high his ink comes over the ground in any of the clip's pictures, in columns `column` pixels wide, the first beginning `from`
    /// pixels from the ground point (negative: behind him): the room he takes, for whatever must keep clear of him.
    public struct Tops: Sendable, Equatable, Decodable {
        public let from: Int
        public let column: Int
        public let heights: [Int]

        public init(from: Int, column: Int, heights: [Int]) {
            self.from = from
            self.column = column
            self.heights = heights
        }

        public static let none = Tops(from: 0, column: 1, heights: [])

        /// The highest of `all`, column by column: the room of whoever is in one of them and then in another. The bake measures every clip of a
        /// table on one grid of columns.
        public static func highest(_ all: [Tops]) -> Tops {
            let drawn: [Tops] = all.filter { !$0.heights.isEmpty }
            guard let column = drawn.first?.column, let from = drawn.map(\.from).min() else { return .none }
            let ends: Int = drawn.map { $0.from + $0.heights.count * column }.max() ?? from
            var heights: [Int] = Array(repeating: 0, count: (ends - from) / column)
            for tops in drawn {
                let first: Int = (tops.from - from) / column
                for (index, height) in tops.heights.enumerated() { heights[first + index] = max(heights[first + index], height) }
            }
            return Tops(from: from, column: column, heights: heights)
        }
    }

    /// The most lanes a clip takes: a window opens every two seconds in a lane, and ten pictures change every second.
    public static let lanesAtMost = 20

    public let kind: Kind
    public let from: DrawnFigurePosture
    public let to: DrawnFigurePosture
    /// How long it lasts, in tenths of a second: a loop's round, an act's length, 0 for a rest.
    public let frames: Int
    /// How far the road runs back under him in each of its frames, in figure units (none for a rest): what a ground that moves goes by.
    public let road: [Double]
    /// Its tile, in pixels: one tile a clip, every picture at the same place in it.
    public let widthPx: Int
    public let heightPx: Int
    /// The ground point under his standing hip, whole pixels from the tile's upper left corner: one grid for every clip, so that one drawn
    /// picture has the same pixels in each.
    public let originPx: [Int]
    /// The picture fonts' PostScript names, and their files.
    public let fonts: [String]
    public let files: [String]
    public let lanes: [Place]
    /// The seconds after which its fonts repeat their values.
    public let every: Int
    /// It changes only what lies inside the outline of the posture it begins and ends in (a blink), so that posture's held picture stays
    /// under it.
    public let isOver: Bool
    public let tops: Tops

    public init(
        kind: Kind, from: DrawnFigurePosture, to: DrawnFigurePosture, frames: Int, road: [Double], widthPx: Int, heightPx: Int,
        originPx: [Int], fonts: [String], files: [String], lanes: [Place], every: Int = 60, isOver: Bool = false, tops: Tops = .none
    ) {
        self.kind = kind
        self.from = from
        self.to = to
        self.frames = frames
        self.road = road
        self.widthPx = widthPx
        self.heightPx = heightPx
        self.originPx = originPx
        self.fonts = fonts
        self.files = files
        self.lanes = lanes
        self.every = every
        self.isOver = isOver
        self.tops = tops
    }

    /// The bytes one layer of its tile takes on a 3x screen (four a pixel).
    public var layerBytes: Int { widthPx * heightPx * 4 }

    /// How many windows lane `lane` of an act opens.
    public func windows(lane: Int) -> Int {
        guard lane >= 0, lane < min(frames, Self.lanesAtMost) else { return 0 }
        return (frames - lane - 1) / Self.lanesAtMost + 1
    }

    /// Whether the widget can play it: every number in its range and every lane in a font. What the pictures show is the bake's to prove
    /// (tools/widget-bake/clip_bake.py reads every font back, minute.py plays them).
    public var isUsable: Bool {
        let tile: Bool = widthPx > 0 && heightPx > 0 && originPx.count == 2
        let named: Bool = !fonts.isEmpty && fonts.count == files.count && !fonts.contains("") && !files.contains("")
        let placed: Bool = lanes.allSatisfy { fonts.indices.contains($0.font) && (0..<60).contains($0.value) }
        guard tile, named, placed, every > 0, 60 % every == 0 else { return false }
        switch kind {
        case .rest:
            return frames == 0 && from == to && lanes.count == 1
        case .loop:
            let goesIn: Bool = frames > 0 && DrawnFigureMinute.frames % frames == 0
            return goesIn && from == to && every == 60 && lanes.count == Self.lanesAtMost && road.count == frames
        case .act:
            let fits: Bool = frames > 0 && frames < DrawnFigureMinute.frames && 2 * windows(lane: 0) <= every
            return fits && lanes.count == min(frames, Self.lanesAtMost) && road.count == frames
        }
    }
}

extension DrawnFigureClip: Decodable {
    private enum CodingKeys: String, CodingKey {
        case kind, from, to, frames, road, widthPx, heightPx, originPx, fonts, files, lanes, every, over, tops
    }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        let places: [[Int]] = try table.decode([[Int]].self, forKey: .lanes)
        let lanes: [Place] = try places.map { place in
            guard place.count == 2 else {
                throw DecodingError.dataCorruptedError(forKey: .lanes, in: table, debugDescription: "a lane's place is [font, value]")
            }
            return Place(font: place[0], value: place[1])
        }
        self.init(
            kind: try table.decode(Kind.self, forKey: .kind),
            from: try table.decode(DrawnFigurePosture.self, forKey: .from),
            to: try table.decode(DrawnFigurePosture.self, forKey: .to),
            frames: try table.decode(Int.self, forKey: .frames),
            road: try table.decode([Double].self, forKey: .road),
            widthPx: try table.decode(Int.self, forKey: .widthPx),
            heightPx: try table.decode(Int.self, forKey: .heightPx),
            originPx: try table.decode([Int].self, forKey: .originPx),
            fonts: try table.decode([String].self, forKey: .fonts),
            files: try table.decode([String].self, forKey: .files),
            lanes: lanes,
            every: try table.decodeIfPresent(Int.self, forKey: .every) ?? 60,
            isOver: try table.decodeIfPresent(Bool.self, forKey: .over) ?? false,
            tops: try table.decodeIfPresent(Tops.self, forKey: .tops) ?? .none
        )
    }
}

/// The table the Home Screen widget plays from (`drawn-clips.json` in its bundle), written by tools/widget-bake/clip_bake.py with the fonts
/// it names, from the one table of his life (tools/widget-bake/drawn-minutes/life.json): the clips, `<age>.<action>`, and what of the
/// life they can play (`DrawnFigureScene`, `DrawnFigureAnswer`). An action's name is open (`DrawnFigureAction`): a new drawing is a new
/// entry here and no line of Swift.
///
/// An entry that cannot be read or played is left out and named (`leftOut`); the others play without it.
public struct DrawnFigureClips: Sendable, Equatable {
    public static let format = "longroad-drawn-clips"
    public static let version = 1
    public static let fileName = "drawn-clips"
    /// The rate every clip plays at: a timer may be a tenth of a second late, what the phone needs (TestFlight 1975.2).
    public static let framesPerSecond = 10

    /// A shutter: a font that draws the em square at some of a timer's seconds values and nothing at the others.
    public struct Shutter: Sendable, Equatable, Decodable {
        public let font: String
        public let file: String

        public init(font: String, file: String) {
            self.font = font
            self.file = file
        }
    }

    /// Tile pixels a figure unit, and a point of a widget 170 pt high.
    public let pxPerUnit: Double
    public let scale: Int
    /// `trains[n - 1]`: the square at the values 0, 2 ... 2 (n - 1), nothing for the rest of the minute (n up to 30).
    public let trains: [Shutter]
    /// `twice[n - 1]`: the same again half a minute later (n up to 15).
    public let twice: [Shutter]
    /// The square for the first half of every minute; and for 15 seconds, twice a minute.
    public let holds: [Shutter]
    public let clips: [DrawnFigurePack: DrawnFigureClip]
    public let scenes: [DrawnFigureScene]
    public let answers: [DrawnFigureAnswer]
    public let rests: [DrawnFigurePosture: DrawnFigureRest]
    /// The posture in which he looks at us out of each one, as the table says it (`look(_:_:)`: where he has it).
    public let looks: [DrawnFigurePosture: DrawnFigurePosture]
    public let day: DrawnFigureDay
    public let touch: DrawnFigureTouchRule
    /// What the file has and cannot be read or played, by name, for the log.
    public let leftOut: [String]

    public init(
        pxPerUnit: Double, scale: Int, trains: [Shutter], twice: [Shutter], holds: [Shutter],
        clips: [DrawnFigurePack: DrawnFigureClip], scenes: [DrawnFigureScene] = [], answers: [DrawnFigureAnswer] = [],
        rests: [DrawnFigurePosture: DrawnFigureRest] = [:], looks: [DrawnFigurePosture: DrawnFigurePosture] = [:],
        day: DrawnFigureDay = DrawnFigureDay(), touch: DrawnFigureTouchRule = DrawnFigureTouchRule(), leftOut: [String] = []
    ) {
        self.pxPerUnit = pxPerUnit
        self.scale = scale
        self.trains = trains
        self.twice = twice
        self.holds = holds
        self.clips = clips
        self.scenes = scenes
        self.answers = answers
        self.rests = rests
        self.looks = looks
        self.day = day
        self.touch = touch
        self.leftOut = leftOut
    }

    /// The table in `data`; throws for one of another format or version, or without its shutters.
    public init(json data: Data) throws {
        self = try JSONDecoder().decode(DrawnFigureClips.self, from: data)
    }

    public func clip(_ age: FigureAgeLevel, _ action: DrawnFigureAction) -> DrawnFigureClip? {
        clips[DrawnFigurePack(age, action)]
    }

    /// The loop or the rest that shows `age` in `posture`; nil where it is not drawn.
    public func held(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> DrawnFigureClip? {
        guard let clip = clip(age, posture.action), clip.kind != .act, clip.from == posture else { return nil }
        return clip
    }

    /// The posture in which `age` looks at us out of `posture`: drawn as the posture is, picture by picture, and with an answer to follow it.
    /// nil: he has none there, and a finger finds him as he is.
    public func look(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> DrawnFigurePosture? {
        guard let look = looks[posture], let own = held(age, posture), let other = held(age, look), own.kind == other.kind,
              own.frames == other.frames, answers.contains(where: { $0.on == look && $0.ages.contains(age) && plays($0.steps, age) })
        else { return nil }
        return look
    }

    /// Whether he looks at us in `posture`: where a finger brings him, and at rest a scene of his own.
    public func isLook(_ posture: DrawnFigurePosture) -> Bool { looks.values.contains(posture) }

    /// The box every tile of `age` lies in, ground point on ground point (pixels): one for all he does, so that his place on the picture is
    /// rounded to the screen's pixels alike in every entry.
    public struct Box: Sendable, Equatable {
        public let widthPx: Int
        public let heightPx: Int
        public let originPx: [Int]

        /// Where a clip's tile stands in it.
        public func place(of clip: DrawnFigureClip) -> (x: Int, y: Int) {
            (originPx[0] - clip.originPx[0], originPx[1] - clip.originPx[1])
        }
    }

    public func box(_ age: FigureAgeLevel) -> Box? { Self.box(of: clips.filter { $0.key.age == age }.map(\.value)) }

    /// The box the tiles of `clips` lie in, ground point on ground point; nil: there are none.
    static func box(of tiles: [DrawnFigureClip]) -> Box? {
        guard let left = tiles.map({ $0.originPx[0] }).max(), let above = tiles.map({ $0.originPx[1] }).max(),
              let right = tiles.map({ $0.widthPx - $0.originPx[0] }).max(), let below = tiles.map({ $0.heightPx - $0.originPx[1] }).max()
        else { return nil }
        return Box(widthPx: left + right, heightPx: above + below, originPx: [left, above])
    }

    /// How high he stands, from the ground to his hair, in figure units; nil where he is not drawn standing.
    public func tall(_ age: FigureAgeLevel) -> Double? {
        guard let pixels = clip(age, DrawnFigurePosture.stand.action)?.tops.heights.max(), pixels > 0 else { return nil }
        return Double(pixels) / pxPerUnit
    }

    /// Whether every clip of `steps` is drawn for `age`.
    public func plays(_ steps: [DrawnFigureStep], _ age: FigureAgeLevel) -> Bool {
        steps.allSatisfy { step in
            guard case .act(let action) = step else { return true }
            return clip(age, action)?.kind == .act
        }
    }
}

extension DrawnFigureClips: Decodable {
    private enum CodingKeys: String, CodingKey {
        case format, version, fps, pxPerUnit, scale, trains, twice, holds, clips, scenes, answers, rests, looks, day, touch
    }

    /// One entry, nil where it cannot be read.
    private struct Entry<Value: Decodable>: Decodable {
        let value: Value?

        init(from decoder: any Decoder) throws {
            value = try? Value(from: decoder)
        }
    }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        let format: String = try table.decode(String.self, forKey: .format)
        let version: Int = try table.decode(Int.self, forKey: .version)
        let fps: Int = try table.decode(Int.self, forKey: .fps)
        guard format == Self.format, version == Self.version, fps == Self.framesPerSecond else {
            throw DecodingError.dataCorruptedError(
                forKey: .version, in: table, debugDescription: "\(format) \(version) at \(fps) pictures a second"
            )
        }
        let trains: [Shutter] = try table.decode([Shutter].self, forKey: .trains)
        let twice: [Shutter] = try table.decode([Shutter].self, forKey: .twice)
        let holds: [Shutter] = try table.decode([Shutter].self, forKey: .holds)
        let windows: Int = DrawnFigureMinute.windowsALane
        guard trains.count == windows, twice.count == windows / 2, holds.count == 2 else {
            throw DecodingError.dataCorruptedError(forKey: .trains, in: table, debugDescription: "the shutters are not complete")
        }
        var leftOut: [String] = []
        var clips: [DrawnFigurePack: DrawnFigureClip] = [:]
        for (name, entry) in try table.decode([String: Entry<DrawnFigureClip>].self, forKey: .clips) {
            if let pack = DrawnFigurePack(rawValue: name), let clip = entry.value, clip.isUsable {
                clips[pack] = clip
            } else {
                leftOut.append(name)
            }
        }
        let scenes: [Entry<DrawnFigureScene>] = try table.decodeIfPresent([Entry<DrawnFigureScene>].self, forKey: .scenes) ?? []
        let answers: [Entry<DrawnFigureAnswer>] = try table.decodeIfPresent([Entry<DrawnFigureAnswer>].self, forKey: .answers) ?? []
        for (index, entry) in scenes.enumerated() where entry.value == nil { leftOut.append("scene \(index)") }
        for (index, entry) in answers.enumerated() where entry.value == nil { leftOut.append("answer \(index)") }
        var rests: [DrawnFigurePosture: DrawnFigureRest] = [:]
        for (name, rest) in try table.decodeIfPresent([String: DrawnFigureRest].self, forKey: .rests) ?? [:] {
            guard let posture = DrawnFigurePosture(rawValue: name) else { continue }
            rests[posture] = rest
        }
        var looks: [DrawnFigurePosture: DrawnFigurePosture] = [:]
        for (name, look) in try table.decodeIfPresent([String: String].self, forKey: .looks) ?? [:] {
            guard let posture = DrawnFigurePosture(rawValue: name), let face = DrawnFigurePosture(rawValue: look) else { continue }
            looks[posture] = face
        }
        self.init(
            pxPerUnit: try table.decode(Double.self, forKey: .pxPerUnit), scale: try table.decode(Int.self, forKey: .scale),
            trains: trains, twice: twice, holds: holds, clips: clips, scenes: scenes.compactMap(\.value),
            answers: answers.compactMap(\.value), rests: rests, looks: looks,
            day: try table.decodeIfPresent(DrawnFigureDay.self, forKey: .day) ?? DrawnFigureDay(),
            touch: try table.decodeIfPresent(DrawnFigureTouchRule.self, forKey: .touch) ?? DrawnFigureTouchRule(),
            leftOut: leftOut.sorted()
        )
    }
}

// MARK: - What he does with them

/// One step of a scene or an answer: a clip, or how long (in tenths of a second) he stays in the posture he is in.
public enum DrawnFigureStep: Sendable, Equatable {
    case act(DrawnFigureAction)
    /// Anything between the two, drawn for the day.
    case stay(ClosedRange<Int>)
}

extension DrawnFigureStep: Codable {
    public func encode(to encoder: any Encoder) throws {
        var step = encoder.singleValueContainer()
        switch self {
        case .act(let action): try step.encode(action.rawValue)
        case .stay(let tenths): try step.encode([tenths.lowerBound, tenths.upperBound])
        }
    }

    /// A clip's name, a number, or [least, most].
    public init(from decoder: any Decoder) throws {
        let step = try decoder.singleValueContainer()
        if let name = try? step.decode(String.self) {
            self = .act(DrawnFigureAction(rawValue: name))
            return
        }
        let tenths: [Int]
        if let one = try? step.decode(Int.self) {
            tenths = [one, one]
        } else {
            tenths = try step.decode([Int].self)
        }
        guard tenths.count == 2, tenths[0] > 0, tenths[0] <= tenths[1] else {
            throw DecodingError.dataCorruptedError(in: step, debugDescription: "a stay is a number or [least, most]")
        }
        self = .stay(tenths[0]...tenths[1])
    }
}

/// Something he does by himself now and then (plan 4.3): begins and ends in the posture `on`.
public struct DrawnFigureScene: Sendable, Equatable, Decodable {
    /// The day it belongs to: a tired gesture comes on a tired day alone.
    public enum Day: String, Sendable, Codable { case fine, tired }

    public let name: String
    public let on: DrawnFigurePosture
    public let ages: [FigureAgeLevel]
    public let days: [Day]
    /// The local hours it may come in, [from, to).
    public let hours: [Int]
    /// How often it comes beside the others, and how many minutes before it may come again.
    public let weight: Int
    public let cooldown: Int
    /// It comes once, at the beginning of half an hour, not every minute of it.
    public let once: Bool
    public let steps: [DrawnFigureStep]

    public init(
        name: String, on: DrawnFigurePosture, ages: [FigureAgeLevel], days: [Day] = [.fine, .tired], hours: [Int] = [0, 24],
        weight: Int = 1, cooldown: Int = 0, once: Bool = false, steps: [DrawnFigureStep]
    ) {
        self.name = name
        self.on = on
        self.ages = ages
        self.days = days
        self.hours = hours
        self.weight = weight
        self.cooldown = cooldown
        self.once = once
        self.steps = steps
    }

    private enum CodingKeys: String, CodingKey { case name, on, ages, days, hours, weight, cooldown, once, steps }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try table.decode(String.self, forKey: .name), on: try table.decode(DrawnFigurePosture.self, forKey: .on),
            ages: try table.decode([FigureAgeLevel].self, forKey: .ages), days: try table.decode([Day].self, forKey: .days),
            hours: try table.decode([Int].self, forKey: .hours), weight: try table.decode(Int.self, forKey: .weight),
            cooldown: try table.decode(Int.self, forKey: .cooldown), once: try table.decodeIfPresent(Bool.self, forKey: .once) ?? false,
            steps: try table.decode([DrawnFigureStep].self, forKey: .steps)
        )
    }
}

/// What he does when he is touched (plan 4.4): the answer to the first, second, third or fourth touch in a row, in the posture `on`.
public struct DrawnFigureAnswer: Sendable, Equatable, Decodable {
    public let touch: Int
    public let on: DrawnFigurePosture
    public let ages: [FigureAgeLevel]
    public let steps: [DrawnFigureStep]

    public init(touch: Int, on: DrawnFigurePosture, ages: [FigureAgeLevel], steps: [DrawnFigureStep]) {
        self.touch = touch
        self.on = on
        self.ages = ages
        self.steps = steps
    }
}

/// How a rest lives: the clip that blinks, every so many tenths of a second ([least, most]).
public struct DrawnFigureRest: Sendable, Equatable, Decodable {
    public let blink: DrawnFigureAction
    public let every: ClosedRange<Int>

    public init(blink: DrawnFigureAction, every: ClosedRange<Int>) {
        self.blink = blink
        self.every = every
    }

    private enum CodingKeys: String, CodingKey { case blink, every }

    public init(from decoder: any Decoder) throws {
        let table = try decoder.container(keyedBy: CodingKeys.self)
        let every: [Int] = try table.decode([Int].self, forKey: .every)
        guard every.count == 2, every[0] > 0, every[0] <= every[1] else {
            throw DecodingError.dataCorruptedError(forKey: .every, in: table, debugDescription: "[least, most]")
        }
        self.init(blink: DrawnFigureAction(rawValue: try table.decode(String.self, forKey: .blink)), every: every[0]...every[1])
    }
}

/// The hours of his day, local: he sits by the road from `evening` (from an hour before the usual bedtime where that is known), sleeps from
/// `night` (from that bedtime) and is up again at `morning`.
public struct DrawnFigureDay: Sendable, Equatable, Decodable {
    public let evening: Int
    public let night: Int
    public let morning: Int

    public init(evening: Int = 20, night: Int = 23, morning: Int = 6) {
        self.evening = evening
        self.night = night
        self.morning = morning
    }
}

/// How a touch is answered, in tenths of a second: at the first join at least `soonest` after it and at least `margin` after the timeline that
/// answers it was made; after an answer he waits `wait` for another one; after `peace` without one the count begins again.
///
/// **Why the margin:** the system has still to draw that timeline before anyone sees it. An answer that began the moment the timeline was made
/// would be under way, or over, when it comes on the screen. The strokes over him cover the wait. How long the drawing takes only a phone can
/// say: its first touch test sets this number (`life.json`, `touch.margin`).
///
/// **Why `orders`:** a person who greets you the same way every time is a button. Every row of touches takes the next order of the table's answers.
public struct DrawnFigureTouchRule: Sendable, Equatable, Decodable {
    public let soonest: Int
    public let margin: Int
    public let wait: Int
    public let peace: Int
    /// Which of the table's answers (`DrawnFigureAnswer.touch`) the first, second, third and fourth touch in a row get, one order for each row of
    /// touches, round and round. Empty: every row begins with the first and goes on in the table's order.
    public let orders: [[Int]]

    public init(soonest: Int = 6, margin: Int = 15, wait: Int = 40, peace: Int = 600, orders: [[Int]] = []) {
        self.soonest = soonest
        self.margin = margin
        self.wait = wait
        self.peace = peace
        self.orders = orders
    }

    /// The table's answer for the `row`th touch in a row, after `earlier` rows of touches; the last of an order holds for all that follow.
    func answer(row: Int, earlier: Int) -> Int {
        guard !orders.isEmpty else { return row }
        let order: [Int] = orders[max(earlier, 0) % orders.count]
        return order.indices.contains(row - 1) ? order[row - 1] : order.last ?? row
    }

    /// The first tenth at which the answer to a finger at `touched` may begin in a timeline made at `now`.
    func earliest(touched: Int, now: Int) -> Int { max(touched + soonest, now + margin) }
}
