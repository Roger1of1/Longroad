import Foundation

// The drawn figure's moves and how each idle state composes them (2 December 2026). Roger: the standing figure sometimes stops
// moving, and it should change every few seconds so it looks alive, composed from packs of actions that can be reused rather
// than forced ("我希望你不是硬把它弄成灵活，而是把那些动作的组件包去把它组合起来，因为我要可持续发展、可利用复用"). One table holds the
// packs and the compositions, tools/drawn-moves/moves.json, which the packer embeds in the frames' table (tools/drawn-home/
// pack.py) and the widget's bake reads too: a pack drawn later plays by itself where a composition names it.

/// The moves table (`moves` in the frames' table, tools/drawn-moves/moves.json): the packs (`Move`, one run of one drawn clip's
/// frames from its age's rest back to it), the names composed but not drawn yet (`planned`), and each idle state's composition at
/// each age (`Idle`). `SceneFrameTable.idleCell(_:age:)` resolves a composition against the drawn clips.
public struct SceneMoves: Sendable, Equatable {
    /// One pack: frames `first` to `last` of `clip` (both played; nil: the whole clip), `times` through, `hold` frame held a
    /// little longer on each play, and at least `cooldown` seconds (drawn per play) before it plays again.
    public struct Move: Sendable, Equatable {
        public let clip: String
        public let first: Int?
        public let last: Int?
        public let times: Int
        public let hold: Hold?
        public let cooldown: ClosedRange<Double>
    }

    /// A frame of the clip (its index in the clip) held `seconds` longer, drawn per play.
    public struct Hold: Sendable, Equatable {
        public let frame: Int
        public let seconds: ClosedRange<Double>
    }

    /// One idle state's composition at one age: the clip it rests on, and the moves it draws by weight.
    public struct Idle: Sendable, Equatable {
        public let rest: String
        /// Seconds from a glance's start to its first move, drawn.
        public let first: ClosedRange<Double>
        /// Seconds from one move's end to the next one's start, drawn (longer while every other move cools down).
        public let every: ClosedRange<Double>
        /// The moves and their weights, by name.
        public let moves: [String: Double]
    }

    public enum ReadError: Error, Equatable {
        case badMoves(String)
    }

    public static let format: String = "longroad-drawn-moves"
    public static let version: Int = 1

    public let moves: [String: Move]
    public let planned: Set<String>
    /// By `<age>.<state>` (`SceneFrameAge`, `SceneFrameState` raw values).
    public let idles: [String: Idle]

    /// The table's key for `state` at `age`.
    public static func key(_ state: SceneFrameState, age: SceneFrameAge) -> String {
        "\(age.rawValue).\(state.rawValue)"
    }

    struct Raw: Decodable {
        struct Move: Decodable {
            let clip: String
            let frames: [Int]?
            let times: Int?
            let hold: Hold?
            let cooldown: [Double]
        }

        struct Hold: Decodable {
            let frame: Int
            let seconds: [Double]
        }

        struct Idle: Decodable {
            let rest: String
            let first: [Double]
            let every: [Double]
            let moves: [String: Double]
        }

        let format: String
        let version: Int
        let moves: [String: Move]
        let planned: [String]
        let idles: [String: Idle]
    }

    /// The table in `data` (tools/drawn-moves/moves.json); an error naming what is wrong when it is not this format and version
    /// or holds what `read(_:)` refuses.
    public static func read(_ data: Data) throws -> SceneMoves {
        let raw: Raw
        do {
            raw = try JSONDecoder().decode(Raw.self, from: data)
        } catch {
            throw ReadError.badMoves("not JSON of the moves' shape: \(error)")
        }
        return try read(raw)
    }

    /// The table `raw` holds; an error naming what is wrong when it is not this format and version, a range is not two finite
    /// numbers from 0 up in order, a move's frames are not two in order from 0, it plays fewer than once, its hold is not one of
    /// its frames, a weight is not a finite number from 0, or a composition names a move neither drawn nor planned.
    static func read(_ raw: Raw) throws -> SceneMoves {
        guard raw.format == format, raw.version == version else {
            throw ReadError.badMoves("\(raw.format) version \(raw.version), not \(format) version \(version)")
        }
        var moves: [String: Move] = [:]
        for (name, move) in raw.moves {
            moves[name] = try Self.move(name, move)
        }
        let planned: Set<String> = Set(raw.planned)
        if let both = planned.intersection(moves.keys).sorted().first {
            throw ReadError.badMoves("\(both) is drawn and planned")
        }
        var idles: [String: Idle] = [:]
        for (key, idle) in raw.idles {
            for (name, weight) in idle.moves {
                guard moves[name] != nil || planned.contains(name) else {
                    throw ReadError.badMoves("\(key): \(name) is neither drawn nor planned")
                }
                guard weight.isFinite, weight >= 0 else { throw ReadError.badMoves("\(key): \(name) weighs \(weight)") }
            }
            idles[key] = Idle(
                rest: idle.rest, first: try range(idle.first, "\(key) first"), every: try range(idle.every, "\(key) every"),
                moves: idle.moves
            )
        }
        return SceneMoves(moves: moves, planned: planned, idles: idles)
    }

    private static func move(_ name: String, _ raw: Raw.Move) throws -> Move {
        var first: Int?
        var last: Int?
        if let frames = raw.frames {
            guard frames.count == 2, frames[0] >= 0, frames[0] <= frames[1] else {
                throw ReadError.badMoves("\(name): frames \(frames)")
            }
            first = frames[0]
            last = frames[1]
        }
        let times: Int = raw.times ?? 1
        guard times >= 1 else { throw ReadError.badMoves("\(name): plays \(times) times") }
        var hold: Hold?
        if let given = raw.hold {
            let inside: Bool = given.frame >= (first ?? 0) && given.frame <= (last ?? Int.max)
            guard inside else { throw ReadError.badMoves("\(name): holds frame \(given.frame), not one of its frames") }
            hold = Hold(frame: given.frame, seconds: try range(given.seconds, "\(name) hold"))
        }
        let cooldown: ClosedRange<Double> = try range(raw.cooldown, "\(name) cooldown")
        return Move(clip: raw.clip, first: first, last: last, times: times, hold: hold, cooldown: cooldown)
    }

    private static func range(_ pair: [Double], _ what: String) throws -> ClosedRange<Double> {
        guard pair.count == 2, pair.allSatisfy(\.isFinite), pair[0] >= 0, pair[0] <= pair[1] else {
            throw ReadError.badMoves("\(what) \(pair)")
        }
        return pair[0]...pair[1]
    }
}

/// One idle state's composition at one age as it plays (`SceneFrameTable.idleCell(_:age:)`): the rest clip and the drawn moves,
/// each with the clip frames it plays, so the timeline (`SceneIdleTimeline`) needs nothing else.
public struct SceneIdleCell: Sendable, Equatable {
    /// One drawn move as it plays.
    public struct Pick: Sendable, Equatable {
        public let move: String
        public let weight: Double
        public let clip: String
        /// The clip's rate (frames a second).
        public let fps: Int
        /// The clip's frames in the order they play, every pass (the hold not included).
        public let frames: [Int]
        /// Where in `frames` the hold's frame first plays, and for how long it may be held (seconds, drawn per play).
        public let hold: (index: Int, seconds: ClosedRange<Double>)?
        public let cooldown: ClosedRange<Double>

        public init(
            move: String, weight: Double, clip: String, fps: Int, frames: [Int],
            hold: (index: Int, seconds: ClosedRange<Double>)? = nil, cooldown: ClosedRange<Double>
        ) {
            self.move = move
            self.weight = weight
            self.clip = clip
            self.fps = fps
            self.frames = frames
            self.hold = hold
            self.cooldown = cooldown
        }

        public static func == (a: Pick, b: Pick) -> Bool {
            a.move == b.move && a.weight == b.weight && a.clip == b.clip && a.fps == b.fps && a.frames == b.frames
                && a.hold?.index == b.hold?.index && a.hold?.seconds == b.hold?.seconds && a.cooldown == b.cooldown
        }
    }

    /// `<age>.<state>`.
    public let key: String
    public let rest: String
    public let first: ClosedRange<Double>
    public let every: ClosedRange<Double>
    /// The drawn moves with a weight above 0, by name.
    public let picks: [Pick]

    public init(key: String, rest: String, first: ClosedRange<Double>, every: ClosedRange<Double>, picks: [Pick]) {
        self.key = key
        self.rest = rest
        self.first = first
        self.every = every
        self.picks = picks.sorted { $0.move < $1.move }
    }
}

extension SceneFrameTable {
    /// The composition `state` plays at `age`, resolved against the drawn clips: nil when the table has no moves, the state no
    /// composition at that age (walking, running), its rest clip is not drawn, or none of its moves is (the state's own clip
    /// then plays, `SceneFrameReels`). A move whose clip is not drawn, or whose frames the clip does not hold, is left out as a
    /// planned one is.
    public func idleCell(_ state: SceneFrameState, age: SceneFrameAge) -> SceneIdleCell? {
        let key: String = SceneMoves.key(state, age: age)
        guard let moves, let idle = moves.idles[key], clips[idle.rest] != nil else { return nil }
        var picks: [SceneIdleCell.Pick] = []
        for (name, weight) in idle.moves where weight > 0 {
            guard let move = moves.moves[name], let clip = clips[move.clip], let pick = Self.pick(name, move, weight, clip) else {
                continue
            }
            picks.append(pick)
        }
        guard !picks.isEmpty else { return nil }
        return SceneIdleCell(key: key, rest: idle.rest, first: idle.first, every: idle.every, picks: picks)
    }

    private static func pick(_ name: String, _ move: SceneMoves.Move, _ weight: Double, _ clip: Clip) -> SceneIdleCell.Pick? {
        let count: Int = clip.frames.count
        let first: Int = move.first ?? 0
        let last: Int = move.last ?? count - 1
        guard first >= 0, first <= last, last < count, clip.fps > 0 else { return nil }
        let pass: [Int] = Array(first...last)
        let frames: [Int] = Array(repeating: pass, count: move.times).flatMap { $0 }
        var hold: (index: Int, seconds: ClosedRange<Double>)?
        if let given = move.hold, let index = pass.firstIndex(of: given.frame) {
            hold = (index, given.seconds)
        }
        return SceneIdleCell.Pick(
            move: name, weight: weight, clip: move.clip, fps: clip.fps, frames: frames, hold: hold, cooldown: move.cooldown
        )
    }
}
