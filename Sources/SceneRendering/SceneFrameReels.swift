import Foundation
import SceneEngine

// The drawn figure on the scene Home (D-UI-23, 1 December 2026). Roger: the figure in the app moves from the drawn frames, not
// the rig ("我非常不喜欢那个骨架，……跑步的动作啊什么的都十分僵硬"), and the widget plays a reduced version of the same animation.
// This file is the pure part: the states the drawings tell apart, which clip each state plays at each age, the playhead that
// keeps the clip on screen and dissolves into the next, and the table of frames the packer writes (tools/drawn-home/pack.py).
// The frames themselves are decoded by `SceneFigureFrames` (ImageIO) and drawn by `WatercolorFigureLayer`.

/// A state the drawn figure's choice tells apart: the widget's (`DrawnFigurePlayState` in WidgetCore), so the app and its
/// widget play the same drawing for the same day. Seated (resting or reading; recovering or not), standing, walking or running,
/// each fine or tired (the low and drained bands), and recovering on foot.
public enum SceneFrameState: String, Sendable, CaseIterable, Hashable {
    case seated
    case seatedTired
    case standing
    case standingTired
    case walking
    case walkingTired
    case running
    case runningTired
    /// Standing, walking or running after a workout (`SceneParameters.recovering`); a recovering seat is `seated`.
    case recovering

    public init(posture: Posture, band: SpiritBand, recovering: Bool) {
        let tired: Bool = band == .low || band == .drained
        switch posture {
        case .resting, .reading:
            self = tired ? .seatedTired : .seated
        case .standing:
            self = recovering ? .recovering : (tired ? .standingTired : .standing)
        case .walking:
            self = recovering ? .recovering : (tired ? .walkingTired : .walking)
        case .running:
            self = recovering ? .recovering : (tired ? .runningTired : .running)
        }
    }
}

/// Whose drawings play: the grown-up's, the older man's, or the child's (every other body, the reference included).
public enum SceneFrameAge: String, Sendable, CaseIterable, Hashable {
    case child
    case middle
    case old

    /// The drawings for a body of `bodyAge` (`FigureBody.age`: "middle", "old"; nil or any other, the child's).
    public init(bodyAge: String?) {
        switch bodyAge {
        case "old": self = .old
        case "middle": self = .middle
        default: self = .child
        }
    }
}

/// Which clip each state plays at each age: an ordered list, and the first clip the table holds plays. The lists name clips
/// planned but not drawn yet (`tell`, `tiredSeat`, `recover`, `tiredWalk`, `tiredRun`, an older man's `run`), so a clip drawn
/// later plays by itself where its name is listed; to change what a state plays, change its line.
///
/// The grown-up and the older man follow the widget's table (`DrawnFigurePlays`): seated the seat, standing the stand, walking
/// the walk, running the run (the older man, who has none, the walk), recovering on foot the stand, tired as fine. The child
/// has more drawings: tired on foot, the yawn (the widget's sequence B); seated and tired, the seated yawn; recovering on foot,
/// hands on knees. Walking he walks, as the others do, and the road moves back under him (25 December 2026; until then the walk
/// with a stop to stretch, the widget's sequence A, on a road that stood still); the stretch is a move of his standing idle.
public enum SceneFrameReels {
    /// The grown-up's and the older man's actions per state, first choice first; each is `<age>.<action>`.
    public static let actions: [SceneFrameState: [String]] = [
        .seated: ["seat"],
        .seatedTired: ["tiredSeat", "seat"],
        .standing: ["stand"],
        .standingTired: ["tell", "stand"],
        .walking: ["walk"],
        .walkingTired: ["tiredWalk", "walk"],
        .running: ["run", "walk"],
        .runningTired: ["tiredRun", "run", "walk"],
        .recovering: ["recover", "tell", "stand"],
    ]

    /// The child's clips per state, first choice first.
    public static let child: [SceneFrameState: [String]] = [
        .seated: ["child.seat"],
        .seatedTired: ["child.seatYawn", "child.seat"],
        .standing: ["child.stand"],
        .standingTired: ["child.tiredYawn", "child.standYawn", "child.stand"],
        .walking: ["child.walk", "child.walkStopStretch"],
        .walkingTired: ["child.tiredWalk", "child.walk"],
        .running: ["child.run", "child.walk"],
        .runningTired: ["child.tiredRun", "child.run", "child.walk"],
        .recovering: ["child.knees", "child.stand"],
    ]

    /// The clips `state` tries at `age`, first choice first.
    public static func clips(_ state: SceneFrameState, age: SceneFrameAge) -> [String] {
        switch age {
        case .child: child[state] ?? []
        case .middle, .old: (actions[state] ?? []).map { "\(age.rawValue).\($0)" }
        }
    }

    /// The clip `state` plays at `age`: the first of its list that `has` holds; when the age has none, the child's (his
    /// drawings cover every state). Nil only when neither does.
    public static func clip(_ state: SceneFrameState, age: SceneFrameAge, has: (String) -> Bool) -> String? {
        if let found = clips(state, age: age).first(where: has) { return found }
        return clips(state, age: .child).first(where: has)
    }
}

/// The clip on screen and the one it dissolves from (`SceneFigurePlayer` keeps one for each picture). A clip either loops,
/// read at the clock's own time (`index(at:fps:count:)`), so it shows the same frame whenever it is asked at the same moment and
/// a change of clip starts the new one wherever its loop is then, or plays a run of its frames once from a moment (an idle
/// state's move, `SceneIdleTimeline`, 2 December 2026), from its first frame, its last held after it ends. Where no in-between
/// is drawn from one clip to another, a change is a dissolve of `dissolve` seconds (Roger's plan page, item 1, 1 December 2026);
/// a move starts and ends at its rest, so its dissolves join like drawings. A transition of posture (Three Ages v4, 16 December
/// 2026, `SceneFrameTransitions`) starts and ends on the pictures it joins, so a change into it cuts, and one out of it into the
/// clip it ends on, where its reel says so (`Reel.joins`: on level ground). A change after a gap longer than `recent` (the app was
/// away, the picture hidden) cuts: nobody watched the old clip.
///
/// It also adds up the ground that passes under him (25 December 2026, `travelled`): for every drawing that gives way to the next,
/// what `Reel.road` says it covers, so the coast's road moves back exactly when and as far as his planted shoe does, and stands
/// where he stands. A stop leaves the walk at its frame 0 and a start joins it there, so no drawing's ground is lost or counted
/// twice at a change; while one clip dissolves into another the road moves by the mix of both.
public struct SceneFramePlayhead: Sendable, Equatable {
    /// One frame of a clip.
    public struct Frame: Sendable, Equatable {
        public let clip: String
        public let index: Int

        public init(clip: String, index: Int) {
            self.clip = clip
            self.index = index
        }
    }

    /// What to draw: `current` at `mix` (0 to 1) over `previous` at 1 − `mix`; no `previous`, `current` alone (`mix` 1).
    public struct Shot: Sendable, Equatable {
        public let current: Frame
        public let previous: Frame?
        public let mix: Double
    }

    /// What plays: a clip's frames, told apart by `name` (another name dissolves).
    public struct Reel: Sendable, Equatable {
        public enum Kind: Sendable, Equatable {
            /// The clip's `count` frames looping at the clock's time.
            case loop(count: Int)
            /// These frames of the clip once from `start` (seconds since the reference date), the last held after.
            case run(frames: [Int], start: TimeInterval)
        }

        public let name: String
        public let clip: String
        public let fps: Int
        public let kind: Kind
        /// For a transition of posture, whose first and last frames are the pictures it joins (`SceneFrameTransitions`): the clip its
        /// last frame is the picture of. A change into it cuts instead of dissolving, and so does one out of it into that clip once it
        /// has played to its end (16 December 2026). Nil: every change dissolves.
        public let joins: String?
        /// The ground each frame of `clip` covers until the next, in the clip's pixels (`SceneFrameTable.Clip.road`); empty where
        /// he stays where he is.
        public let road: [Double]

        public init(name: String, clip: String, fps: Int, kind: Kind, joins: String? = nil, road: [Double] = []) {
            self.name = name
            self.clip = clip
            self.fps = fps
            self.kind = kind
            self.joins = joins
            self.road = road
        }

        /// `clip`'s `count` frames looping at `fps`, named after the clip.
        public static func loop(_ clip: String, fps: Int, count: Int, road: [Double] = []) -> Reel {
            Reel(name: clip, clip: clip, fps: fps, kind: .loop(count: count), road: road)
        }

        /// An idle move as it plays, named after the move and its start.
        public static func run(_ play: SceneIdleTimeline.Play) -> Reel {
            let kind: Kind = .run(frames: play.frames, start: play.start)
            return Reel(name: "\(play.move)@\(play.start)", clip: play.clip, fps: play.fps, kind: kind)
        }

        /// A transition of posture as it plays (`SceneFrameChanges`), named after its clip and start; `cuts` at its joins.
        public static func transition(_ play: SceneFrameChanges.Play, cuts: Bool, road: [Double] = []) -> Reel {
            Reel(
                name: "\(play.clip)@\(play.start)", clip: play.clip, fps: play.fps, kind: .run(frames: play.frames, start: play.start),
                joins: cuts ? play.joins : nil, road: road
            )
        }

        /// When a run's last frame ends; nil for a loop.
        public var end: TimeInterval? {
            guard case .run(let frames, let start) = kind, fps > 0 else { return nil }
            return start + Double(frames.count) / Double(fps)
        }

        /// Its frame at `time`.
        public func frame(at time: TimeInterval) -> Frame {
            switch kind {
            case .loop(let count):
                return Frame(clip: clip, index: SceneFramePlayhead.index(at: time, fps: fps, count: count))
            case .run(let frames, let start):
                guard let first = frames.first else { return Frame(clip: clip, index: 0) }
                guard fps > 0, time.isFinite, start.isFinite else { return Frame(clip: clip, index: first) }
                let tick: Double = ((time - start) * Double(fps)).rounded(.down)
                let step: Int = Int(min(max(tick, 0), Double(frames.count - 1)))
                return Frame(clip: clip, index: frames[step])
            }
        }

        /// Which of its drawings shows at `time`, counted without wrapping: a loop's from the clock's zero, a run's from its own
        /// start, its last held after it ends. `joining`: the moment is one where a run starts or ends, which a loop meets at a
        /// whole drawing but for the clock's rounding.
        func tick(at time: TimeInterval, joining: Bool = false) -> Int {
            guard fps > 0, time.isFinite else { return 0 }
            switch kind {
            case .loop:
                return Int((time * Double(fps)).rounded(joining ? .toNearestOrAwayFromZero : .down))
            case .run(let frames, let start):
                guard start.isFinite else { return 0 }
                let tick: Double = ((time - start) * Double(fps)).rounded(joining ? .toNearestOrAwayFromZero : .down)
                return Int(min(max(tick, 0), Double(max(frames.count - 1, 0))))
            }
        }

        /// The ground (the clip's pixels) that passes while its drawings go from the one at tick `from` to the one at tick `to`; for a
        /// run, up to the number of its frames, where its last has given way to what follows.
        func ground(from: Int, to: Int) -> Double {
            guard to > from, !road.isEmpty else { return 0 }
            switch kind {
            case .loop(let count):
                guard count > 0, road.count == count else { return 0 }
                let first: Int = ((from % count) + count) % count
                let rest: Double = (0..<((to - from) % count)).reduce(0) { sum, step in sum + road[(first + step) % count] }
                return Double((to - from) / count) * road.reduce(0, +) + rest
            case .run(let frames, _):
                let passed: ArraySlice<Int> = frames[min(max(from, 0), frames.count)..<min(max(to, 0), frames.count)]
                return passed.reduce(0) { sum, frame in sum + (road.indices.contains(frame) ? road[frame] : 0) }
            }
        }
    }

    /// How long a change of clip dissolves (seconds).
    public static let dissolve: TimeInterval = 0.3
    /// The longest gap between two frames over which a change of clip still dissolves (seconds).
    public static let recent: TimeInterval = 1
    /// The longest gap between two frames over which the road goes on (seconds): over a longer one the picture was held (a sheet
    /// pulled down and let go, the app away), and the road goes on from where it was instead of leaping to where he would have been.
    static let stride: TimeInterval = 0.25

    private var reel: Reel?
    private var outgoing: Reel?
    private var changedAt: TimeInterval = 0
    private var lastTime: TimeInterval?
    /// The tick of the reel on screen, and of the one dissolving out, up to which the ground is in `travelled`.
    private var tick: Int = 0
    private var outgoingTick: Int = 0
    /// How far the ground has passed under him since the picture began, in the clips' pixels.
    public private(set) var travelled: Double = 0

    public init() {}

    /// When the run on screen (an idle move, a transition) ends; nil while a loop plays.
    public var busyUntil: TimeInterval? { reel?.end }

    /// The frame of a loop of `count` frames at `fps` frames a second at `time` (seconds, any epoch): frame 0 at every whole
    /// multiple of the loop's length. 0 for an empty loop or a time that is not a finite number.
    public static func index(at time: TimeInterval, fps: Int, count: Int) -> Int {
        guard count > 0, fps > 0, time.isFinite else { return 0 }
        let ticks: Double = (time * Double(fps)).rounded(.down)
        let whole: Double = ticks - (ticks / Double(count)).rounded(.down) * Double(count)
        return min(max(Int(whole), 0), count - 1)
    }

    /// Plays `reel` at `time`: the shot to draw. A time before the last one asked (another request) starts afresh, with no
    /// dissolve, the road where it was.
    public mutating func advance(_ reel: Reel, at time: TimeInterval) -> Shot {
        if let last = lastTime, time < last {
            let travelled: Double = travelled
            self = SceneFramePlayhead()
            self.travelled = travelled
        }
        let gap: TimeInterval = lastTime.map { time - $0 } ?? .infinity
        let left: Double = self.reel?.name == reel.name ? 0 : change(to: reel, at: time, after: gap)
        self.reel = reel
        lastTime = time
        let mix: Double = mix(at: time)
        let gone: Double = left + goOn(to: time, mix: mix)
        if gap <= Self.stride { travelled += gone }
        if mix >= 1 { outgoing = nil }
        let current: Frame = reel.frame(at: time)
        guard let outgoing else { return Shot(current: current, previous: nil, mix: 1) }
        return Shot(current: current, previous: outgoing.frame(at: time), mix: mix)
    }

    /// How far the dissolve under way has come at `time` (0 to 1); 1 without one.
    private func mix(at time: TimeInterval) -> Double {
        outgoing == nil ? 1 : min(1, max(0, (time - changedAt) / Self.dissolve))
    }

    /// Another reel takes over at `time`, `gap` seconds after the last frame: whether the one before dissolves out, and from which
    /// of their drawings the road goes on. Returns the ground the one before still covered.
    private mutating func change(to reel: Reel, at time: TimeInterval, after gap: TimeInterval) -> Double {
        // Into a transition it cuts (its first frame is the picture it leaves), and out of one that has played to its end into the
        // clip it joins (its last frame is that clip's picture): the same picture goes on, and with it a dissolve under way. Every
        // other change dissolves: out of a transition left part-way, and out of one at whose end the day asks for something else
        // (until 26 December 2026 he then went from sitting to running in one frame). In the first half of a dissolve the new clip
        // takes the place of the one coming in: what fades out still shows more, and it would go in one frame.
        let old: Reel? = self.reel
        let ended: TimeInterval? = old?.end.flatMap { time >= $0 ? $0 : nil }
        let cuts: Bool = reel.joins != nil || (ended != nil && old?.joins == reel.clip)
        let goesOn: Bool = cuts || (gap <= Self.recent && mix(at: time) < 0.5)
        if !goesOn {
            outgoing = gap <= Self.recent ? old : nil
            changedAt = time
        }
        // The moment the one gave way to the other: where the old run ended or the new one began, a little before `time`; an undrawn
        // change, now.
        var join: TimeInterval? = ended
        if ended == nil, case .run(_, let start) = reel.kind, start <= time, start > time - gap { join = start }
        let from: Int = tick
        tick = reel.tick(at: join ?? time, joining: join != nil)
        guard let old else { return 0 }
        var last: Int = max(old.tick(at: join ?? time, joining: join != nil), from)
        if ended != nil, case .run(let frames, _) = old.kind { last = frames.count }
        let left: Double = old.ground(from: from, to: last)
        guard !goesOn else { return mix(at: time) * left }
        outgoingTick = last
        return left
    }

    /// The ground the reel on screen covers until `time`; while another dissolves out, the mix of both.
    private mutating func goOn(to time: TimeInterval, mix: Double) -> Double {
        guard let reel else { return 0 }
        let now: Int = max(reel.tick(at: time), tick)
        let own: Double = reel.ground(from: tick, to: now)
        tick = now
        // A run that has ended fades out on its last picture (a start, on a slope): the road goes on with what replaces it.
        guard let outgoing, outgoing.end.map({ time < $0 }) ?? true else { return own }
        let its: Int = max(outgoing.tick(at: time), outgoingTick)
        let other: Double = outgoing.ground(from: outgoingTick, to: its)
        outgoingTick = its
        return mix * own + (1 - mix) * other
    }

    /// Plays `clip` looping at `time`: the shot to draw. `frames` gives a clip's rate and length.
    public mutating func advance(to clip: String, at time: TimeInterval, frames: (String) -> (fps: Int, count: Int)) -> Shot {
        let shape: (fps: Int, count: Int) = frames(clip)
        return advance(.loop(clip, fps: shape.fps, count: shape.count), at: time)
    }
}

/// The packer's table of frames (`drawn-home.json`, tools/drawn-home/pack.py, format `longroad-drawn-home` version 1): for each
/// clip the file holding its frames one after another, the rate it plays at, the size every frame shares (pixels), the origin
/// pixel (figure space's origin, the ground point under the standing hip), each frame's byte range in the file and, since 25
/// December 2026, the ground each frame of a walk covers; and, since 3 December 2026, the moves table (`SceneMoves`,
/// tools/drawn-moves/moves.json) the idle states compose their moves from.
public struct SceneFrameTable: Sendable, Equatable {
    public struct Clip: Sendable, Equatable {
        public let file: String
        public let fps: Int
        public let width: Int
        public let height: Int
        public let originX: Double
        public let originY: Double
        /// Each frame's byte range in `file`, in order.
        public let frames: [Range<Int>]
        /// How its frames meet the ground (`SceneFrameGround`, 2 December 2026); nil, drawn as packed (a table from before).
        public let ground: SceneFrameGround?
        /// How far the ground passes under him from each frame to the next, in the clip's pixels (25 December 2026,
        /// tools/drawn-home/road.py): what the coast's road moves back by (`SceneFramePlayhead.travelled`). Empty for a clip that
        /// stays where it is, and in a table from before.
        public let road: [Double]
    }

    public enum ReadError: Error, Equatable {
        case notTheTable(String)
        case badClip(String, String)
    }

    public static let format: String = "longroad-drawn-home"
    public static let version: Int = 1

    /// Pixels to one figure unit (one pixel of the illustrator's PSD), every clip's.
    public let pixelsPerUnit: Double
    public let clips: [String: Clip]
    /// The idle states' moves (2 December 2026); nil in a table from before: each state plays its own clip (`SceneFrameReels`).
    public let moves: SceneMoves?

    /// The table in `data`; an error naming what is wrong when it is not this format and version, a rate does not divide 30
    /// (Home's clock), a size or origin is not a positive or finite number, the frames' ranges do not follow one another from
    /// the file's start, a clip's ground (optional since 2 December 2026, `SceneFrameGround`; its lean optional since 5 December
    /// 2026, the lean's weights since 6 December, one a frame) names no bend or holds numbers it refuses, its road (optional since
    /// 25 December 2026) is not one number a frame, none below 0, or its moves (optional since 2 December 2026) are ones
    /// `SceneMoves.read(_:)` refuses.
    public static func read(_ data: Data) throws -> SceneFrameTable {
        let raw: Raw
        do {
            raw = try JSONDecoder().decode(Raw.self, from: data)
        } catch {
            throw ReadError.notTheTable("not JSON of the table's shape: \(error)")
        }
        guard raw.format == format, raw.version == version else {
            throw ReadError.notTheTable("\(raw.format) version \(raw.version), not \(format) version \(version)")
        }
        guard raw.pixelsPerUnit.isFinite, raw.pixelsPerUnit > 0 else {
            throw ReadError.notTheTable("pixelsPerUnit \(raw.pixelsPerUnit)")
        }
        var clips: [String: Clip] = [:]
        for (name, clip) in raw.clips {
            clips[name] = try Self.clip(name, clip)
        }
        var moves: SceneMoves?
        if let given = raw.moves {
            do {
                moves = try SceneMoves.read(given)
            } catch {
                throw ReadError.notTheTable("moves: \(error)")
            }
        }
        return SceneFrameTable(pixelsPerUnit: raw.pixelsPerUnit, clips: clips, moves: moves)
    }

    private static func clip(_ name: String, _ raw: Raw.Clip) throws -> Clip {
        guard raw.fps > 0, 30 % raw.fps == 0 else { throw ReadError.badClip(name, "\(raw.fps) fps does not divide 30") }
        guard raw.size.count == 2, raw.size[0] > 0, raw.size[1] > 0 else { throw ReadError.badClip(name, "size \(raw.size)") }
        guard raw.originPx.count == 2, raw.originPx.allSatisfy(\.isFinite) else {
            throw ReadError.badClip(name, "origin \(raw.originPx)")
        }
        guard !raw.file.isEmpty, !raw.file.contains("/") else { throw ReadError.badClip(name, "file \(raw.file)") }
        var ranges: [Range<Int>] = []
        var end: Int = 0
        for pair in raw.frames {
            guard pair.count == 2, pair[0] == end, pair[1] > 0 else {
                throw ReadError.badClip(name, "frame \(ranges.count) at \(pair), the last ended at \(end)")
            }
            ranges.append(pair[0]..<(pair[0] + pair[1]))
            end = pair[0] + pair[1]
        }
        guard !ranges.isEmpty else { throw ReadError.badClip(name, "no frames") }
        var ground: SceneFrameGround?
        if let given = raw.ground {
            // The lean (5 December 2026) is optional: a ground without one stands upright, as before it. Its weights (6 December
            // 2026), when given, are one a frame.
            var lean: SceneFrameGround.Lean? = .upright
            if let shares = given.lean {
                lean = SceneFrameGround.Lean(uphill: shares.uphill, downhill: shares.downhill, weights: shares.weights)
                if let weights = shares.weights, weights.count != ranges.count { lean = nil }
            }
            guard let bend = SceneFrameGround.Bend(rawValue: given.bend), let drop = SceneFrameGround.Drop(rawValue: given.drop),
                  let lean,
                  let read = SceneFrameGround(
                      bend: bend, from: given.from, to: given.to, body: given.body, drop: drop, part: given.part,
                      contact: given.contact, lean: lean
                  )
            else { throw ReadError.badClip(name, "ground \(given)") }
            ground = read
        }
        let road: [Double] = raw.road ?? []
        guard road.isEmpty || road.count == ranges.count, road.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
            throw ReadError.badClip(name, "road \(road)")
        }
        return Clip(file: raw.file, fps: raw.fps, width: raw.size[0], height: raw.size[1], originX: raw.originPx[0],
                    originY: raw.originPx[1], frames: ranges, ground: ground, road: road)
    }

    private struct Raw: Decodable {
        struct Clip: Decodable {
            let file: String
            let fps: Int
            let size: [Int]
            let originPx: [Double]
            let frames: [[Int]]
            let ground: Ground?
            let road: [Double]?
        }

        struct Ground: Decodable {
            struct Lean: Decodable {
                let uphill: Double
                let downhill: Double
                let weights: [Double]?
            }

            let bend: String
            let from: Double
            let to: Double
            let body: Double
            let drop: String
            let part: Double
            let contact: Double
            let lean: Lean?
        }

        let format: String
        let version: Int
        let pixelsPerUnit: Double
        let clips: [String: Clip]
        let moves: SceneMoves.Raw?
    }
}
