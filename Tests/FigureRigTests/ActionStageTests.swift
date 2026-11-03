import Foundation
import Testing
@testable import FigureRig

/// The app's actions (the figure-animation handoff, backlog item 4): the stage that plays a program on a scene's clock
/// (`FigureActionStage`), the trigger table and its idle draws and cues (`FigureActionTriggers`, `FigureIdleSchedule`,
/// `FigureCueDetector`), the adaptive strip tolerance (`FigureStripBudget`), the bundled state table, and the pose helpers the
/// renderer uses (moving a pose on the ground, attachment keys).
@Suite("FigureActionStage")
struct ActionStageTests {
    static let fps = 30.0
    static let t0 = 800_000_000.0

    /// The clips playing (track tops) at each frame, sampled every `every` frames, from `t0` for `seconds`.
    static func run(_ stage: inout FigureActionStage, seconds: Double, every: Int = 1, _ visit: (Double, FigureActionStage) -> Void = { _, _ in }) {
        let frames = Int((seconds * fps).rounded())
        for frame in 1...frames {
            let t = stage.startTime + Double(frame) / fps
            stage.advance(to: t)
            if frame % every == 0 { visit(t - stage.startTime, stage) }
        }
    }

    /// The names of the clips on top of their tracks.
    static func tops(_ stage: FigureActionStage) -> [String] {
        let playing = stage.engine.playing
        return FigureClip.Track.allCases.compactMap { track in playing.last { $0.track == track }?.clip }
    }

    // MARK: - The clip program

    @Test("a standing clip plays at once, ends, rests and plays again from a fresh player")
    func clipLoops() {
        var stage = FigureActionStage(program: .clip("wave"), time: Self.t0)
        var starts: [Double] = []
        var wasPlaying = false
        Self.run(&stage, seconds: 12) { t, s in
            let playing = Self.tops(s).contains("wave")
            if playing && !wasPlaying { starts.append(t) }
            wasPlaying = playing
        }
        #expect(starts.first.map { $0 < 0.1 } == true, "starts at once: \(starts)")
        #expect(starts.count >= 3, "replays: \(starts)")
        if starts.count >= 2 {
            let clip = FigureClipLibrary.bundled["wave"]!
            // One turn: the clip, then the rest (the fade-out overlaps the clip's end).
            #expect(starts[1] - starts[0] > clip.duration && starts[1] - starts[0] < clip.duration + FigureActionStage.rest + 0.6, "\(starts)")
        }
        #expect(stage.turns >= 3)
    }

    @Test("a seated clip sits down first, plays from the seat, sits on, stands up, and starts over")
    func seatedChain() {
        var stage = FigureActionStage(program: .clip("sit_look_around"), time: Self.t0)
        var order: [String] = []
        Self.run(&stage, seconds: 20) { _, s in
            for name in Self.tops(s) where order.last != name { order.append(name) }
        }
        let firstTurn = Array(order.prefix(5))
        #expect(firstTurn == ["sit_down", "sit_idle", "sit_look_around", "sit_idle", "stand_up"], "\(order)")
        #expect(stage.turns >= 2, "a second turn starts: \(order)")
    }

    @Test("the seat's own clips sit down, sit, stand up")
    func sitChain() {
        for name in ["sit_down", "sit_idle", "stand_up"] {
            var stage = FigureActionStage(program: .clip(name), time: Self.t0)
            var order: [String] = []
            Self.run(&stage, seconds: 10) { _, s in
                for clip in Self.tops(s) where order.last != clip { order.append(clip) }
            }
            #expect(Array(order.prefix(3)) == ["sit_down", "sit_idle", "stand_up"], "\(name): \(order)")
        }
    }

    @Test("an unknown clip leaves the figure standing")
    func unknownClip() {
        var stage = FigureActionStage(program: .clip("no_such_clip"), time: Self.t0)
        Self.run(&stage, seconds: 2)
        #expect(!stage.engine.isBusy && stage.engine.locomotion == .standing)
        #expect(stage.pose().parts.count == FigurePart.allCases.count)
    }

    @Test("a step moves the figure on the ground, and the foot it stands on stays where it is in the scene")
    func plantedFeet() throws {
        // step_forward: the back foot swings through to the front while the front one carries the figure, then that one
        // closes up; the root moves 120 px.
        var stage = FigureActionStage(program: .clip("step_forward"), time: Self.t0)
        let clip = try #require(FigureClipLibrary.bundled["step_forward"])
        var scene: [[FigureJoints.Point]] = [[], []]
        var figure: [[FigureJoints.Point]] = [[], []]
        Self.run(&stage, seconds: clip.duration) { _, s in
            guard s.groundDistance < 60 else { return }   // the first half of the swing
            let p = s.engineNow()
            let at = FigureGround.point(along: s.groundDistance, slopeDegrees: p.slopeDegrees)
            let joints = p.joints()
            for side in 0..<2 {
                let ankle = joints.legs[side].ankle
                figure[side].append(ankle)
                scene[side].append(FigureJoints.Point(x: ankle.x + at.x, y: ankle.y + at.y))
            }
        }
        func travel(_ points: [FigureJoints.Point]) -> Double {
            points.map { hypot($0.x - points[0].x, $0.y - points[0].y) }.max() ?? 0
        }
        let planted = (0..<2).min { travel(scene[$0]) < travel(scene[$1]) }!
        #expect(scene[planted].count > 8)
        #expect(travel(scene[planted]) < 1, "the ankle it stands on, in the scene: \(travel(scene[planted])) px")
        #expect(travel(figure[planted]) > 45, "in figure space it moves with the root: \(travel(figure[planted])) px")
        #expect(travel(scene[1 - planted]) > 60, "the other foot steps: \(travel(scene[1 - planted])) px")
        #expect(abs(stage.groundDistance - 120) < 15, "one step forward: \(stage.groundDistance) px")
    }

    @Test("the same program gives the same pose at a time, however often frames were asked for")
    func frameRateIndependent() {
        for program in [FigureActionStage.Program.clip("sit_down"), .clip("scratch_head"), .director, .triggers(.recommended)] {
            var a = FigureActionStage(program: program, states: FigureStates.bundled, time: Self.t0)
            var b = a
            let end = Self.t0 + 219 / Self.fps
            Self.run(&a, seconds: 7.3)
            var t = Self.t0
            var k = 0
            while t < end {
                t = min(end, t + [0.011, 0.047, 0.016, 0.1][k % 4])
                b.advance(to: t)
                k += 1
            }
            #expect(a.time == end && b.time == end)
            #expect(a.pose() == b.pose(), "\(program)")
        }
    }

    @Test("freezeAt stops the figure at that time after its start")
    func freeze() {
        var stage = FigureActionStage(program: .clip("sit_down"), time: Self.t0, freezeAt: 3.5)
        stage.advance(to: Self.t0 + 3.5)
        let held = stage.pose()
        stage.advance(to: Self.t0 + 9)
        #expect(stage.time == Self.t0 + 3.5)
        #expect(stage.pose() == held)
        var free = FigureActionStage(program: .clip("sit_down"), time: Self.t0)
        Self.run(&free, seconds: 3.5)
        #expect(free.pose() == held, "the frozen pose is the pose at that time")
        #expect(Self.tops(stage) == ["sit_idle"], "seated: \(Self.tops(stage))")
    }

    @Test("a hidden part and an attachment come through the stage's pose")
    func attachments() {
        var stage = FigureActionStage(program: .clip("scratch_head"), time: Self.t0)
        var seen: Set<String> = []
        Self.run(&stage, seconds: 3) { _, s in
            for part in s.pose().parts { if let key = part.attachmentKey { seen.insert(key) } }
        }
        #expect(seen.contains("features@eyesHalf"), "\(seen)")
        #expect(seen.contains("hand_far@open"), "\(seen)")   // the far hand scratches since 31 October 2026
    }

    // MARK: - The director program

    @Test("the director tours the bundled table: it stops, picks idle clips, sits, rises and walks on")
    func directorTour() throws {
        let states = try FigureStates.loadBundled()
        var stage = FigureActionStage(program: .director, states: states, time: Self.t0)
        var visited: [String] = []
        var walking = 0, maxOffset = 0.0
        Self.run(&stage, seconds: 90, every: 3) { _, s in
            if let state = s.directorState, visited.last != state { visited.append(state) }
            if s.engine.locomotion == .walking { walking += 1 }
            maxOffset = max(maxOffset, abs(s.groundDistance))
        }
        #expect(visited.first == "walk")
        for state in ["stand", "sit_down", "sit_idle", "stand_up"] { #expect(visited.contains(state), "\(state): \(visited)") }
        #expect(visited.contains("scratch") || visited.contains("stretch"), "an idle pick: \(visited)")
        #expect(visited.dropFirst().contains("walk"), "walks on: \(visited)")
        #expect(walking > 0)
        #expect(maxOffset < 30, "the walk, its stop and its start are in place; the table's clips stay put: \(maxOffset) px")
    }

    @Test("without a table the director program stands still")
    func directorWithoutTable() {
        var stage = FigureActionStage(program: .director, states: nil, time: Self.t0)
        Self.run(&stage, seconds: 2)
        #expect(stage.directorState == nil && !stage.engine.isBusy)
    }

    // MARK: - The triggers program

    @Test("the recommended table: idle picks from its list after its waits, and a cue's clip at once")
    func triggersProgram() {
        let table = FigureActionTriggers.recommended
        var stage = FigureActionStage(program: .triggers(table), time: Self.t0)
        var started: [(Double, String)] = []
        var last: [String] = []
        Self.run(&stage, seconds: 150) { t, s in
            let tops = Self.tops(s)
            for name in tops where !last.contains(name) { started.append((t, name)) }
            last = tops
        }
        let picks = table.idle.map(\.clip)
        #expect(started.count >= 3, "\(started)")
        #expect(started.allSatisfy { picks.contains($0.1) }, "\(started)")
        if let first = started.first { #expect(first.0 >= table.idleWait.lowerBound && first.0 <= table.idleWait.upperBound + 0.1, "\(first)") }
        var cued = FigureActionStage(program: .triggers(table), time: Self.t0)
        cued.cue(.focusEnded)
        cued.advance(to: Self.t0 + 0.2)
        #expect(Self.tops(cued) == ["stretch"], "the cue's clip: \(Self.tops(cued))")
    }

    @Test("the recommended table names bundled clips that keep the feet where they are")
    func recommendedClips() {
        let table = FigureActionTriggers.recommended
        #expect(table.missingClips(in: .bundled).isEmpty)
        #expect(table.clips == ["idle_breathe", "look_around", "nod", "shift_weight", "stretch", "scratch_head"])
        for name in table.idle.map(\.clip) {
            var stage = FigureActionStage(program: .clip(name), time: Self.t0)
            let clip = FigureClipLibrary.bundled[name]!
            Self.run(&stage, seconds: clip.duration + (clip.loop.map { $0.end - $0.start } ?? 0) + 1)
            #expect(abs(stage.groundDistance) < 2, "\(name) ends where it began: \(stage.groundDistance) px")
        }
    }

    @Test("idle draws: seeded, within the wait, by weight")
    func idleSchedule() {
        let table = FigureActionTriggers(idleWait: 20...40, idle: [.init("a", weight: 3), .init("b", weight: 1), .init("c", weight: 0)])
        var a = FigureIdleSchedule(triggers: table, seed: 9, time: 100)
        var b = FigureIdleSchedule(triggers: table, seed: 9, time: 100)
        var counts: [String: Int] = [:]
        var t = 100.0
        for _ in 0..<400 {
            let due = a.due!
            #expect(due - t >= 20 && due - t < 40)
            #expect(a.pick(at: due - 0.01) == nil)
            let pick = a.pick(at: due)!
            #expect(b.pick(at: due) == pick)
            counts[pick, default: 0] += 1
            #expect(a.due == nil && a.pick(at: due + 100) == nil, "waits for rearm")
            t = due + 5
            a.rearm(at: t)
            b.rearm(at: t)
        }
        #expect(counts["c"] == nil)
        #expect((counts["a"] ?? 0) > 2 * (counts["b"] ?? 0), "\(counts)")
    }

    @Test("cues: a focus session's end once, from its end and only soon after it; a long seated stretch once per stretch")
    func cues() {
        var d = FigureCueDetector(longSeatedSeconds: 60)
        #expect(d.observe(time: 0, focusEnd: nil, seated: false).isEmpty, "no session yet: no end")
        #expect(d.observe(time: 1, focusEnd: nil, seated: true).isEmpty)
        #expect(d.observe(time: 30, focusEnd: nil, seated: true).isEmpty)
        #expect(d.observe(time: 61, focusEnd: nil, seated: true) == [.longSeated])
        #expect(d.observe(time: 90, focusEnd: nil, seated: true).isEmpty, "once per stretch")
        #expect(d.observe(time: 90.5, focusEnd: 91, seated: false).isEmpty, "before the end")
        #expect(d.observe(time: 91, focusEnd: 91, seated: false) == [.focusEnded])
        #expect(d.observe(time: 92, focusEnd: 91, seated: false).isEmpty, "once per end")
        #expect(d.observe(time: 100, focusEnd: 91, seated: true).isEmpty)
        #expect(d.observe(time: 161, focusEnd: 91, seated: true) == [.longSeated], "a new stretch")
        #expect(d.observe(time: 300, focusEnd: 200, seated: false).isEmpty, "an end seen long after it is not cued")
        #expect(d.observe(time: 405, focusEnd: 400, seated: false) == [.focusEnded], "a later session's end, within the window")
        #expect(d.observe(time: 406, focusEnd: .nan, seated: false).isEmpty)
    }

    // MARK: - Cost

    /// The app's rule (SceneRendering's `RigPoseSource.stripBudget`).
    static func budget() -> FigureStripBudget {
        FigureStripBudget(fine: 3, coarse: 6, high: 300, low: 220, dwell: 0.5, every: 0.1)
    }

    @Test("the strip budget: one measure (strips at fine), coarse above `high`, fine below `low`, at least `dwell` in a state")
    func stripBudget() {
        var budget = Self.budget()
        #expect(budget.tolerance == 3 && !budget.isCoarse)
        // (time, strips at 3 px, coarse after the decision)
        let steps: [(Double, Int, Bool)] = [
            (0, 180, false), (0.1, 299, false), (0.2, 310, true), (0.3, 150, true), (0.6, 150, true), (0.7, 250, true),
            (0.8, 219, false), (0.9, 400, false), (1.2, 400, false), (1.3, 400, true),
        ]
        for (time, strips, coarse) in steps {
            budget.decide(stripsAtFine: strips, at: time)
            #expect(budget.isCoarse == coarse, "\(time) s, \(strips) strips")
        }
        #expect(budget.tolerance == 6 && budget.since == 1.3)
    }

    @Test("the strip budget is a function of time: a sitting chain switches once down and once up, at the same moments at any frame rate")
    func stripBudgetSteady() {
        var switchTimes: [[Double]] = []
        var tolerances: [[Double]] = []
        for rate in [30.0, 60.0, 240.0] {
            var stage = FigureActionStage(program: .clip("sit_idle"), stripTolerance: 3, time: Self.t0)
            var budget = Self.budget()
            var switches: [Double] = []
            var sampled: [Double] = []
            let step = Int(rate / 30)
            for frame in 1...Int(7.8 * rate) {
                let wasCoarse = budget.isCoarse
                budget.advance(&stage, to: Self.t0 + Double(frame) / rate)
                if budget.isCoarse != wasCoarse { switches.append(budget.since - Self.t0) }
                if frame % step == 0 { sampled.append(budget.tolerance) }
            }
            #expect(stage.time == Self.t0 + 7.8, "the stage is at the frame's time")
            switchTimes.append(switches)
            tolerances.append(sampled)
        }
        #expect(switchTimes[0].count == 2, "one turn: down and up, \(switchTimes[0])")
        #expect(switchTimes.allSatisfy { $0 == switchTimes[0] }, "the same moments: \(switchTimes)")
        #expect(tolerances.allSatisfy { $0 == tolerances[0] }, "the same tolerance at the same times")
        // Asked at once (within `FigureActionPlayer.maxCatchUp`, beyond which the stage and the budget skip), the same state as
        // frame by frame.
        var once = FigureActionStage(program: .clip("sit_idle"), stripTolerance: 3, time: Self.t0)
        var budget = Self.budget()
        budget.advance(&once, to: Self.t0 + 1.9)
        #expect(budget.isCoarse && budget.since - Self.t0 == switchTimes[0][0])
    }

    @Test("pose(layout:) is pose() on the player's own layout (the copy of pose()'s lines stays in step)")
    func layoutPoseMatches() {
        for name in ["scratch_head", "sit_look_around", "stretch", "wave"] {
            var stage = FigureActionStage(program: .clip(name), stripTolerance: 3, time: Self.t0)
            Self.run(&stage, seconds: 6, every: 7) { _, s in
                let p = s.engineNow()
                #expect(p.pose(layout: p.layout) == p.pose(), "\(name)")
            }
            #expect(stage.pose(stripTolerance: 3) == stage.pose())
            #expect(stage.pose(stripTolerance: 6).stripCount <= stage.pose().stripCount)
        }
    }

    @Test("a seated pose cut within the budget costs far fewer strips")
    func seatedCost() {
        var stage = FigureActionStage(program: .clip("sit_idle"), stripTolerance: 3, time: Self.t0)
        var budget = Self.budget()
        budget.advance(&stage, to: Self.t0 + 3.5)
        let fine = stage.pose().stripCount
        let cut = stage.pose(stripTolerance: budget.tolerance).stripCount
        #expect(fine > 350, "seated at 3 px: \(fine)")
        #expect(cut < fine * 2 / 3 && budget.isCoarse, "within the budget: \(cut)")
    }

    // MARK: - Helpers

    @Test("the bundled state table is the lab's")
    func bundledStates() throws {
        let bundled = try FigureStates.loadBundled()
        #expect(bundled == (try DirectorFixture.states()))
        #expect(FigureStates.bundled == bundled)
    }

    @Test("moving a pose moves every strip; the ground rises with the slope; attachment keys")
    func helpers() {
        var stage = FigureActionStage(program: .clip("wave"), time: Self.t0)
        Self.run(&stage, seconds: 0.5)
        let pose = stage.pose()
        let moved = pose.moved(x: 10, y: -2)
        for (a, b) in zip(pose.parts.flatMap(\.strips), moved.parts.flatMap(\.strips)) {
            #expect(b.transform.tx == a.transform.tx + 10 && b.transform.ty == a.transform.ty - 2 && b.source == a.source)
        }
        #expect(pose.moved(x: 0, y: 0) == pose)
        let p = FigureGround.point(along: 100, slopeDegrees: 45)
        #expect(abs(p.x - 100) < 1e-12 && abs(p.y + 100) < 1e-9)
        let none = FigureGround.point(along: .nan, slopeDegrees: 5)
        #expect(none.x == 0 && none.y == 0)
        #expect(PartPose(part: .handNear, strips: [], attachment: "scratch").attachmentKey == "hand_near@scratch")
        #expect(PartPose(part: .eyeHighlight, strips: [], attachment: PartPose.hidden).attachmentKey == nil)
        #expect(PartPose(part: .features, strips: []).attachmentKey == nil)
    }
}
