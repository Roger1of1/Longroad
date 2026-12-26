import Foundation

/// The drawn figure's changes of posture on the scene Home (Three Ages v4, 16 December 2026). Roger, 15 December 2026, of a
/// figure that stopped dead and flashed into a seat: "完全没有衔接动作，也没有灵性，这就非常不好" (no connecting movement and no
/// life). So where a transition is drawn, a change from one posture's clip to another's plays it once instead of dissolving:
/// walking to standing the stop, standing to walking the start, standing to seated the sit, seated to standing the rise; walking
/// to seated the stop then the sit, seated to walking the rise then the start. Each transition's first frame is its start clip's
/// picture (a rest, or the walk's frame 0) and its last its end clip's, pixel for pixel (tools/widget-bake/drawn-ages/ages.json's
/// `transitions`), so the joins are cuts (`SceneFramePlayhead.Reel.joins`). Everything plays in place, as Home's walk does: the
/// picture does not scroll.
///
/// Which posture is shown comes from the day's data and changes mostly while nobody looks. The rules:
/// - The posture last shown is remembered (`shown`). When the clip asked for differs from it and a path is drawn, the path is
///   planned once; once it has played, the new posture is the one remembered, so a later glance shows it without replaying.
/// - A change seen at the start of a glance (the picture back after `SceneIdleGlances.newGlance` seconds or more away) waits
///   `glanceDelay` (seeded per change and glance), so the old posture shows first and the change then plays.
/// - A change during a glance plays at once, after the idle move on screen ends (`notBefore`).
/// - A stop starts when the walk loop is at its frame 0 (the loop follows the clock), and a start is timed so that it ends where
///   the walk's frame 0 is due; the walk takes over from there (the start's last frame is the walk's frame 0, so it is not
///   played twice). Until the first transition starts, the clip shown before holds (`Showing.holding`).
/// - A change asked while a path plays waits for it to end, then plans from where it ended.
/// - No path (another age, the child, the run, a clip not drawn, a focus walk that travels): the clip shown changes as before.
///   A focus walk that starts travelling while a change is planned or playing ends it there: the clip asked for shows at once,
///   dissolved from a transition left part-way.
///
/// Pure and deterministic: the same requests at the same times plan the same plays.
public enum SceneFrameTransitions {
    /// The poses a transition joins, by the clip's action (`<age>.<action>`).
    static let poses: Set<String> = ["walk", "stand", "seat"]

    /// The transitions from one pose to another, in order.
    static let paths: [String: [String]] = [
        "walk>stand": ["stop"],
        "stand>walk": ["start"],
        "stand>seat": ["sit"],
        "seat>stand": ["rise"],
        "walk>seat": ["stop", "sit"],
        "seat>walk": ["rise", "start"],
    ]

    /// The transition clips that play from clip `from` to clip `to` (`<age>.<action>` each), in order: none when they are the
    /// same, of two ages, not both a walk, a stand or a seat, or when one of the transitions is not drawn (`has`).
    public static func path(from: String, to: String, has: (String) -> Bool) -> [String] {
        let start: [Substring] = from.split(separator: ".")
        let end: [Substring] = to.split(separator: ".")
        guard start.count == 2, end.count == 2, start[0] == end[0], from != to,
              poses.contains(String(start[1])), poses.contains(String(end[1])),
              let actions = paths["\(start[1])>\(end[1])"]
        else { return [] }
        let clips: [String] = actions.map { "\(start[0]).\($0)" }
        return clips.allSatisfy(has) ? clips : []
    }

    /// Whether `clip` is a walk (`<age>.walk`): a stop leaves it at its frame 0, a start joins it there.
    static func isWalk(_ clip: String) -> Bool { clip.hasSuffix(".walk") }
}

/// The plays of the changes of posture one picture's figure goes through (`SceneFigurePlayer` keeps one; the rules are
/// `SceneFrameTransitions`').
public struct SceneFrameChanges: Sendable, Equatable {
    /// One transition as it plays: `frames` of `clip` at `fps` from `start` (seconds since the reference date).
    public struct Play: Sendable, Equatable {
        public let clip: String
        public let fps: Int
        public let frames: [Int]
        public let start: TimeInterval
        /// The clip its last frame is the picture of, or gives way to: the next transition's, or the one the change leads to.
        public let joins: String

        /// When its last frame ends.
        public var end: TimeInterval { start + Double(frames.count) / Double(fps) }
    }

    /// What the figure shows at a time.
    public enum Showing: Sendable, Equatable {
        /// The clip asked for, as before (its idle moves, its loop).
        case settled
        /// A change is planned: the clip shown before it holds until the first transition starts.
        case holding(String)
        /// A transition plays.
        case playing(Play)
    }

    /// How long a change seen at a glance's start waits before it plays (seconds, drawn per change and glance).
    public static let glanceDelay: ClosedRange<Double> = 0.6...1.4
    /// A request this much before the latest one asked is another request (a still, a test): the record starts afresh.
    static let recent: TimeInterval = 1

    /// The clip last shown settled, the one a change starts from; nil before the first request.
    public private(set) var shown: String?
    /// The plays planned, in order, and the clips they lead from and to.
    public private(set) var plan: [Play] = []
    private var planFrom: String?
    private var planTo: String?
    /// The latest time asked.
    private var asked: TimeInterval = -Double.infinity

    public init() {}

    /// What shows at `time` when the day's state plays `target` (its rest or its clip). `shape` gives a clip's rate and frame
    /// count (nil: not drawn). `notBefore`: when the idle move on screen ends (a change does not cut into it). `travels`: a
    /// focus walk moves the figure along the road now, so no stop or start plays (its walk changes as before).
    public mutating func show(
        _ target: String, at time: TimeInterval, notBefore: TimeInterval = -Double.infinity, travels: Bool = false,
        shape: (String) -> (fps: Int, count: Int)?
    ) -> Showing {
        guard time.isFinite else { return .settled }
        if time < asked - Self.recent {
            self = SceneFrameChanges()
        }
        let away: TimeInterval = time - asked
        asked = max(asked, time)
        // A focus walk that moves the figure along the road ends any change planned or playing: a transition in place would
        // slide while he travels. The playhead dissolves out of one left part-way (`SceneFramePlayhead`).
        if travels {
            plan = []
            planFrom = nil
            planTo = nil
            shown = target
            return .settled
        }
        if let last = plan.last {
            if time < last.end { return showing(at: time) }
            shown = planTo
            plan = []
            planFrom = nil
            planTo = nil
        }
        guard let from = shown, from != target, !travels else {
            shown = target
            return .settled
        }
        let path: [String] = SceneFrameTransitions.path(from: from, to: target) { shape($0) != nil }
        guard !path.isEmpty, let planned = Self.plan(
            path, from: from, to: target, at: max(time, notBefore), newGlance: away >= SceneIdleGlances.newGlance, shape: shape
        ) else {
            shown = target
            return .settled
        }
        plan = planned
        planFrom = from
        planTo = target
        return showing(at: time)
    }

    /// The plays of `path` from clip `from` to clip `to`, starting no earlier than `earliest` (later by `glanceDelay` at a new
    /// glance, seeded by the change and the moment), aligned on the walk's frame 0 where a stop leaves it or a start joins it.
    static func plan(
        _ path: [String], from: String, to: String, at earliest: TimeInterval, newGlance: Bool,
        shape: (String) -> (fps: Int, count: Int)?
    ) -> [Play]? {
        var shapes: [(fps: Int, count: Int)] = []
        for clip in path {
            guard let found = shape(clip), found.fps > 0, found.count > 0 else { return nil }
            shapes.append(found)
        }
        var begin: TimeInterval = earliest
        if newGlance {
            var random = SceneSeededRandom(seed: SceneIdleTimeline.seed(key: "\(from)>\(to)", anchor: earliest))
            begin += random.uniform(glanceDelay)
        }
        // The frames each plays: all of them, but a start that joins the walk leaves out its last (the walk's frame 0, which
        // the walk then shows).
        let frames: [[Int]] = zip(path, shapes).map { clip, found in
            let last: Int = clip.hasSuffix(".start") && SceneFrameTransitions.isWalk(to) ? found.count - 1 : found.count
            return Array(0..<max(last, 1))
        }
        let lengths: [Double] = zip(frames, shapes).map { Double($0.count) / Double($1.fps) }
        if SceneFrameTransitions.isWalk(from), let walk = shape(from), walk.fps > 0, walk.count > 0 {
            begin = Self.nextFrameZero(atOrAfter: begin, period: Double(walk.count) / Double(walk.fps))
        }
        if SceneFrameTransitions.isWalk(to), let walk = shape(to), walk.fps > 0, walk.count > 0 {
            let total: Double = lengths.reduce(0, +)
            begin = Self.nextFrameZero(atOrAfter: begin + total, period: Double(walk.count) / Double(walk.fps)) - total
        }
        var plays: [Play] = []
        var start: TimeInterval = begin
        for (index, clip) in path.enumerated() {
            let next: String = index + 1 < path.count ? path[index + 1] : to
            plays.append(Play(clip: clip, fps: shapes[index].fps, frames: frames[index], start: start, joins: next))
            start += lengths[index]
        }
        return plays
    }

    /// The first moment at or after `time` where a loop of `period` seconds is at its frame 0 (whole periods since the reference
    /// date, as `SceneFramePlayhead.index(at:fps:count:)` reads a loop).
    static func nextFrameZero(atOrAfter time: TimeInterval, period: Double) -> TimeInterval {
        guard period > 0, time.isFinite else { return time }
        let periods: Double = (time / period).rounded(.up)
        return periods * period
    }

    /// The play under way at `time`, or the clip that holds before the first.
    private func showing(at time: TimeInterval) -> Showing {
        guard let first = plan.first, time >= first.start else { return .holding(planFrom ?? "") }
        if let play = plan.last(where: { $0.start <= time }) { return .playing(play) }
        return .holding(planFrom ?? "")
    }

    /// The play that starts next after `time`, for decoding its first frames ahead.
    public func upcoming(after time: TimeInterval) -> Play? {
        plan.first { $0.start > time }
    }
}
