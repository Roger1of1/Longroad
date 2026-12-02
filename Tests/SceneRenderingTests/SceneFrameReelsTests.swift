import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn figure on the scene Home (D-UI-23, 1 December 2026): the states the drawings tell apart, which clip each plays at
/// each age, the playhead's frames and its dissolve, and the packer's table (`SceneFrameTable`), the repository's own copy
/// (`App/DrawnHome/drawn-home.json`) included: every state plays a clip at every age. Foundation only, so it runs on Linux
/// (tools/linux-check/Package.swift.linux).
@Suite("Drawn Home: the clips each state plays, the playhead and the frames' table")
struct SceneFrameReelsTests {

    /// The repository's table of the drawn Home's frames.
    private static let table: SceneFrameTable? = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        guard let data = try? Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")) else { return nil }
        return try? SceneFrameTable.read(data)
    }()

    @Test("the states read as the widget's: seated (resting or reading) or on foot, tired at low and drained, recovering on foot")
    func states() {
        #expect(SceneFrameState(posture: .resting, band: .high, recovering: false) == .seated)
        #expect(SceneFrameState(posture: .reading, band: .drained, recovering: true) == .seatedTired)
        #expect(SceneFrameState(posture: .standing, band: .steady, recovering: false) == .standing)
        #expect(SceneFrameState(posture: .standing, band: .low, recovering: false) == .standingTired)
        #expect(SceneFrameState(posture: .walking, band: .drained, recovering: false) == .walkingTired)
        #expect(SceneFrameState(posture: .running, band: .high, recovering: false) == .running)
        #expect(SceneFrameState(posture: .running, band: .low, recovering: true) == .recovering)
        #expect(SceneFrameState(posture: .walking, band: .high, recovering: true) == .recovering)
    }

    @Test("a body's drawings: the grown-up's and the older man's by name, the child's for any other body")
    func ages() {
        #expect(SceneFrameAge(bodyAge: "middle") == .middle)
        #expect(SceneFrameAge(bodyAge: "old") == .old)
        #expect(SceneFrameAge(bodyAge: "child") == .child)
        #expect(SceneFrameAge(bodyAge: nil) == .child)
        #expect(SceneFrameAge(bodyAge: "young") == .child)
    }

    @Test("the first clip the table holds plays: a planned one where drawn, else the next; an age with none plays the child's")
    func choice() {
        let drawn: Set<String> = ["middle.walk", "middle.stand", "child.stand", "child.walk"]
        #expect(SceneFrameReels.clip(.walkingTired, age: .middle, has: drawn.contains) == "middle.walk")
        #expect(SceneFrameReels.clip(.walkingTired, age: .middle, has: drawn.union(["middle.tiredWalk"]).contains) == "middle.tiredWalk")
        #expect(SceneFrameReels.clip(.recovering, age: .middle, has: drawn.contains) == "middle.stand")
        #expect(SceneFrameReels.clip(.running, age: .middle, has: drawn.contains) == "middle.walk")
        #expect(SceneFrameReels.clip(.standing, age: .old, has: drawn.contains) == "child.stand")
        #expect(SceneFrameReels.clip(.seated, age: .old, has: drawn.contains) == nil)
        #expect(SceneFrameReels.clips(.running, age: .old) == ["old.run", "old.walk"])
    }

    @Test("with the repository's frames every state plays a clip at every age, each age its own where it has one")
    func everyStatePlays() throws {
        let table = try #require(Self.table)
        let has: (String) -> Bool = { table.clips[$0] != nil }
        for age in SceneFrameAge.allCases {
            for state in SceneFrameState.allCases {
                let clip = try #require(SceneFrameReels.clip(state, age: age, has: has), "\(state) at \(age)")
                #expect(clip.hasPrefix("\(age.rawValue)."), "\(state) at \(age) plays \(clip)")
            }
        }
        // What 1 December 2026's drawings give (the plan page's table): the older man walks when he runs, the grown-up's tired
        // and recovering days are his fine ones, the child stops to stretch on his walks and yawns when tired.
        #expect(SceneFrameReels.clip(.running, age: .old, has: has) == "old.walk")
        #expect(SceneFrameReels.clip(.standingTired, age: .middle, has: has) == "middle.stand")
        #expect(SceneFrameReels.clip(.recovering, age: .old, has: has) == "old.stand")
        #expect(SceneFrameReels.clip(.walking, age: .child, has: has) == "child.walkStopStretch")
        #expect(SceneFrameReels.clip(.standingTired, age: .child, has: has) == "child.tiredYawn")
        #expect(SceneFrameReels.clip(.seatedTired, age: .child, has: has) == "child.seatYawn")
        #expect(SceneFrameReels.clip(.recovering, age: .child, has: has) == "child.knees")
    }

    @Test("the repository's table: 16 clips at 10 or 15 fps, each frame of its clip's size, the grown-up's walk 15 frames")
    func repositoryTable() throws {
        let table = try #require(Self.table)
        #expect(table.clips.count == 16)
        #expect(table.pixelsPerUnit == 0.48)
        #expect(table.clips.values.allSatisfy { [10, 15].contains($0.fps) && !$0.frames.isEmpty })
        let walk = try #require(table.clips["middle.walk"])
        #expect(walk.fps == 15 && walk.frames.count == 15 && walk.file == "drawn-home-middle-walk.frames")
        #expect(walk.originY <= Double(walk.height) && walk.originY > 0)
    }

    @Test("a loop's frame follows the clock: frame 0 at every whole loop, the next at each 1/fps, never outside the loop")
    func index() {
        #expect(SceneFramePlayhead.index(at: 0, fps: 15, count: 15) == 0)
        #expect(SceneFramePlayhead.index(at: 1.0 / 15 + 1e-9, fps: 15, count: 15) == 1)
        #expect(SceneFramePlayhead.index(at: 0.999, fps: 15, count: 15) == 14)
        #expect(SceneFramePlayhead.index(at: 1.0, fps: 15, count: 15) == 0)
        #expect(SceneFramePlayhead.index(at: 812_345_678.4, fps: 10, count: 100) == 84)
        #expect(SceneFramePlayhead.index(at: -0.05, fps: 10, count: 100) == 99)
        #expect(SceneFramePlayhead.index(at: .nan, fps: 10, count: 100) == 0)
        #expect(SceneFramePlayhead.index(at: 5, fps: 15, count: 0) == 0)
    }

    @Test("a change of clip dissolves over 0.3 s from the clip on screen; after a gap over a second it cuts; a time going back starts afresh")
    func dissolve() {
        let shapes: [String: (fps: Int, count: Int)] = ["stand": (15, 15), "walk": (15, 30)]
        let frames: (String) -> (fps: Int, count: Int) = { shapes[$0] ?? (1, 1) }
        var playhead = SceneFramePlayhead()
        let start: TimeInterval = 1000
        var shot = playhead.advance(to: "stand", at: start, frames: frames)
        #expect(shot.previous == nil && shot.mix == 1 && shot.current.clip == "stand")
        shot = playhead.advance(to: "stand", at: start + 1.0 / 30, frames: frames)
        shot = playhead.advance(to: "walk", at: start + 2.0 / 30, frames: frames)
        #expect(shot.current.clip == "walk" && shot.previous?.clip == "stand" && shot.mix == 0)
        shot = playhead.advance(to: "walk", at: start + 2.0 / 30 + 0.15, frames: frames)
        #expect(isApproximatelyEqual(shot.mix, 0.5, tolerance: 1e-9) && shot.previous?.clip == "stand")
        shot = playhead.advance(to: "walk", at: start + 2.0 / 30 + 0.31, frames: frames)
        #expect(shot.previous == nil && shot.mix == 1)
        // Away for two seconds: the next change cuts.
        shot = playhead.advance(to: "stand", at: start + 3, frames: frames)
        #expect(shot.previous == nil && shot.current.clip == "stand")
        // Another request asks an earlier time: no dissolve from what the later one drew.
        shot = playhead.advance(to: "walk", at: start + 2.9, frames: frames)
        #expect(shot.previous == nil && shot.current.clip == "walk")
    }

    // MARK: - The idle minute (2 December 2026)

    /// A whole minute in seconds since the reference date (812,345,640 is 13,539,094 minutes).
    private static let minute: TimeInterval = 812_345_640

    @Test("the idle minute: the tired seated child rests on his seat and yawns twice from second 50, each yawn from its first frame; the same moment plays the same thing every minute; the fine seated child keeps his loop (a yawn says tired); other states and ages play their own clip")
    func idleMinute() {
        let lengths: [String: TimeInterval] = ["child.seat": 1, "child.seatYawn": 1, "middle.seat": 1, "child.stand": 1]
        let has: (String) -> Bool = { lengths[$0] != nil }
        let length: (String) -> TimeInterval = { lengths[$0] ?? 0 }
        for minutes in [0.0, 1, 37] {
            let start: TimeInterval = Self.minute + 60 * minutes
            func playing(_ second: TimeInterval) -> (clip: String, time: TimeInterval)? {
                SceneIdleSchedule.playing(.seatedTired, age: .child, at: start + second, has: has, length: length)
            }
            #expect(playing(0)?.clip == "child.seat" && playing(0)?.time == start)
            #expect(playing(49.99)?.clip == "child.seat")
            #expect(playing(50)?.clip == "child.seatYawn" && playing(50)?.time == 0)
            let late = playing(51.6)
            #expect(late?.clip == "child.seatYawn" && isApproximatelyEqual(late?.time ?? -1, 1.6, tolerance: 1e-6))
            #expect(playing(52)?.clip == "child.seat" && playing(59.99)?.clip == "child.seat")
            // The fine seated child: no minute, so his own clip (his seated loop) all minute, the yawn's second included.
            #expect(SceneIdleSchedule.playing(.seated, age: .child, at: start + 50.5, has: has, length: length) == nil)
        }
        #expect(SceneIdleSchedule.minutes[.child]?[.seated] == nil)
        #expect(SceneIdleSchedule.actionSecond == 50)
        #expect(SceneIdleSchedule.playing(.standing, age: .child, at: Self.minute + 50.5, has: has, length: length) == nil)
        #expect(SceneIdleSchedule.playing(.walking, age: .child, at: Self.minute + 50.5, has: has, length: length) == nil)
        #expect(SceneIdleSchedule.playing(.seated, age: .middle, at: Self.minute + 50.5, has: has, length: length) == nil)
        #expect(SceneIdleSchedule.playing(.seated, age: .old, at: Self.minute + 50.5, has: has, length: length) == nil)
        // An action the table lacks: no minute, the state's own clip all minute.
        let noYawn: (String) -> Bool = { $0 == "child.seat" }
        #expect(SceneIdleSchedule.playing(.seatedTired, age: .child, at: Self.minute + 50.5, has: noYawn, length: length) == nil)
        // The hook: the grown-up and the older man have no idle actions yet.
        #expect(SceneIdleSchedule.minutes[.middle]?.isEmpty == true && SceneIdleSchedule.minutes[.old]?.isEmpty == true)
        #expect(SceneIdleSchedule.minutes[.child]?[.seatedTired]?.actions == [SceneIdleMinute.Action("child.seatYawn", times: 2)])
    }

    @Test("the playhead reads an action at its own time: from its first frame when it begins, dissolving from the rest and back to it over 0.3 s, the action's last frames its own")
    func idlePlayhead() {
        let shapes: [String: (fps: Int, count: Int)] = ["child.seat": (15, 15), "child.seatYawn": (15, 15)]
        let frames: (String) -> (fps: Int, count: Int) = { shapes[$0] ?? (1, 1) }
        var playhead = SceneFramePlayhead()
        // The clock a third of a frame past a whole second: the rest reads the clock, the action its own time.
        let start: TimeInterval = Self.minute + 49.9
        var shot = playhead.advance(to: "child.seat", at: start, frames: frames)
        #expect(shot.current.index == SceneFramePlayhead.index(at: start, fps: 15, count: 15))
        let action: TimeInterval = Self.minute + 50.01
        shot = playhead.advance(to: "child.seatYawn", at: action, reading: 0.01, frames: frames)
        #expect(shot.current == SceneFramePlayhead.Frame(clip: "child.seatYawn", index: 0))
        #expect(shot.previous?.clip == "child.seat" && shot.mix < 0.1)
        shot = playhead.advance(to: "child.seatYawn", at: action + 1.5, reading: 1.51, frames: frames)
        #expect(shot.current.index == 7 && shot.previous == nil)
        // Back to the rest at second 52: the yawn dissolves out on its own frames.
        let back: TimeInterval = Self.minute + 52.02
        shot = playhead.advance(to: "child.seat", at: back, frames: frames)
        #expect(shot.current.index == SceneFramePlayhead.index(at: back, fps: 15, count: 15))
        #expect(shot.previous == SceneFramePlayhead.Frame(clip: "child.seatYawn", index: SceneFramePlayhead.index(at: 2.02, fps: 15, count: 15)))
    }

    @Test("with the repository's frames the tired seated child rests and yawns: his seat all minute but two seconds from second 50, his seated yawn then; the fine seated child plays his seat all minute")
    func repositoryMinute() throws {
        let table = try #require(Self.table)
        let has: (String) -> Bool = { table.clips[$0] != nil }
        let length: (String) -> TimeInterval = { name in
            guard let clip = table.clips[name] else { return 0 }
            return Double(clip.frames.count) / Double(clip.fps)
        }
        var yawning: Double = 0
        for tenth in 0..<600 {
            let time: TimeInterval = Self.minute + Double(tenth) / 10 + 0.05
            let playing = try #require(SceneIdleSchedule.playing(.seatedTired, age: .child, at: time, has: has, length: length))
            if playing.clip == "child.seatYawn" { yawning += 0.1 } else { #expect(playing.clip == "child.seat") }
            #expect(SceneIdleSchedule.playing(.seated, age: .child, at: time, has: has, length: length) == nil)
        }
        #expect(isApproximatelyEqual(yawning, 2, tolerance: 1e-9))
        #expect(SceneFrameReels.clip(.seated, age: .child, has: has) == "child.seat")
        #expect(SceneIdleSchedule.playing(.seated, age: .middle, at: Self.minute + 50.5, has: has, length: length) == nil)
    }

    @Test("the app's minute and the widget's cycle act at the same second for as long: the cycle's seat held 50 s, its yawn 2 s")
    func sameSecondAsTheWidget() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tools/widget-bake/drawn-cycles/cycles.json"))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let cycle = try #require((object["cycles"] as? [String: Any])?["child.idleTiredSeat"] as? [String: Any])
        let steps = try #require(cycle["steps"] as? [[String: Any]])
        let fps = try #require(cycle["fps"] as? Int)
        #expect(steps.first?["hold"] != nil && (steps.first?["seconds"] as? Double) == SceneIdleSchedule.actionSecond)
        let action = try #require(steps.dropFirst().first)
        let count: Int = (action["frames"] as? [Int])?.count ?? 0
        let times: Int = action["times"] as? Int ?? 1
        #expect(Double(count * times) / Double(fps) == 2)
        #expect(SceneIdleSchedule.minutes[.child]?[.seatedTired]?.actions.map(\.times).reduce(0, +) == 2)
    }

    @Test("the table refuses another format, a rate that does not divide 30, a gap between frames, an empty clip or a file in a folder")
    func tableRefusals() throws {
        func table(_ clip: String, format: String = SceneFrameTable.format) -> Data {
            Data(#"{"format":"\#(format)","version":1,"pixelsPerUnit":0.48,"clips":{"a.walk":\#(clip)}}"#.utf8)
        }
        let good = #"{"file":"drawn-home-a-walk.frames","fps":15,"size":[10,20],"originPx":[5,19.5],"frames":[[0,4],[4,6]]}"#
        let read = try SceneFrameTable.read(table(good))
        #expect(read.clips["a.walk"]?.frames == [0..<4, 4..<10])
        #expect(throws: SceneFrameTable.ReadError.self) { try SceneFrameTable.read(table(good, format: "longroad-drawn-loops")) }
        let refused: [String] = [
            #"{"file":"f.frames","fps":12,"size":[10,20],"originPx":[5,19],"frames":[[0,4]]}"#,
            #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4],[5,6]]}"#,
            #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[]}"#,
            #"{"file":"a/f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4]]}"#,
            #"{"file":"f.frames","fps":15,"size":[0,20],"originPx":[5,19],"frames":[[0,4]]}"#,
        ]
        for clip in refused {
            #expect(throws: SceneFrameTable.ReadError.self, "\(clip)") { try SceneFrameTable.read(table(clip)) }
        }
    }
}
