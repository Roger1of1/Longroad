import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The drawn figure on the scene Home (D-UI-23, 1 December 2026): the states the drawings tell apart, which clip each plays at
/// each age, the playhead's frames and its dissolve, and the packer's table (`SceneFrameTable`), the repository's own copy
/// (`App/DrawnHome/drawn-home.json`) included: every state plays a clip at every age. The idle states' moves are
/// `SceneMovesTests`'. Foundation only, so it runs on Linux (tools/linux-check/Package.swift.linux).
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
        // and recovering days are his fine ones, the child yawns when tired. Walking he walks since 25 December 2026 (before, the
        // walk with a stop to stretch): on the coast the road moves back under him, and he goes on.
        #expect(SceneFrameReels.clip(.running, age: .old, has: has) == "old.walk")
        #expect(SceneFrameReels.clip(.standingTired, age: .middle, has: has) == "middle.stand")
        #expect(SceneFrameReels.clip(.recovering, age: .old, has: has) == "old.stand")
        #expect(SceneFrameReels.clip(.walking, age: .child, has: has) == "child.walk")
        #expect(SceneFrameReels.clip(.standingTired, age: .child, has: has) == "child.tiredYawn")
        #expect(SceneFrameReels.clip(.seatedTired, age: .child, has: has) == "child.seatYawn")
        #expect(SceneFrameReels.clip(.recovering, age: .child, has: has) == "child.knees")
    }

    @Test("the repository's table: 28 clips, the walks and runs at 30 fps and the others at 10 or 15, each frame of its clip's size, the grown-up's walk 30 frames; the grown-up's and the older man's stand and seat one still picture each, with a blink; their eight transitions")
    func repositoryTable() throws {
        let table = try #require(Self.table)
        #expect(table.clips.count == 28)
        for age in ["middle", "old"] {
            for action in ["stop", "start", "sit", "rise"] {
                let transition = try #require(table.clips["\(age).\(action)"], "\(age).\(action)")
                #expect(transition.fps == 15 && transition.frames.count > 30, "\(age).\(action)")
            }
        }
        // Three Ages v4 (16 December 2026): the rests are still pictures (Roger: no breathing loop), each with its blink, a few
        // frames that start and end on the rest (tools/widget-bake/drawn-ages/ages.json's `rests`).
        for rest in ["middle.stand", "middle.seat", "old.stand", "old.seat"] {
            let still = try #require(table.clips[rest], "\(rest)")
            let blink = try #require(table.clips[rest + "Blink"], "\(rest)Blink")
            #expect(still.frames.count == 1 && still.fps == 15, "\(rest)")
            #expect((4...5).contains(blink.frames.count) && blink.fps == 15, "\(rest)Blink")
            #expect(blink.width == still.width && blink.height == still.height, "\(rest)Blink")
            #expect(blink.originX == still.originX && blink.originY == still.originY && blink.ground == still.ground, "\(rest)Blink")
        }
        #expect(table.pixelsPerUnit == 0.48)
        for (name, clip) in table.clips {
            // Every drawing of a walk and a run since the road moves with them (25 December 2026); before, every second one.
            let full: Bool = name.hasSuffix(".walk") || name.hasSuffix(".run")
            #expect((full ? [30] : [10, 15]).contains(clip.fps) && !clip.frames.isEmpty, "\(name)")
        }
        let walk = try #require(table.clips["middle.walk"])
        #expect(walk.frames.count == 30 && walk.file == "drawn-home-middle-walk.frames")
        #expect(walk.originY <= Double(walk.height) && walk.originY > 0)
    }

    @Test("the repository's table: the ground each clip covers, frame by frame: every walk, run, stop and start and the child's walk-stop-stretch, and no other; a walk about its age's pace, a stop ending and a start beginning at rest")
    func repositoryRoads() throws {
        let table = try #require(Self.table)
        let covering: Set<String> = Set(table.clips.filter { !$0.value.road.isEmpty }.keys)
        #expect(covering == [
            "child.walk", "child.run", "child.walkStopStretch", "middle.walk", "middle.run", "middle.stop", "middle.start",
            "old.walk", "old.stop", "old.start",
        ])
        // Points a second on a 402 x 874 Home (0.3486 to a pixel): the child about 184, the grown-up 167, the older man 79.
        let paces: [String: ClosedRange<Double>] = ["child.walk": 170...200, "middle.walk": 155...180, "old.walk": 70...90]
        for (name, range) in paces {
            let clip = try #require(table.clips[name])
            let seconds: Double = Double(clip.frames.count) / Double(clip.fps)
            #expect(range.contains(clip.road.reduce(0, +) * 0.3486 / seconds), "\(name)")
            #expect(clip.road.allSatisfy { $0 > 0 }, "\(name) stands")
        }
        for age in ["middle", "old"] {
            let stop: [Double] = try #require(table.clips["\(age).stop"]).road
            let start: [Double] = try #require(table.clips["\(age).start"]).road
            #expect(stop.last == 0 && stop[0] > 5, "\(age)")
            #expect(start.first == 0 && start[start.count - 2] > 5, "\(age)")
        }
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

    @Test("two changes within one dissolve take no more than half of a drawing away at once: in its first half what fades out goes on, in its second the clip that came in fades out next")
    func changeWithinADissolve() {
        let frames: (String) -> (fps: Int, count: Int) = { _ in (15, 30) }
        let start: TimeInterval = 1000
        for (after, fading, mix) in [(0.06, "stand", 0.2), (0.24, "walk", 0)] {
            for next in ["run", "stand"] {
                var playhead = SceneFramePlayhead()
                _ = playhead.advance(to: "stand", at: start, frames: frames)
                _ = playhead.advance(to: "walk", at: start + 0.03, frames: frames)
                let shot = playhead.advance(to: next, at: start + 0.03 + after, frames: frames)
                #expect(shot.current.clip == next && shot.previous?.clip == fading, "\(next) after \(after) s")
                #expect(isApproximatelyEqual(shot.mix, mix, tolerance: 1e-9))
            }
        }
    }

    @Test("the table refuses another format, a rate that does not divide 30, a gap between frames, an empty clip, a file in a folder, or a road that is not one number a frame, none below 0")
    func tableRefusals() throws {
        func table(_ clip: String, format: String = SceneFrameTable.format) -> Data {
            Data(#"{"format":"\#(format)","version":1,"pixelsPerUnit":0.48,"clips":{"a.walk":\#(clip)}}"#.utf8)
        }
        let good = #"{"file":"drawn-home-a-walk.frames","fps":15,"size":[10,20],"originPx":[5,19.5],"frames":[[0,4],[4,6]]}"#
        let read = try SceneFrameTable.read(table(good))
        #expect(read.clips["a.walk"]?.frames == [0..<4, 4..<10])
        #expect(read.clips["a.walk"]?.road == [])
        let walks: String = good.replacingOccurrences(of: "[[0,4],[4,6]]", with: #"[[0,4],[4,6]],"road":[12.5,0]"#)
        #expect(try SceneFrameTable.read(table(walks)).clips["a.walk"]?.road == [12.5, 0])
        #expect(throws: SceneFrameTable.ReadError.self) { try SceneFrameTable.read(table(good, format: "longroad-drawn-loops")) }
        let refused: [String] = [
            #"{"file":"f.frames","fps":12,"size":[10,20],"originPx":[5,19],"frames":[[0,4]]}"#,
            #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4],[5,6]]}"#,
            #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[]}"#,
            #"{"file":"a/f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4]]}"#,
            #"{"file":"f.frames","fps":15,"size":[0,20],"originPx":[5,19],"frames":[[0,4]]}"#,
            #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4]],"road":[3,3]}"#,
            #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4]],"road":[-1]}"#,
        ]
        for clip in refused {
            #expect(throws: SceneFrameTable.ReadError.self, "\(clip)") { try SceneFrameTable.read(table(clip)) }
        }
    }
}
