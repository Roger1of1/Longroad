import Foundation

/// What an idle state plays from a glance on (2 December 2026; the moves table, `SceneMoves`): the moves of its composition
/// (`SceneIdleCell`) one after another, the rest clip between them. Roger: the figure should change every few seconds and look
/// alive, and never be forced into it ("不是硬把它弄成灵活"); the idle research of 17 November 2026
/// (docs/research/2026-11-17-idle-animation-glanceable-pet.md) asks for one caused move early in each glance, random gaps, never
/// the same move twice in a row and a little variety in each play. So:
///
/// - the first move starts `first` seconds after the glance starts (`anchor`), the next `every` seconds after one ends;
/// - each is drawn by weight from the composition's drawn moves, never the one just played while another is ready, nor the one
///   the glance before opened with (`avoid`);
/// - a move waits until its own `cooldown` after it last ended has passed (a composition with one drawn move plays it at that
///   pace, not every few seconds: one move every few seconds would read as a tic);
/// - its hold frame is held a little longer on each play, drawn per play.
///
/// Pure and deterministic: the same composition, anchor and seed play the same moves whenever and however often they are asked
/// (mulberry32, as the rig's idle picks), so a frame asked twice, or out of order, shows the same thing.
public struct SceneIdleTimeline: Sendable, Equatable {
    /// One move as it plays: `frames` of `clip` (its hold included) at `fps`, from `start` (seconds since the reference date).
    public struct Play: Sendable, Equatable {
        public let move: String
        public let clip: String
        public let fps: Int
        public let frames: [Int]
        public let start: TimeInterval

        /// When its last frame ends.
        public var end: TimeInterval { start + Double(frames.count) / Double(fps) }
    }

    /// The composition it plays.
    public let cell: SceneIdleCell
    /// When the glance started (seconds since the reference date).
    public let anchor: TimeInterval
    public let seed: UInt32
    /// The move the glance before opened with.
    public let avoid: String?
    /// The move this glance opens with.
    public private(set) var opener: String?

    private var random: SceneSeededRandom
    /// The plays so far, in order (the oldest dropped once long past, `keep`).
    private var plays: [Play] = []
    /// The earliest the next move may start (a cooldown may hold it back further).
    private var next: TimeInterval
    /// The move played last, which the next draw leaves out while another is ready.
    private var last: String?
    /// When each move played may play again.
    private var ready: [String: TimeInterval] = [:]
    /// Whether plays were dropped: a time before the kept ones is played again from the anchor.
    private var dropped = false

    /// How long a play is kept after it ends, behind the latest time asked (seconds).
    static let keep: TimeInterval = 120

    /// Starts a glance at `anchor`: its first move drawn now.
    public init(cell: SceneIdleCell, anchor: TimeInterval, seed: UInt32, avoid: String? = nil) {
        self.cell = cell
        self.anchor = anchor
        self.seed = seed
        self.avoid = avoid
        random = SceneSeededRandom(seed: seed)
        next = anchor + random.uniform(cell.first)
        last = avoid
        draw()
        opener = plays.first?.move
    }

    /// A glance's seed: its composition's key and the millisecond it started.
    public static func seed(key: String, anchor: TimeInterval) -> UInt32 {
        var hash: UInt32 = 2_166_136_261
        for byte in key.utf8 {
            hash = (hash ^ UInt32(byte)) &* 16_777_619
        }
        let millisecond: Double = anchor.isFinite ? (anchor * 1000).rounded(.down) : 0
        let clamped: Double = min(max(millisecond, -9.0e18), 9.0e18)
        return hash ^ UInt32(truncatingIfNeeded: Int64(clamped))
    }

    /// The move playing at `time`; nil while it rests (and before the anchor).
    public mutating func play(at time: TimeInterval) -> Play? {
        guard time.isFinite, time >= anchor else { return nil }
        reach(time)
        guard let found = plays.last(where: { $0.start <= time }) else { return nil }
        return time < found.end ? found : nil
    }

    /// The first move to start after `time` (drawn as needed).
    public mutating func upcoming(after time: TimeInterval) -> Play? {
        guard time.isFinite else { return nil }
        reach(max(time, anchor))
        return plays.first { $0.start > time }
    }

    /// Draws moves until one starts after `time`, playing them again from the anchor when `time` is before the plays kept, and
    /// drops those long past.
    private mutating func reach(_ time: TimeInterval) {
        if dropped, let kept = plays.first, time < kept.start {
            self = SceneIdleTimeline(cell: cell, anchor: anchor, seed: seed, avoid: avoid)
        }
        while let latest = plays.last, latest.start <= time {
            let count: Int = plays.count
            draw()
            if plays.count == count { break }
        }
        if let stale = plays.firstIndex(where: { $0.end >= time - Self.keep }), stale > 0 {
            plays.removeFirst(stale)
            dropped = true
        }
    }

    /// Draws the next move: by weight among the moves ready when it may start, leaving out the one played last while another
    /// is ready; then its hold, its cooldown and the gap after it.
    private mutating func draw() {
        var choices: [SceneIdleCell.Pick] = cell.picks
        if let last, choices.contains(where: { $0.move != last }) {
            choices.removeAll { $0.move == last }
        }
        let readiness: [Double] = choices.map { ready[$0.move] ?? -Double.infinity }
        guard let earliest = readiness.min() else { return }
        let start: TimeInterval = max(next, earliest)
        let eligible: [SceneIdleCell.Pick] = choices.filter { (ready[$0.move] ?? -Double.infinity) <= start }
        guard let fallback = eligible.last else { return }
        let total: Double = eligible.reduce(0) { $0 + $1.weight }
        var remaining: Double = random.next() * total
        var picked: SceneIdleCell.Pick = fallback
        for choice in eligible {
            remaining -= choice.weight
            if remaining < 0 {
                picked = choice
                break
            }
        }
        var frames: [Int] = picked.frames
        if let hold = picked.hold, frames.indices.contains(hold.index) {
            let extra: Int = Int((random.uniform(hold.seconds) * Double(picked.fps)).rounded())
            if extra > 0 {
                frames.insert(contentsOf: repeatElement(frames[hold.index], count: extra), at: hold.index + 1)
            }
        }
        let play = Play(move: picked.move, clip: picked.clip, fps: picked.fps, frames: frames, start: start)
        plays.append(play)
        ready[picked.move] = play.end + random.uniform(picked.cooldown)
        last = picked.move
        next = play.end + random.uniform(cell.every)
    }
}

/// The glances at one picture's idle figure (`SceneFigureFrames` keeps one): a glance starts when an idle state's composition
/// first plays, when another one takes over (the state or the age changed), and when the picture comes back after `newGlance`
/// seconds or more away; a shorter absence goes on with the glance under way. Each glance opens with another move than the
/// glance before at the same composition, while another is drawn. Pure, so it runs on Linux as the timeline does.
public struct SceneIdleGlances: Sendable, Equatable {
    /// The shortest time away after which the picture coming back is a new glance (seconds; the idle research of 17 November
    /// 2026: 10 s away re-arms the opening move, a shorter absence goes on).
    public static let newGlance: TimeInterval = 10

    /// The glance under way.
    public private(set) var timeline: SceneIdleTimeline?
    /// The latest time asked.
    private var asked: TimeInterval = -Double.infinity
    /// The move each composition's last glance opened with, by its key.
    public private(set) var openers: [String: String] = [:]

    public init() {}

    /// The move `cell` plays at `time`, and the next one to start after it.
    public mutating func play(
        _ cell: SceneIdleCell, at time: TimeInterval
    ) -> (now: SceneIdleTimeline.Play?, next: SceneIdleTimeline.Play?) {
        guard time.isFinite else { return (nil, nil) }
        var current: SceneIdleTimeline
        if let timeline, timeline.cell.key == cell.key, time >= timeline.anchor, time - asked < Self.newGlance {
            current = timeline
            asked = max(asked, time)
        } else {
            current = SceneIdleTimeline(
                cell: cell, anchor: time, seed: SceneIdleTimeline.seed(key: cell.key, anchor: time), avoid: openers[cell.key]
            )
            if let opener = current.opener { openers[cell.key] = opener }
            asked = time
        }
        let now: SceneIdleTimeline.Play? = current.play(at: time)
        let next: SceneIdleTimeline.Play? = current.upcoming(after: time)
        timeline = current
        return (now, next)
    }

    /// No composition plays (a walk, a run, a state with no drawn move): the glance under way ends.
    public mutating func leave() {
        timeline = nil
    }
}

/// The idle timeline's seeded random source: mulberry32, uniform in [0, 1), as the rig's (`Mulberry32` in FigureRig, the lab's
/// FORMAT.md "Random numbers").
struct SceneSeededRandom: Sendable, Equatable {
    var state: UInt32

    init(seed: UInt32) { state = seed }

    mutating func next() -> Double {
        state = state &+ 0x6D2B_79F5
        var t: UInt32 = (state ^ (state >> 15)) &* (state | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    /// Uniform in [lower, upper).
    mutating func uniform(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * next()
    }
}
