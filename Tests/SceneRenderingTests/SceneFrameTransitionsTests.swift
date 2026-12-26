import Foundation
import Testing
@testable import SceneRendering

/// The drawn figure's changes of posture on the scene Home (Three Ages v4, 16 December 2026; Roger: "完全没有衔接动作，也没有灵性，
/// 这就非常不好"): which transitions join two clips (`SceneFrameTransitions`), when they play (`SceneFrameChanges`: once per change,
/// late by a seeded pause at a glance's start, a stop from the walk's frame 0 and a start into it, never while a focus walk
/// travels, a change asked meanwhile after the one under way), the playhead's cuts at their joins, and the repository's table.
/// Foundation only, so it runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("Drawn Home: transitions of posture")
struct SceneFrameTransitionsTests {

    private static let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    /// The repository's table of the drawn Home's frames.
    private static let table: SceneFrameTable? = {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")) else { return nil }
        return try? SceneFrameTable.read(data)
    }()

    /// A whole minute in seconds since the reference date.
    private static let minute: TimeInterval = 812_345_640

    /// Clips as the grown-up's: a walk of 15 frames at 15 fps (1 s), still rests, transitions of a few seconds.
    private static let shapes: [String: (fps: Int, count: Int)] = [
        "middle.walk": (15, 15), "middle.run": (15, 30), "middle.stand": (15, 1), "middle.seat": (15, 1),
        "middle.stop": (15, 37), "middle.start": (15, 48), "middle.sit": (15, 49), "middle.rise": (15, 56),
        "old.walk": (15, 45), "old.stand": (15, 1), "child.walk": (15, 15), "child.stand": (15, 15),
    ]

    private static func shape(_ clip: String) -> (fps: Int, count: Int)? { shapes[clip] }

    private static func isFrameZero(_ time: TimeInterval, period: Double) -> Bool {
        let periods: Double = time / period
        return abs(periods - periods.rounded()) < 1e-6
    }

    // MARK: - Paths

    @Test("the paths: walk to stand stops, stand to walk starts, stand to seat sits, seat to stand rises, and through the stand between a walk and a seat; none across ages, for a run, for the child or where one is not drawn")
    func paths() {
        let has: (String) -> Bool = { Self.shapes[$0] != nil }
        #expect(SceneFrameTransitions.path(from: "middle.walk", to: "middle.stand", has: has) == ["middle.stop"])
        #expect(SceneFrameTransitions.path(from: "middle.stand", to: "middle.walk", has: has) == ["middle.start"])
        #expect(SceneFrameTransitions.path(from: "middle.stand", to: "middle.seat", has: has) == ["middle.sit"])
        #expect(SceneFrameTransitions.path(from: "middle.seat", to: "middle.stand", has: has) == ["middle.rise"])
        #expect(SceneFrameTransitions.path(from: "middle.walk", to: "middle.seat", has: has) == ["middle.stop", "middle.sit"])
        #expect(SceneFrameTransitions.path(from: "middle.seat", to: "middle.walk", has: has) == ["middle.rise", "middle.start"])
        #expect(SceneFrameTransitions.path(from: "middle.walk", to: "middle.walk", has: has).isEmpty)
        #expect(SceneFrameTransitions.path(from: "middle.run", to: "middle.stand", has: has).isEmpty)
        #expect(SceneFrameTransitions.path(from: "old.walk", to: "middle.stand", has: has).isEmpty)
        #expect(SceneFrameTransitions.path(from: "child.walk", to: "child.stand", has: has).isEmpty)
        #expect(SceneFrameTransitions.path(from: "old.walk", to: "old.stand", has: has).isEmpty, "old.stop is not drawn here")
    }

    // MARK: - When a change plays

    @Test("the first request only remembers what shows; a change during a glance plays at once, a stop from the walk's frame 0, then the new clip settles and a later glance does not replay it")
    func changeDuringAGlance() throws {
        var changes = SceneFrameChanges()
        let start: TimeInterval = Self.minute + 0.37
        #expect(changes.show("middle.walk", at: start, shape: Self.shape) == .settled)
        // Two seconds later the day stands: the walk keeps going until its frame 0, then the stop plays.
        let asked: TimeInterval = start + 2
        let first = changes.show("middle.stand", at: asked, shape: Self.shape)
        #expect(first == .holding("middle.walk"))
        let stop = try #require(changes.plan.first)
        #expect(changes.plan.count == 1 && stop.clip == "middle.stop" && stop.frames == Array(0..<37))
        #expect(stop.start >= asked && stop.start - asked < 1 && Self.isFrameZero(stop.start, period: 1))
        #expect(changes.show("middle.stand", at: stop.start + 0.5, shape: Self.shape) == .playing(stop))
        // After it, the stand settles; a glance a minute later shows the stand as it is.
        #expect(changes.show("middle.stand", at: stop.end, shape: Self.shape) == .settled)
        #expect(changes.shown == "middle.stand" && changes.plan.isEmpty)
        #expect(changes.show("middle.stand", at: stop.end + 60, shape: Self.shape) == .settled)
    }

    @Test("a change seen at a glance's start waits a seeded 0.6 to 1.4 s, the same for the same moment, then plays once")
    func changeAtAGlance() throws {
        var delays: Set<Double> = []
        for glance in 0..<40 {
            var changes = SceneFrameChanges()
            let before: TimeInterval = Self.minute + Double(glance) * 97.3
            _ = changes.show("middle.stand", at: before, shape: Self.shape)
            let back: TimeInterval = before + 30 + Double(glance) * 0.113
            #expect(changes.show("middle.seat", at: back, shape: Self.shape) == .holding("middle.stand"))
            let sit = try #require(changes.plan.first)
            #expect(sit.clip == "middle.sit" && sit.frames == Array(0..<49))
            let delay: Double = sit.start - back
            #expect(SceneFrameChanges.glanceDelay.contains(delay), "\(delay)")
            delays.insert((delay * 1000).rounded())
            // The same requests plan the same plays.
            var again = SceneFrameChanges()
            _ = again.show("middle.stand", at: before, shape: Self.shape)
            _ = again.show("middle.seat", at: back, shape: Self.shape)
            #expect(again.plan == changes.plan)
        }
        #expect(delays.count > 20, "the pause does not vary: \(delays.count)")
    }

    @Test("a start is timed to end where the walk's frame 0 is due, and leaves out its last frame, which the walk shows")
    func startJoinsTheWalk() throws {
        for (from, path) in [("middle.stand", ["middle.start"]), ("middle.seat", ["middle.rise", "middle.start"])] {
            var changes = SceneFrameChanges()
            let start: TimeInterval = Self.minute + 0.81
            _ = changes.show(from, at: start, shape: Self.shape)
            _ = changes.show("middle.walk", at: start + 3, shape: Self.shape)
            #expect(changes.plan.map(\.clip) == path)
            let last = try #require(changes.plan.last)
            #expect(last.frames == Array(0..<47) && Self.isFrameZero(last.end, period: 1), "\(from)")
            #expect(changes.plan.first.map { $0.start >= start + 3 } == true)
            // The plays follow one another without a gap.
            for (one, next) in zip(changes.plan, changes.plan.dropFirst()) {
                #expect(abs(one.end - next.start) < 1e-9)
            }
            #expect(changes.show("middle.walk", at: last.end, shape: Self.shape) == .settled)
        }
    }

    @Test("a change does not cut into the idle move on screen; one asked while a change plays waits for it, then plans from where it ended")
    func changesQueue() throws {
        var changes = SceneFrameChanges()
        let start: TimeInterval = Self.minute + 0.2
        _ = changes.show("middle.stand", at: start, shape: Self.shape)
        _ = changes.show("middle.seat", at: start + 1, notBefore: start + 1.6, shape: Self.shape)
        let sit = try #require(changes.plan.first)
        #expect(abs(sit.start - (start + 1.6)) < 1e-9)
        // The day stands again while he sits down: the sit plays on, then the rise.
        #expect(changes.show("middle.stand", at: sit.start + 1, shape: Self.shape) == .playing(sit))
        let after = changes.show("middle.stand", at: sit.end, shape: Self.shape)
        let rise = try #require(changes.plan.first)
        #expect(rise.clip == "middle.rise" && abs(rise.start - sit.end) < 1e-9 && after == .playing(rise))
    }

    @Test("no transition while a focus walk travels, across ages, for the run or a clip not drawn: the clip changes as before")
    func noTransition() {
        var changes = SceneFrameChanges()
        let start: TimeInterval = Self.minute
        _ = changes.show("middle.walk", at: start, shape: Self.shape)
        #expect(changes.show("middle.stand", at: start + 1, travels: true, shape: Self.shape) == .settled)
        #expect(changes.shown == "middle.stand" && changes.plan.isEmpty)
        #expect(changes.show("middle.run", at: start + 2, shape: Self.shape) == .settled)
        #expect(changes.show("old.stand", at: start + 3, shape: Self.shape) == .settled)
        #expect(changes.show("child.stand", at: start + 4, shape: Self.shape) == .settled)
        #expect(changes.plan.isEmpty)
    }

    @Test("a focus walk that starts travelling while a change holds or plays ends it: the clip asked for settles at once, and the playhead dissolves out of a transition left part-way")
    func travelEndsAChange() throws {
        // The coordinating session's case: the older man last shown seated, a new glance asks for his walk (the rise, then the
        // start), and a focus session's walk sets off within the first seconds.
        let shapes: [String: (fps: Int, count: Int)] = [
            "old.seat": (15, 1), "old.stand": (15, 1), "old.walk": (15, 45), "old.rise": (15, 96), "old.start": (15, 81),
        ]
        let shape: (String) -> (fps: Int, count: Int)? = { shapes[$0] }
        let before: TimeInterval = Self.minute + 0.4
        for (label, after) in [("holding", 0.5), ("playing", 9.0)] {
            var changes = SceneFrameChanges()
            _ = changes.show("old.seat", at: before, shape: shape)
            let back: TimeInterval = before + 60
            #expect(changes.show("old.walk", at: back, shape: shape) == .holding("old.seat"))
            let rise = try #require(changes.plan.first)
            #expect(changes.plan.map(\.clip) == ["old.rise", "old.start"])
            let now: TimeInterval = label == "holding" ? back + after : rise.start + 2
            if label == "holding" { #expect(now < rise.start) }
            let showing = changes.show("old.walk", at: now, travels: true, shape: shape)
            #expect(showing == .settled && changes.plan.isEmpty && changes.shown == "old.walk", "\(label)")
            // And it stays so: no change plays later while he travels or once he stops travelling on his walk.
            #expect(changes.show("old.walk", at: now + 5, travels: true, shape: shape) == .settled)
            #expect(changes.show("old.walk", at: now + 30, shape: shape) == .settled && changes.plan.isEmpty)
            // The playhead: into the rise it cut; left part-way, out of it dissolves.
            if label == "playing" {
                var playhead = SceneFramePlayhead()
                _ = playhead.advance(.loop("old.seat", fps: 15, count: 1), at: rise.start - 0.03)
                #expect(playhead.advance(.transition(rise, cuts: true), at: rise.start).previous == nil)
                _ = playhead.advance(.transition(rise, cuts: true), at: now - 0.03)
                let out = playhead.advance(.loop("old.walk", fps: 15, count: 45), at: now)
                #expect(out.previous?.clip == "old.rise" && out.mix == 0 && out.current.clip == "old.walk")
            }
        }
    }

    @Test("a request well before the latest starts afresh; a time that is not finite shows the clip as before")
    func anotherRequest() {
        var changes = SceneFrameChanges()
        _ = changes.show("middle.walk", at: Self.minute + 10, shape: Self.shape)
        #expect(changes.show("middle.seat", at: Self.minute, shape: Self.shape) == .settled)
        #expect(changes.shown == "middle.seat")
        #expect(changes.show("middle.stand", at: .nan, shape: Self.shape) == .settled)
    }

    // MARK: - The playhead

    @Test("the playhead cuts into and out of a transition that cuts, and dissolves where it does not (a slope)")
    func cuts() {
        let play = SceneFrameChanges.Play(
            clip: "middle.stop", fps: 15, frames: Array(0..<37), start: Self.minute + 1, joins: "middle.stand"
        )
        for cuts in [true, false] {
            var playhead = SceneFramePlayhead()
            _ = playhead.advance(.loop("middle.walk", fps: 15, count: 15), at: Self.minute + 0.96)
            let into = playhead.advance(.transition(play, cuts: cuts), at: Self.minute + 1)
            #expect((into.previous == nil) == cuts && into.current == .init(clip: "middle.stop", index: 0))
            #expect(playhead.busyUntil == play.end)
            _ = playhead.advance(.transition(play, cuts: cuts), at: play.end - 0.01)
            let out = playhead.advance(.loop("middle.stand", fps: 15, count: 1), at: play.end)
            #expect((out.previous == nil) == cuts && out.current.clip == "middle.stand")
            #expect(playhead.busyUntil == nil)
        }
    }

    @Test("a transition cuts only into the clip it ends on: what the day asks for while he sits down, stops, rises or sets off, and no transition leads to, dissolves in when it has ended")
    func anotherEnd() throws {
        let table = try #require(Self.table)
        for (from, to, asked) in [
            ("middle.stand", "middle.seat", "middle.run"), ("middle.walk", "middle.stand", "middle.run"),
            ("middle.seat", "middle.stand", "child.walk"), ("middle.stand", "middle.walk", "child.seat"),
            ("old.stand", "old.seat", "child.run"), ("old.walk", "old.stand", "middle.walk"),
        ] {
            var play = SceneFigurePlay()
            var shots: [SceneFramePlayhead.Shot] = []
            for picture in 0..<600 {
                // The change after a second; two seconds later, while its transition plays, the other clip.
                let clip: String = picture < 30 ? from : picture < 90 ? to : asked
                let moment = play.show(
                    clip, moves: nil, of: table.clips, at: Self.minute + 0.004 + Double(picture) / 30, level: true, travels: false
                )
                shots.append(try #require(moment).shot)
            }
            let first: Int = try #require(shots.firstIndex { $0.current.clip == asked }, "\(from) to \(to)")
            let before: SceneFramePlayhead.Frame = shots[first - 1].current
            #expect(first > 90 && ![from, to, asked].contains(before.clip), "\(before) before \(asked)")
            #expect(shots[first].previous?.clip == before.clip && shots[first].mix == 0, "\(before) to \(asked) in one frame")
            #expect(shots[first..<(first + 9)].allSatisfy { $0.previous != nil } && shots[first + 10].previous == nil)
        }
    }

    // MARK: - The repository's table

    @Test("with the repository's frames the grown-up and the older man have every path, each transition starting and ending on the clips it joins")
    func repositoryPaths() throws {
        let table = try #require(Self.table)
        let has: (String) -> Bool = { table.clips[$0] != nil }
        for age in ["middle", "old"] {
            for (from, to, path) in [
                ("walk", "stand", ["stop"]), ("stand", "walk", ["start"]), ("stand", "seat", ["sit"]), ("seat", "stand", ["rise"]),
                ("walk", "seat", ["stop", "sit"]), ("seat", "walk", ["rise", "start"]),
            ] {
                #expect(
                    SceneFrameTransitions.path(from: "\(age).\(from)", to: "\(age).\(to)", has: has) == path.map { "\(age).\($0)" },
                    "\(age) \(from) to \(to)"
                )
            }
        }
        // The older man's walk is a second and a half (each of its drawings once, since 25 December 2026): his stop starts on a
        // whole number of them.
        var changes = SceneFrameChanges()
        let shape: (String) -> (fps: Int, count: Int)? = { name in table.clips[name].map { (fps: $0.fps, count: $0.frames.count) } }
        _ = changes.show("old.walk", at: Self.minute + 0.5, shape: shape)
        _ = changes.show("old.stand", at: Self.minute + 1.5, shape: shape)
        let stop = try #require(changes.plan.first)
        #expect(stop.clip == "old.stop" && Self.isFrameZero(stop.start, period: 1.5) && stop.start - (Self.minute + 1.5) < 1.5)
    }
}
