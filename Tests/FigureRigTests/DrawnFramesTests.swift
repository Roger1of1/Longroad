import Foundation
import Testing
@testable import FigureRig

/// The figure as drawn frames (D-UI-21's prototype, 16 November 2026): the bank's format (`FigureFrameBank`), which drawing shows
/// when (`FigureFrameSchedule`), the hand-overs on drawing boundaries (`FigureFramePlayhead`), a real stage's ground seat followed
/// tick by tick, and the bank SceneRendering bundles (the nine key drawings, pose to pose).
@Suite("Drawn frames")
struct DrawnFramesTests {

    // MARK: - Banks

    /// A clip of `count` drawings at `rate` a second from `from`, standing for `rigClip`.
    static func rated(_ name: String, _ rigClip: String, rate: Int, count: Int, from: Double = 0, loops: Bool = false) -> FigureFrameBank.Clip {
        let drawings: [FigureFrameBank.Drawing] = (0..<count).map {
            FigureFrameBank.Drawing(file: "\(name)-\($0).webp", x: 0, y: 0, width: 10, height: 20)
        }
        let to: Double = from + Double(count) / Double(rate)
        return FigureFrameBank.Clip(
            name: name, rigClip: rigClip, from: from, to: to, loops: loops, rate: rate, canvasWidth: 100, canvasHeight: 120,
            anchorX: 50, anchorY: 110, pixelsPerUnit: 0.336, drawings: drawings
        )
    }

    /// A pose-to-pose clip whose drawings show from these display frames, over `frames` frames from 0.
    static func keyed(_ name: String, _ rigClip: String, at keyFrames: [Int], frames: Int, loops: Bool = false) -> FigureFrameBank.Clip {
        let drawings: [FigureFrameBank.Drawing] = keyFrames.enumerated().map {
            FigureFrameBank.Drawing(file: "\(name)-\($0.offset).webp", x: 0, y: 0, width: 10, height: 20, time: Double($0.element) / 30)
        }
        return FigureFrameBank.Clip(
            name: name, rigClip: rigClip, from: 0, to: Double(frames) / 30, loops: loops, rate: nil, canvasWidth: 100,
            canvasHeight: 120, anchorX: 50, anchorY: 110, pixelsPerUnit: 0.336, drawings: drawings
        )
    }

    /// The ground seat as a bank of in-betweens: the lowering at 15 a second over all of `sit_ground_down` (3.8 s, 57 drawings), the
    /// rest at 10 a second looping over 5 s (50), the rise at 15 over `sit_ground_up` (2.6 s, 39), the shape the real clips will
    /// take.
    static let seat = FigureFrameSchedule(bank: FigureFrameBank(body: "reference", clips: [
        rated("down", "sit_ground_down", rate: 15, count: 57),
        rated("rest", "sit_ground_idle", rate: 10, count: 50, loops: true),
        rated("up", "sit_ground_up", rate: 15, count: 39),
    ]))

    /// The runs of one value in `values`: each value with how many in a row.
    static func runs<T: Equatable>(_ values: [T]) -> [(value: T, count: Int)] {
        var out: [(value: T, count: Int)] = []
        for v in values {
            if let last = out.last, last.value == v { out[out.count - 1].count += 1 } else { out.append((v, 1)) }
        }
        return out
    }

    // MARK: - The schedule

    @Test("15 drawings a second at 30 frames a second: each drawing exactly two frames, in order, wherever in a frame the clip began")
    func fifteen() {
        let schedule = Self.seat
        // The clip's own time on the stage's k-th tick after it began: k/30 and the 1/240 s steps it had in the tick it began in
        // (1 to 8: the step it starts in counts), so in (k/30, (k+1)/30].
        for offset in [1.0 / 240, 4.0 / 240, 7.0 / 240, 8.0 / 240] {
            var shown: [Int] = []
            for k in 0..<114 {
                let t: Double = offset + Double(k) / 30
                let d = schedule.drawing(for: .clip("sit_ground_down", time: t))
                #expect(d?.clip == 0, "frame \(k)")
                shown.append(d?.index ?? -1)
            }
            let runs = Self.runs(shown)
            #expect(runs.map(\.value) == Array(0..<57), "offset \(offset)")
            #expect(runs.allSatisfy { $0.count == 2 }, "offset \(offset): \(runs.filter { $0.count != 2 })")
        }
        // A time summed from 1/240 s steps lands a hair off the frame's end it is on: still that frame (one second of steps, the
        // clip's 30th tick: frame 29, drawing 14). And the instant a clip starts is its first frame.
        var t = 0.0
        for _ in 0..<(8 * 30) { t += 1.0 / 240 }
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: t)) == FigureFrameSchedule.Drawing(clip: 0, index: 14))
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: t + 1.0 / 240)) == FigureFrameSchedule.Drawing(clip: 0, index: 15))
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: 0)) == FigureFrameSchedule.Drawing(clip: 0, index: 0))
    }

    @Test("10 drawings a second hold three frames each, and the rest loops round its span")
    func tenAndTheLoop() {
        let schedule = Self.seat
        var shown: [Int] = []
        for k in 0..<(3 * 150) {
            let d = schedule.drawing(for: .hold("sit_ground_idle", seconds: Double(k) / 30))
            #expect(d?.clip == 1)
            shown.append(d?.index ?? -1)
        }
        let runs = Self.runs(shown)
        #expect(runs.allSatisfy { $0.count == 3 }, "\(runs.filter { $0.count != 3 })")
        #expect(runs.map(\.value) == Array(0..<50) + Array(0..<50) + Array(0..<50), "three times round, 0 to 49")
        // The loop asked for by the rig clip's own time goes round the same way.
        #expect(schedule.drawing(for: .clip("sit_ground_idle", time: 5 + 4.0 / 30))?.index == 1)
        #expect(schedule.loops("sit_ground_idle") && !schedule.loops("sit_ground_down") && !schedule.loops("idle_breathe"))
    }

    @Test("nil outside the clips: another clip, before the span, after it, and a time that is not a number")
    func nilOutside() {
        let schedule = Self.seat
        for name in ["idle_breathe", "read_ground_idle", "walk", ""] {
            #expect(schedule.drawing(for: .clip(name, time: 1)) == nil, "\(name)")
            #expect(schedule.drawing(for: .hold(name, seconds: 1)) == nil, "\(name)")
        }
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: -1.0 / 240)) == nil, "before")
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: 3.8))?.index == 56, "the clip's own time stops at its duration")
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: 3.8 + 1.0 / 240)) == nil, "the span ends at 3.8 s")
        #expect(schedule.drawing(for: .clip("sit_ground_up", time: 2.5667))?.index == 38, "the rise's last moment")
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: .nan)) == nil)
        #expect(schedule.drawing(for: .hold("sit_ground_idle", seconds: -1)) == nil)
        // A clip that starts later than its rig clip: nil before its first drawing.
        let late = FigureFrameSchedule(bank: FigureFrameBank(body: "reference", clips: [
            Self.rated("down", "sit_ground_down", rate: 15, count: 10, from: 1),
        ]))
        #expect(late.drawing(for: .clip("sit_ground_down", time: 0.5)) == nil)
        #expect(late.drawing(for: .clip("sit_ground_down", time: 1)) == nil, "1 s is the end of frame 29")
        #expect(late.drawing(for: .clip("sit_ground_down", time: 1 + 1.0 / 240))?.index == 0)
    }

    @Test("pose to pose: each key from the frame its own time falls on until the next, the last until the span's end")
    func keysOwnTimes() {
        // The keys of 16 November 2026 in `sit_ground_down`: stand 0, look down 0.97 s, hips back 1.33, crouch 2.30, land 2.50.
        let keyFrames = [0, 29, 40, 69, 75]
        let schedule = FigureFrameSchedule(bank: FigureFrameBank(body: "reference", clips: [
            Self.keyed("down", "sit_ground_down", at: keyFrames, frames: 114),
            Self.keyed("rest", "sit_ground_idle", at: [0], frames: 300, loops: true),
        ]))
        var shown: [Int] = []
        for k in 0..<114 {
            shown.append(schedule.drawing(for: .clip("sit_ground_down", time: 3.0 / 240 + Double(k) / 30))?.index ?? -1)
        }
        let runs = Self.runs(shown)
        #expect(runs.map(\.value) == [0, 1, 2, 3, 4])
        #expect(runs.map(\.count) == [29, 11, 29, 6, 39], "\(runs.map(\.count))")
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: 3.8))?.index == 4, "the clip's own time stops at its duration")
        #expect(schedule.drawing(for: .clip("sit_ground_down", time: 3.8 + 1.0 / 240)) == nil)
        #expect(schedule.drawing(for: .hold("sit_ground_idle", seconds: 123.4))?.index == 0, "one key held for the whole rest")
        #expect(schedule.minimumFrames(of: FigureFrameSchedule.Drawing(clip: 0, index: 3)) == 2, "a key is never a one-frame flash")
        #expect(Self.seat.minimumFrames(of: FigureFrameSchedule.Drawing(clip: 1, index: 0)) == 3)
    }

    // MARK: - The playhead

    @Test("hand-overs fall on drawing boundaries: from the rig at once, between clips and back to the rig only once a drawing is held")
    func handOvers() {
        let schedule = Self.seat
        var playhead = FigureFramePlayhead()
        var shown: [FigureFrameSchedule.Drawing?] = []
        // Ticks 0-9: the rig stands (nothing the bank has); 10: the lowering starts and is on top for 105 ticks (3.5 s, until the
        // rest fades in over its end: an odd count, so its last drawing is not over when the rest comes on top); then the rest
        // for 61 ticks (the hold), the rise for 76, and the rig again.
        var tops: [FigurePlayheadScript] = Array(repeating: .rig, count: 10)
        tops += (0..<105).map { .clip("sit_ground_down", Double($0) / 30 + 2.0 / 240) }
        tops += (0..<61).map { .clip("sit_ground_idle", Double($0) / 30) }
        tops += (0..<76).map { .clip("sit_ground_up", Double($0) / 30 + 5.0 / 240) }
        tops += Array(repeating: .rig, count: 10)
        for (tick, top) in tops.enumerated() {
            shown.append(playhead.advance(top: top.top, tick: tick, schedule: schedule))
        }
        let runs = Self.runs(shown)
        #expect(runs.first?.value == nil && runs.first?.count == 10, "the rig until the lowering starts")
        #expect(runs[1].value == FigureFrameSchedule.Drawing(clip: 0, index: 0) && runs[1].count == 2, "its first drawing at once")
        // Every drawing exactly its hold: none cut short going out, none coming in.
        for run in runs where run.value != nil {
            #expect(run.count == schedule.minimumFrames(of: run.value!), "\(run.value!) held \(run.count) frames")
        }
        // The lowering's drawing 52 (ticks 114-115) is held its two frames although the rest came on top at tick 115; the rest
        // starts on tick 116 with its first drawing, and the rise on its first tick (the rest's drawing 19 was just over).
        #expect(shown[115] == FigureFrameSchedule.Drawing(clip: 0, index: 52))
        #expect(shown.firstIndex { $0?.clip == 1 } == 116)
        #expect(Self.runs(shown.compactMap { $0?.clip == 1 ? $0?.index : nil }).map(\.value) == Array(0..<20))
        #expect(shown.firstIndex { $0?.clip == 2 } == 176)
        #expect(Self.runs(shown.compactMap { $0?.clip == 2 ? $0?.index : nil }).map(\.value) == Array(0..<38))
        // The rise's last drawing it reached (37, ticks 250-251) is held its two frames, then the rig.
        #expect(shown[251] == FigureFrameSchedule.Drawing(clip: 2, index: 37) && shown[252] == nil)
        #expect(shown.suffix(10).allSatisfy { $0 == nil }, "the rig again")
    }

    @Test("a hand-over into a clip waits for one of its drawings to begin: no drawing comes in cut short either")
    func handOverIntoAClip() {
        let schedule = Self.seat
        var playhead = FigureFramePlayhead()
        // The rise begins while the rest's first drawing has been held two of its three frames: the rest's drawing stays its third
        // frame, then a frame more, for the rise's drawing 0 is half over; the rise comes in with drawing 1.
        let step: Double = 1.0 / 240
        _ = playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_idle", time: 0), tick: 0, schedule: schedule)
        _ = playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_idle", time: 1.0 / 30), tick: 1, schedule: schedule)
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_up", time: step), tick: 2, schedule: schedule)?.clip == 1)
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_up", time: 1.0 / 30 + step), tick: 3, schedule: schedule)?.clip == 1,
                "drawing 0 of the rise is half over: the rest's drawing stays a frame longer")
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_up", time: 2.0 / 30 + step), tick: 4, schedule: schedule)
                == FigureFrameSchedule.Drawing(clip: 2, index: 1))
        // From the rig, mid-drawing: the rig stays until the next drawing begins.
        var fromRig = FigureFramePlayhead()
        #expect(fromRig.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_down", time: 3.0 / 30 + step), tick: 0, schedule: schedule) == nil)
        #expect(fromRig.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_down", time: 4.0 / 30 + step), tick: 1, schedule: schedule)?.index == 2)
    }

    @Test("asked now and then (frames dropped), the playhead takes the stage as it finds it")
    func dropped() {
        let schedule = Self.seat
        var playhead = FigureFramePlayhead()
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_down", time: 1 + 1.0 / 240), tick: 30, schedule: schedule)?.index == 15)
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_down", time: 2 + 1.0 / 240), tick: 60, schedule: schedule)?.index == 30)
        // The rest, first seen 40 ticks later: its count starts there.
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_idle", time: 0.9), tick: 100, schedule: schedule)?.index == 0)
        #expect(playhead.advance(top: FigureFramePlayhead.Top(clip: "sit_ground_idle", time: 1.2), tick: 109, schedule: schedule)?.index == 3)
        #expect(playhead.advance(top: nil, tick: 300, schedule: schedule) == nil)
    }

    // MARK: - A real stage

    /// The resting posture's stage (the product's table: picks on the gesture track over the seat) at 30 frames a second for
    /// `seconds`, left after `leaveAt`, with a playhead following it: the drawings and the body track's top at every frame.
    static func followed(_ schedule: FigureFrameSchedule, slope: Double, leaveAt: Double, seconds: Double)
        -> (shown: [FigureFrameSchedule.Drawing?], tops: [String?], left: Bool) {
        var stage = GroundSitTests.stage(GroundSitTests.rest, slope: slope, triggers: .resting)
        var playhead = FigureFramePlayhead()
        var shown: [FigureFrameSchedule.Drawing?] = []
        var tops: [String?] = []
        func visit(_ t: Double, _ s: FigureActionStage) {
            tops.append(s.engine.playing.last { $0.track == .body }?.clip)
            shown.append(playhead.advance(stage: s, schedule: schedule))
        }
        GroundSitTests.advance(&stage, to: leaveAt, visit)
        stage.leave()
        GroundSitTests.advance(&stage, to: seconds, visit)
        return (shown, tops, stage.hasLeft)
    }

    @Test("a real stage's ground seat, tick by tick: the rig while standing, the lowering from its start, the rest looping, the rise, the rig")
    func realStage() {
        let schedule = Self.seat
        let (shown, tops, left) = Self.followed(schedule, slope: 5, leaveAt: 20, seconds: 30)
        let firstDown: Int? = tops.firstIndex { $0 == "sit_ground_down" }
        let firstShown: Int? = shown.firstIndex { $0 != nil }
        #expect(firstDown != nil && firstShown == firstDown, "the drawings start with the lowering")
        if let firstShown { #expect(shown[firstShown] == FigureFrameSchedule.Drawing(clip: 0, index: 0)) }
        // Inside each clip the drawings follow at their rate, every one exactly its frames (two in the lowering and the rise,
        // three in the rest), but the last before a hand-over, which may be held a frame or two longer.
        for (clip, each) in [(0, 2), (1, 3), (2, 2)] {
            let inside = Self.runs(shown.compactMap { $0?.clip == clip ? $0?.index : nil })
            #expect(!inside.isEmpty, "clip \(clip) is shown")
            #expect(inside.dropLast().allSatisfy { $0.count == each }, "clip \(clip): \(inside.filter { $0.count != each })")
            #expect((inside.last?.count ?? 0) >= each)
            // The lowering comes in from the rig and the rest from its own count, each with its first drawing; the rise follows its
            // own time and may come in with its second, when the rest's drawing was not yet over as it began.
            #expect(inside.first.map { clip == 2 ? $0.value <= 1 : $0.value == 0 } ?? false, "clip \(clip) comes in at its start")
            #expect(inside.map(\.value) == Array((inside.first?.value ?? 0)...(inside.last?.value ?? 0)) || clip == 1, "clip \(clip) in order")
        }
        #expect(Self.runs(shown.compactMap { $0?.clip }).map(\.value) == [0, 1, 2], "down, rest, up, once each, in order")
        // The rise follows its own time to its end; once the figure stands the rig draws again.
        let upIndices = shown.compactMap { $0?.clip == 2 ? $0?.index : nil }
        #expect((upIndices.last ?? 0) >= 37, "\(upIndices.first ?? -1)...\(upIndices.last ?? -1)")
        #expect(left && shown.last.flatMap({ $0 }) == nil && tops.last.flatMap({ $0 }) == nil, "stood up, the rig again")
        // Nothing is drawn while anything but the seat's clips is on top.
        for (top, d) in zip(tops, shown) where d != nil {
            #expect(["sit_ground_down", "sit_ground_idle", "sit_ground_up", nil].contains(top), "\(top ?? "nil")")
        }
    }

    // MARK: - The format

    static func manifest(_ clips: String, body: String = "reference") -> Data {
        Data("""
        { "format": "longroad-drawn-frames", "version": 1, "body": "\(body)", "displayRate": 30, "clips": [\(clips)] }
        """.utf8)
    }

    static let goodClip = """
        { "name": "down", "rigClip": "sit_ground_down", "from": 0, "to": 0.2, "loops": false, "rate": 15, "canvas": [392, 490],
          "anchor": [196, 450.8], "pixelsPerUnit": 0.335616,
          "drawings": [{ "file": "a.webp", "at": [1, 2], "size": [10, 20] }, { "file": "b.webp", "at": [3, 4], "size": [10, 20] },
                       { "file": "c.png", "at": [0, 0], "size": [392, 490] }] }
        """

    @Test("the format reads a clip at a rate and one pose to pose, and refuses what would judder or misplace a drawing")
    func format() throws {
        let read = try FigureFrameBank(json: Self.manifest(Self.goodClip))
        #expect(read.body == "reference" && read.clips.count == 1)
        #expect(read.clips[0].framesPerDrawing == 2 && read.clips[0].drawings[1] == FigureFrameBank.Drawing(file: "b.webp", x: 3, y: 4, width: 10, height: 20))
        let keys = """
            { "name": "rest", "rigClip": "sit_ground_idle", "from": 0, "to": 10, "loops": true, "canvas": [392, 490], "anchor": [196, 450.8],
              "pixelsPerUnit": 0.3356, "drawings": [{ "file": "k6.webp", "at": [82, 182], "size": [189, 275], "t": 0 }] }
            """
        let poseToPose = try FigureFrameBank(json: Self.manifest(keys))
        #expect(poseToPose.clips[0].rate == nil && poseToPose.clips[0].loops && poseToPose.clips[0].drawings[0].time == 0)

        func refused(_ clip: String, body: String = "reference", _ why: String) {
            #expect(throws: FigureFrameBank.FormatError.self, "\(why)") { try FigureFrameBank(json: Self.manifest(clip, body: body)) }
        }
        refused(Self.goodClip.replacingOccurrences(of: "\"rate\": 15", with: "\"rate\": 12"), "12 a second does not divide 30")
        refused(Self.goodClip.replacingOccurrences(of: "\"to\": 0.2", with: "\"to\": 0.3"), "three drawings at 15 a second span 0.2 s")
        refused(Self.goodClip.replacingOccurrences(of: "\"to\": 0.2", with: "\"to\": 0.21"), "a time off the display's frames")
        refused(Self.goodClip.replacingOccurrences(of: "[392, 490] }]", with: "[393, 490] }]"), "a box outside the canvas")
        refused(Self.goodClip.replacingOccurrences(of: "\"a.webp\"", with: "\"../a.webp\""), "a file outside the bank's folder")
        refused(Self.goodClip.replacingOccurrences(of: "\"a.webp\"", with: "\"a.jpg\""), "no alpha in a JPEG")
        refused(Self.goodClip.replacingOccurrences(of: "\"loops\": false", with: "\"loops\": false, \"speed\": 2"), "an unknown key")
        refused(Self.goodClip.replacingOccurrences(of: "\"size\": [10, 20] }, { \"file\": \"b.webp\"",
                                                   with: "\"size\": [10, 20], \"t\": 0 }, { \"file\": \"b.webp\""),
                "a time on a drawing of a clip at a rate")
        refused(keys.replacingOccurrences(of: "\"t\": 0 }", with: "\"t\": 0.5 }"), "the first key shows from `from`")
        refused(keys.replacingOccurrences(of: "\"t\": 0 }", with: "\"t\": 0 }, { \"file\": \"k7.webp\", \"at\": [0, 0], \"size\": [1, 1], \"t\": 0 }"),
                "two keys on one frame")
        refused(keys.replacingOccurrences(of: "\"t\": 0 }", with: "\"t\": 0 }, { \"file\": \"k7.webp\", \"at\": [0, 0], \"size\": [1, 1], \"t\": 10 }"),
                "a key at the span's end")
        refused(keys.replacingOccurrences(of: ", \"t\": 0", with: ""), "a key without its time")
        refused(Self.goodClip, body: "", "no body")
        refused(Self.goodClip + ", " + Self.goodClip, "two clips stand for one rig clip")
        #expect(throws: FigureFrameBank.FormatError.self) { try FigureFrameBank(json: Data("{ \"format\": \"longroad-postures\" }".utf8)) }
    }

    // MARK: - The bundled bank

    /// The bank SceneRendering bundles for the child (tools/figure-frames/pack/pack_bank.py), read from the repository.
    static let bundledFolder: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/SceneRendering/Resources/DrawnFrames/reference")

    @Test("the bundled bank: the child's nine key drawings pose to pose, every file there, each key at its time in its rig clip")
    func bundled() throws {
        let data = try Data(contentsOf: Self.bundledFolder.appendingPathComponent("drawn-reference.json"))
        let bank = try FigureFrameBank(json: data)
        #expect(bank.body == "reference")
        #expect(bank.clips.map(\.rigClip) == ["sit_ground_down", "sit_ground_idle", "sit_ground_up"])
        for clip in bank.clips {
            for drawing in clip.drawings {
                #expect(FileManager.default.fileExists(atPath: Self.bundledFolder.appendingPathComponent(drawing.file).path), "\(drawing.file)")
            }
            #expect(clip.pixelsPerUnit > 0.3 && clip.pixelsPerUnit <= 450.0 / 1168 + 1e-9, "sharp at @3x for a figure of about 150 pt, no larger")
        }
        let total: Int = bank.clips.reduce(0) { $0 + $1.drawings.count }
        #expect(total >= 9, "the nine keys (the seat's key also opens the rise)")
        // Followed through a real stage, every clip shows, in order, and the rig draws before and after.
        let (shown, tops, left) = Self.followed(FigureFrameSchedule(bank: bank), slope: 0, leaveAt: 20, seconds: 30)
        #expect(Self.runs(shown.compactMap { $0?.clip }).map(\.value) == [0, 1, 2])
        #expect(left && shown.last.flatMap({ $0 }) == nil, "stood up, the rig again")
        // Each key of the lowering comes on the frame its own time falls on, counted from the clip's start.
        let downStart: Int = tops.firstIndex { $0 == "sit_ground_down" } ?? 0
        for (k, drawing) in bank.clips[0].drawings.enumerated() {
            let frame: Int = FigureFrameBank.frames(drawing.time ?? -1)
            #expect(shown[downStart + frame] == FigureFrameSchedule.Drawing(clip: 0, index: k), "key \(k) at frame \(frame)")
        }
    }
}

/// One tick of a scripted stage for the playhead's tests: the rig (nothing the bank has on top), or a clip on top at its time.
enum FigurePlayheadScript {
    case rig
    case clip(String, Double)

    var top: FigureFramePlayhead.Top? {
        switch self {
        case .rig: nil
        case .clip(let name, let time): FigureFramePlayhead.Top(clip: name, time: time)
        }
    }
}
