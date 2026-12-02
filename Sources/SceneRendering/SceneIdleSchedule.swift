import Foundation

// The idle states' minute on the scene Home (2 December 2026). Roger: "主要是现在把微静的很僵硬的动态问题改掉": sitting or standing,
// the figure played a loop of a second or two for hours, which looks stiff. The plan he agreed to: the figure rests most of each
// minute and about once a minute does something (stands up, scratches the back of his head with the far hand, walks a few slow
// steps, sits back down). Those drawings are being made; until they exist the child's seated yawn stands in, for the tired seat
// only: a yawn says tired, and a fine day shows no tiredness. The widget plays the same minute as a baked cycle (WidgetCore's
// `DrawnFigureCycle`, tools/widget-bake/drawn-cycles/cycles.json, `child.idleTiredSeat`), acting at the same second, so the
// app and its widget yawn together.

/// One idle state's minute at one age: the clip it rests on, and the actions it plays in order from `start` seconds past every
/// minute, each from its first frame, before it rests again.
public struct SceneIdleMinute: Sendable, Equatable {
    /// One action: a clip played `times` through from its first frame.
    public struct Action: Sendable, Equatable {
        public let clip: String
        public let times: Int

        public init(_ clip: String, times: Int = 1) {
            self.clip = clip
            self.times = times
        }
    }

    /// The clips it rests on, first choice first: the first the table holds plays the rest of the minute, read at the clock's
    /// time as every loop is (`SceneFramePlayhead.index(at:fps:count:)`).
    public let rest: [String]
    /// When the actions start, seconds past every minute.
    public let start: TimeInterval
    /// The actions, in order: all of them or none plays (a stand-up without its sit-down would leave the figure standing).
    public let actions: [Action]

    public init(rest: [String], start: TimeInterval = SceneIdleSchedule.actionSecond, actions: [Action]) {
        self.rest = rest
        self.start = start
        self.actions = actions
    }
}

/// Which idle states rest and act at which age, and what plays at a given moment of the minute: deterministic from the clock, so
/// the same minute plays the same thing on every redraw, on every request and after the app comes back. Where a state has no
/// minute, or the frames' table lacks one of its clips, the state's own clip plays all minute (`SceneFrameReels`), as before.
public enum SceneIdleSchedule {
    /// The second of every minute the actions start: the widget's cycle's (its rest held from second 0, the action from 50,
    /// tools/widget-bake/drawn-cycles/cycles.json). Not second 0, which is where the UI tests freeze the figure (`-DVFigureAt 0`),
    /// so a frozen picture shows the rest.
    public static let actionSecond: TimeInterval = 50

    /// The child's tired seat: his seated loop at rest, his seated yawn twice from second 50 (2 December 2026, a stand-in for the
    /// drawn idle actions; the tired seat played the yawn without end). Not the fine seat: a yawn says tired, and a fine day shows
    /// no tiredness (Roger's action pruning of 14 November 2026), so the fine seated child keeps his loop.
    static let childTiredSeat = SceneIdleMinute(
        rest: ["child.seat"], actions: [SceneIdleMinute.Action("child.seatYawn", times: 2)]
    )

    /// Each age's idle states and their minutes (the idle states: seated and standing, fine and tired).
    ///
    /// The hook for the drawings being made: the grown-up's and the older man's idle actions go in their lists, a state's
    /// actions in order, e.g. `.seated: SceneIdleMinute(rest: ["middle.seat"], actions: [.init("middle.standUp"),
    /// .init("middle.scratch"), .init("middle.steps"), .init("middle.sitDown")])`, once their frames are packed
    /// (tools/drawn-home/pack.py). Until then they play their loops all minute.
    public static let minutes: [SceneFrameAge: [SceneFrameState: SceneIdleMinute]] = [
        .child: [.seatedTired: childTiredSeat],
        .middle: [:],
        .old: [:],
    ]

    /// The minute `state` plays at `age`, when it has one and the table holds every clip of it (`has`) with a length (`length`,
    /// seconds); nil otherwise.
    public static func minute(
        _ state: SceneFrameState, age: SceneFrameAge, has: (String) -> Bool, length: (String) -> TimeInterval
    ) -> (rest: String, minute: SceneIdleMinute)? {
        guard let minute = minutes[age]?[state], let rest = minute.rest.first(where: has) else { return nil }
        for action in minute.actions {
            guard has(action.clip), action.times > 0, length(action.clip) > 0 else { return nil }
        }
        return (rest, minute)
    }

    /// What plays at `time` (seconds since the reference date, whose whole minutes are the clock's) for `state` at `age`: the
    /// clip and the time to read it at, an action from its own start (so it begins on its first frame and plays `times` through),
    /// the rest at the clock's time. Nil where the state has no minute or the table lacks one of its clips: the state's own clip
    /// plays.
    public static func playing(
        _ state: SceneFrameState, age: SceneFrameAge, at time: TimeInterval, has: (String) -> Bool,
        length: (String) -> TimeInterval
    ) -> (clip: String, time: TimeInterval)? {
        guard time.isFinite, let found = minute(state, age: age, has: has, length: length) else { return nil }
        let second: TimeInterval = time - (time / 60).rounded(.down) * 60
        var into: TimeInterval = second - found.minute.start
        if into < 0 { into += 60 }
        for action in found.minute.actions {
            let span: TimeInterval = length(action.clip) * Double(action.times)
            if into < span { return (action.clip, into) }
            into -= span
        }
        return (found.rest, time)
    }
}
