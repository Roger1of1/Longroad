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
        for program in [FigureActionStage.Program.clip("sit_down"), .clip("scratch_head"), .director, .triggers(PacksTests.standing)] {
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

    @Test("a product table on the triggers program: idle picks from its list after its waits, and a cue's clip at once")
    func triggersProgram() {
        let table = PacksTests.standing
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
        let firstWait = table.firstWait ?? table.idleWait
        if let first = started.first { #expect(first.0 >= firstWait.lowerBound && first.0 <= firstWait.upperBound + 0.1, "\(first)") }
        var cued = FigureActionStage(program: .triggers(table), time: Self.t0)
        cued.cue(.focusEnded)
        cued.advance(to: Self.t0 + 0.2)
        #expect(Self.tops(cued) == ["stretch"], "the cue's clip: \(Self.tops(cued))")
    }

    @Test("every product table's clips that are bundled end by themselves and where they began; none picks the breath; the standing ones keep the feet, the seated ones the seat")
    func productClips() {
        var standingClips: Set<String> = [], seatedClips: Set<String> = []
        for cell in FigurePackCell.all {
            let tables = FigurePacks.product.triggers(for: cell)!
            standingClips.formUnion(tables.table(for: "standing")!.idle.map(\.clip))
            seatedClips.formUnion(tables.table(for: "resting")!.clips + tables.table(for: "reading")!.clips)
            for posture in ["standing", "resting", "reading"] {
                // Not the breath, which shows nothing.
                #expect(!tables.table(for: posture)!.idle.contains { $0.clip == "idle_breathe" }, "\(cell) \(posture)")
            }
        }
        // No standing clip of the whole body in a seated table: the stage would refuse it (`keepsSeat`), and the table does not ask.
        let seat = FigureClipLibrary.bundled["sit_ground_idle"]!
        for name in seatedClips.sorted() {
            guard let clip = FigureClipLibrary.bundled[name] else { continue }   // lane A's seated clips (PacksTests.everyClipIsBundled)
            #expect(FigureActionStage.keepsSeat(clip, over: seat), "\(name) keeps the seat")
        }
        for name in standingClips.union(seatedClips).sorted() {
            guard let clip = FigureClipLibrary.bundled[name] else { continue }
            // A pick that held a loop would hold the figure in it for good: the posture program releases only its own hold.
            #expect(clip.loop == nil, "\(name) ends by itself")
            var stage = FigureActionStage(program: .clip(name), time: Self.t0)
            Self.run(&stage, seconds: clip.duration + 1)
            #expect(abs(stage.groundDistance) < 2, "\(name) ends where it began: \(stage.groundDistance) px")
        }
    }

    @Test("the older man's cells: calmer, his near hand (the cane's) never asked for, no stretch (the cane would swing off the ground)")
    func olderTables() throws {
        for cell in FigurePackCell.all where cell.age == .old {
            let tables = FigurePacks.product.triggers(for: cell)!
            let standing = tables.table(for: "standing")!
            #expect(!standing.clips.contains("stretch") && !standing.clips.contains("hands_on_knees")
                    && !standing.clips.contains("hands_on_knees_once") && standing.firstPick == nil, "\(cell): \(standing.clips)")
            #expect(standing.idleWait.lowerBound >= 4, "\(cell): calmer")
            // The older man holds his cane in the near hand while he stands and walks: no standing pick, cue or walking stop's
            // gesture reaches with it (an IK target on hand0). Seated the stick leans on his shoulder and the near hand is the seat's
            // clips' where they bring it to the chest or the face (the book, the seated yawn's hand to the mouth; `SeatedCane.swift`,
            // `GroundSitTests.olderManKeepsHisCane`).
            let gestures: [String] = FigurePacks.product.walkBreaks(for: cell)?.gestures ?? []
            for name in standing.clips + gestures {
                let clip = try #require(FigureClipLibrary.bundled[name], "\(name) is bundled")
                #expect(clip.ik[.hand0] == nil, "\(name) reaches with the near hand")
            }
        }
    }

    @Test("idle draws: seeded, within the wait, by weight, never the same clip twice in a row while there is another")
    func idleSchedule() {
        let table = FigureActionTriggers(
            idleWait: 20...40, idle: [.init("a", weight: 3), .init("b", weight: 1), .init("c", weight: 1), .init("d", weight: 0)]
        )
        var a = FigureIdleSchedule(triggers: table, seed: 9, time: 100)
        var b = FigureIdleSchedule(triggers: table, seed: 9, time: 100)
        var counts: [String: Int] = [:]
        var t = 100.0
        var previous: String?
        for _ in 0..<600 {
            let due = a.due!
            #expect(due - t >= 20 && due - t < 40)
            #expect(a.pick(at: due - 0.01) == nil)
            let pick = a.pick(at: due)!
            #expect(b.pick(at: due) == pick)
            #expect(pick != previous, "\(pick) twice in a row")
            #expect(a.lastPick == pick)
            previous = pick
            counts[pick, default: 0] += 1
            #expect(a.due == nil && a.pick(at: due + 100) == nil, "waits for rearm")
            t = due + 5
            a.rearm(at: t)
            b.rearm(at: t)
        }
        #expect(counts["d"] == nil)
        // After a or another, the next draw is from the rest by weight: a draws about 3/5 of the time after b or c, never after a.
        #expect((counts["a"] ?? 0) > (counts["b"] ?? 0) && (counts["a"] ?? 0) > (counts["c"] ?? 0), "\(counts)")
        #expect((counts["b"] ?? 0) > 100 && (counts["c"] ?? 0) > 100, "\(counts)")
        // A table of one clip draws it every time.
        var one = FigureIdleSchedule(triggers: FigureActionTriggers(idleWait: 1...2, idle: [.init("nod")]), seed: 3, time: 0)
        for _ in 0..<5 {
            let due = one.due!
            #expect(one.pick(at: due) == "nod")
            one.rearm(at: due + 1)
        }
        // A first pick (a walking stop's gesture) comes first, then the draws as before, never it twice in a row.
        let first = FigureActionTriggers(idleWait: 1...2, idle: [.init("a"), .init("b")], firstPick: "a")
        var forced = FigureIdleSchedule(triggers: first, seed: 9, time: 0)
        var drawn: [String] = []
        for _ in 0..<6 {
            let due = forced.due!
            drawn.append(forced.pick(at: due)!)
            forced.rearm(at: due + 1)
        }
        #expect(drawn == ["a", "b", "a", "b", "a", "b"], "\(drawn)")
        #expect(first.clips == ["a", "a", "b"])
        // A new table keeps the wait under way and the last pick (a new cell on the same stage).
        var retabled = FigureIdleSchedule(triggers: table, seed: 9, time: 100)
        let due = retabled.due!
        let other = FigureActionTriggers(idleWait: 50...60, idle: [.init("x"), .init("y")])
        retabled.retable(other)
        #expect(retabled.due == due && retabled.triggers == other)
        #expect(["x", "y"].contains(retabled.pick(at: due)!))
    }

    // MARK: - A posture with the trigger table (the product's standing figure, 4 November 2026)

    /// The bundled manifest's standing posture: the cyclic breath held, its first frame the still.
    static let breathing = FigurePostures.Clips(hold: "idle_breathe", stillClip: "idle_breathe", stillAt: 0)

    /// Advances `stage` frame by frame (30 fps) from its latest time for `seconds`, calling `visit` with the time since its start.
    static func play(_ stage: inout FigureActionStage, seconds: Double, _ visit: (Double, FigureActionStage) -> Void = { _, _ in }) {
        let from = stage.time
        for frame in 1...Int((seconds * fps).rounded()) {
            stage.advance(to: from + Double(frame) / fps)
            visit(stage.time - stage.startTime, stage)
        }
    }

    @Test("standing with the table: the breath held, a pick over it after each wait, the breath alone again between picks")
    func standingPicks() {
        let table = PacksTests.standing
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        #expect(stage.engine.options.idle == FigureActionStage.standingIdle, "the layered idle on a standing hold")
        var picks: [(start: Double, clip: String)] = []
        var breathingAlone: [Double] = []
        var last: [String] = []
        Self.play(&stage, seconds: 300) { t, s in
            let tops = Self.tops(s)
            for name in tops where !last.contains(name) && name != "idle_breathe" { picks.append((t, name)) }
            if s.engine.playing.map(\.clip) == ["idle_breathe"] { breathingAlone.append(t) }
            last = tops
        }
        #expect(picks.count >= 10, "\(picks)")
        #expect(picks.allSatisfy { table.idle.map(\.clip).contains($0.clip) }, "\(picks)")
        let firstWait = table.firstWait ?? table.idleWait
        if let first = picks.first {
            #expect(first.start >= firstWait.lowerBound && first.start <= firstWait.upperBound + 1, "the first pick after a first wait: \(first)")
        }
        for (a, b) in zip(picks, picks.dropFirst()) {
            #expect(b.start - a.start >= table.idleWait.lowerBound, "a whole wait of breathing between picks: \(a) \(b)")
            #expect(breathingAlone.contains { $0 > a.start && $0 < b.start }, "the breath alone again between \(a) and \(b)")
        }
        // The same seed and times give the same picks.
        var again = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        var picksAgain: [String] = []
        last = []
        Self.play(&again, seconds: 300) { _, s in
            let tops = Self.tops(s)
            for name in tops where !last.contains(name) && name != "idle_breathe" { picksAgain.append(name) }
            last = tops
        }
        #expect(picksAgain == picks.map(\.clip))
        // Without a table the breath is held for good; a seated hold plays without the layered idle.
        var plain = FigureActionStage(program: .posture(Self.breathing), time: Self.t0)
        var onlyBreath = true
        Self.play(&plain, seconds: 60) { t, s in onlyBreath = onlyBreath && (t < 0.1 || s.engine.playing.map(\.clip) == ["idle_breathe"]) }
        #expect(onlyBreath)
        #expect(FigureActionStage(program: .posture(PostureManifestTests.sitting, triggers: table), time: Self.t0).engine.options.idle == 0)
    }

    @Test("a pick of the hold itself keeps the hold going: the breath is never let go")
    func pickOfTheHold() {
        let table = FigureActionTriggers(idleWait: 1...2, idle: [.init("idle_breathe")])
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        var alone = true
        Self.play(&stage, seconds: 30) { t, s in alone = alone && (t < 0.1 || (s.engine.playing.count == 1 && s.engine.playing[0].held)) }
        #expect(alone)
    }

    @Test("cues on a posture: the stretch at a session's end over the breath, then the breath; each hold takes only its own cue")
    func postureCues() {
        let table = PacksTests.table("standing", energy: .low)
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        Self.play(&stage, seconds: 2)
        #expect(stage.accepts(.focusEnded) && stage.accepts(.energyReported), "a standing hold: the session's end and the check-in's tell")
        #expect(!FigureActionStage(program: .posture(Self.breathing, triggers: PacksTests.standing), time: Self.t0).accepts(.energyReported),
                "steady has no tell: the table names none")
        stage.cue(.focusEnded)
        Self.play(&stage, seconds: 0.2)
        #expect(Self.tops(stage) == ["stretch"], "\(Self.tops(stage))")
        let stretch = FigureClipLibrary.bundled["stretch"]!
        Self.play(&stage, seconds: stretch.duration + 1)
        #expect(Self.tops(stage) == ["idle_breathe"], "the breath again: \(Self.tops(stage))")
        #expect(abs(stage.groundDistance) < 2, "the feet where they were: \(stage.groundDistance) px")
        #expect(!FigureActionStage(program: .posture(Self.breathing), time: Self.t0).accepts(.focusEnded), "no table, no cue")
        let seated = FigureActionStage(program: .posture(PostureManifestTests.sitting, triggers: table), time: Self.t0)
        #expect(seated.accepts(.energyReported) && !seated.accepts(.focusEnded), "a seated hold: the tell, not a stretch from the seat")
        #expect(!FigureActionStage(program: .clip("wave"), time: Self.t0).accepts(.focusEnded))
        // The check-in's tell over the stand: the yawn at once, then the breath.
        var told = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        Self.play(&told, seconds: 0.5)
        told.cue(.energyReported)
        Self.play(&told, seconds: 0.2)
        #expect(Self.tops(told).contains("yawn"), "the tell: \(Self.tops(told))")
    }

    @Test("a new cell's table on the same clips plays on in place: the hold, the pick under way and the wait kept, the next pick from the new table")
    func tableChangesInPlace() throws {
        let fine = PacksTests.standing, tired = PacksTests.table("standing", energy: .low)
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: fine), time: Self.t0)
        var picked: String?
        for frame in 1...(30 * 60) where picked == nil {
            stage.advance(to: Self.t0 + Double(frame) / Self.fps)
            picked = Self.tops(stage).first { $0 != "idle_breathe" }
        }
        let pick = try #require(picked)
        Self.play(&stage, seconds: 0.5)
        let before = stage.engineNow().joints()
        let changed = stage.change(to: Self.breathing, triggers: tired)
        #expect(changed && stage.program == .posture(Self.breathing, triggers: tired))
        #expect(Self.tops(stage).contains(pick), "\(pick) plays on")
        #expect(stage.engineNow().joints() == before, "nothing moves at the change")
        // The same table again changes nothing; a seat's clips are not this stand's.
        let again = stage.change(to: Self.breathing, triggers: tired)
        let toSeat = stage.change(to: PostureManifestTests.groundRest, triggers: PacksTests.resting)
        #expect(again && !toSeat)
        var later: [String] = [], last: [String] = Self.tops(stage)
        Self.play(&stage, seconds: 90) { _, s in
            let tops = Self.tops(s)
            for name in tops where !last.contains(name) && name != "idle_breathe" { later.append(name) }
            last = tops
        }
        let tiredPicks = Set(tired.idle.map(\.clip))
        #expect(!later.isEmpty && later.allSatisfy(tiredPicks.contains), "the new table's picks: \(later)")
        // A left stage takes no new table.
        stage.leave()
        Self.play(&stage, seconds: 0.1)
        let afterLeaving = stage.change(to: Self.breathing, triggers: fine)
        #expect(!afterLeaving)
    }

    @Test("quiet: nothing picked or cued while a change's blend draws the stage, a whole wait after it; after a gap, a wait from the return")
    func quietAndGaps() {
        let table = FigureActionTriggers(idleWait: 10...12, idle: [.init("look_around")], cues: [.focusEnded: "stretch"])
        // A blend draws the stage for 30 s (quiet at every frame): the breath alone, the cue given at 15 s kept waiting.
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        var breathOnly = true
        for frame in 1...900 {
            let t = Self.t0 + Double(frame) / Self.fps
            if frame == 450 { stage.cue(.focusEnded) }
            stage.quiet(until: t)
            stage.advance(to: t)
            breathOnly = breathOnly && Self.tops(stage).allSatisfy { $0 == "idle_breathe" }
        }
        #expect(breathOnly, "nothing picked or cued while quiet")
        Self.play(&stage, seconds: 0.2)
        #expect(Self.tops(stage) == ["stretch"], "the cue as soon as the quiet is over: \(Self.tops(stage))")
        // Without the cue, the first pick comes a whole wait after the quiet.
        var picked = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        for frame in 1...900 {
            let t = Self.t0 + Double(frame) / Self.fps
            picked.quiet(until: t)
            picked.advance(to: t)
        }
        var first: Double?
        Self.play(&picked, seconds: 15) { t, s in if first == nil && Self.tops(s).contains("look_around") { first = t } }
        #expect(first.map { $0 >= 30 + 10 } == true, "the first pick a whole wait after the quiet: \(String(describing: first))")
        // Away for a minute (no frames, the gap skipped): the pick that fell due meanwhile waits a whole wait from the return.
        var away = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        away.advance(to: Self.t0 + 0.5)
        away.advance(to: Self.t0 + 60)
        #expect(Self.tops(away) == ["idle_breathe"], "not at once on the return: \(Self.tops(away))")
        var back: Double?
        Self.play(&away, seconds: 15) { t, s in if back == nil && Self.tops(s).contains("look_around") { back = t } }
        #expect(back.map { $0 >= 58 + 10 } == true, "a whole wait from the return: \(String(describing: back))")
    }

    @Test("a first wait: soon after the stage starts and soon after the figure was away, an idle wait between picks, none after a cue")
    func firstWait() {
        let table = FigureActionTriggers(idleWait: 10...12, firstWait: 2...3, idle: [.init("nod")], cues: [.focusEnded: "stretch"])
        func starts(_ stage: inout FigureActionStage, seconds: Double) -> [Double] {
            var out: [Double] = [], last: [String] = []
            Self.play(&stage, seconds: seconds) { t, s in
                let tops = Self.tops(s)
                if tops.contains("nod") && !last.contains("nod") { out.append(t) }
                last = tops
            }
            return out
        }
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        let early = starts(&stage, seconds: 30)
        #expect(early.first.map { $0 >= 2 && $0 <= 3.1 } == true, "the first pick after a first wait: \(early)")
        for (a, b) in zip(early, early.dropFirst()) { #expect(b - a >= 10, "an idle wait between picks: \(early)") }
        // Away for a minute (no frames, the gap skipped): a first wait from the return.
        stage.advance(to: stage.time + 60)
        let since = stage.time - stage.startTime
        let back = starts(&stage, seconds: 6)
        #expect(back.first.map { $0 - since >= 2 && $0 - since <= 3.1 } == true, "soon after the return: \(back) (back at \(since))")
        // A cue's clip counts as the first action: the next pick waits an idle wait.
        var cued = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        cued.cue(.focusEnded)
        let afterCue = starts(&cued, seconds: 20)
        let stretch = FigureClipLibrary.bundled["stretch"]!.duration
        #expect(afterCue.first.map { $0 >= stretch + 10 } == true, "an idle wait after the cue's stretch: \(afterCue)")
    }

    @Test("leaving a posture with the table: a pick still playing is cut, nothing more is picked or cued, the figure soon stands")
    func leavingCutsThePick() throws {
        let table = PacksTests.standing
        var stage = FigureActionStage(program: .posture(Self.breathing, triggers: table), time: Self.t0)
        var picked: String?
        for frame in 1...(30 * 120) where picked == nil {
            stage.advance(to: Self.t0 + Double(frame) / Self.fps)
            picked = Self.tops(stage).first { $0 != "idle_breathe" }
        }
        let pick = try #require(picked)
        Self.play(&stage, seconds: 0.5)
        #expect(Self.tops(stage).contains(pick), "\(pick) plays")
        stage.leave()
        stage.cue(.focusEnded)
        var leftAfter: Double?
        Self.play(&stage, seconds: 3) { t, s in if leftAfter == nil && s.hasLeft { leftAfter = t } }
        let since = stage.time - stage.startTime - 3
        let after = try #require(leftAfter.map { $0 - since }, "\(pick) was not cut")
        #expect(after <= 1, "the figure stands \(after) s after the posture is left, mid-\(pick)")
        #expect(!stage.accepts(.focusEnded), "no cue once left")
        var quiet = true
        Self.play(&stage, seconds: 60) { _, s in quiet = quiet && !s.engine.isBusy }
        #expect(quiet, "nothing is picked after the posture is left")
    }

    @Test("cues: a focus session's end once, from its end and only soon after it")
    func cues() {
        var d = FigureCueDetector(focusEndWindow: 10)
        #expect(d.observe(time: 0, focusEnd: nil).isEmpty, "no session yet: no end")
        #expect(d.observe(time: 90.5, focusEnd: 91).isEmpty, "before the end")
        #expect(d.observe(time: 91, focusEnd: 91) == [.focusEnded])
        #expect(d.observe(time: 92, focusEnd: 91).isEmpty, "once per end")
        #expect(d.observe(time: 300, focusEnd: 200).isEmpty, "an end seen long after it is not cued")
        #expect(d.observe(time: 405, focusEnd: 400) == [.focusEnded], "a later session's end, within the window")
        #expect(d.observe(time: 406, focusEnd: .nan).isEmpty)
    }

    @Test("energyReported: once per new check-in within its window, never for an old one, never for the same one twice")
    func energyReportedCue() {
        var d = FigureCueDetector(focusEndWindow: 10, energyReportWindow: 30)
        #expect(d.observe(time: 0, focusEnd: nil, energyReport: nil).isEmpty, "no report: no tell")
        // An old check-in (Home opened an hour after it): never, and not later either.
        #expect(d.observe(time: 3_600, focusEnd: nil, energyReport: 0).isEmpty)
        #expect(d.observe(time: 3_601, focusEnd: nil, energyReport: 0).isEmpty)
        // A new one, seen 4 s after it was made: once.
        #expect(d.observe(time: 3_700, focusEnd: nil, energyReport: 3_696) == [.energyReported])
        for k in 1...300 { #expect(d.observe(time: 3_700 + Double(k) / 30, focusEnd: nil, energyReport: 3_696).isEmpty) }
        // The reading becomes a prediction (nil), then the same report again: not again.
        #expect(d.observe(time: 3_720, focusEnd: nil, energyReport: nil).isEmpty)
        #expect(d.observe(time: 3_721, focusEnd: nil, energyReport: 3_696).isEmpty)
        // A report made after the frame's time (a clock behind) waits until its moment, then counts.
        #expect(d.observe(time: 4_000, focusEnd: nil, energyReport: 4_002).isEmpty)
        #expect(d.observe(time: 4_002.5, focusEnd: nil, energyReport: 4_002) == [.energyReported])
        // At the window's edge and past it.
        #expect(d.observe(time: 5_030, focusEnd: nil, energyReport: 5_000) == [.energyReported])
        #expect(d.observe(time: 6_030.5, focusEnd: nil, energyReport: 6_000).isEmpty)
        #expect(d.observe(time: 6_100, focusEnd: nil, energyReport: .infinity).isEmpty)
        // With a session's end in the same frame, both.
        #expect(Set(d.observe(time: 7_005, focusEnd: 7_000, energyReport: 7_001)) == [.focusEnded, .energyReported])
        // The default windows.
        #expect(FigureCueDetector().focusEndWindow == 10 && FigureCueDetector().energyReportWindow == 30)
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

    @Test("at a tick's own time the stage borrows its engine, between ticks it advances a copy: both draw what engineNow() draws")
    func borrowedEngineMatchesCopy() {
        let programs: [FigureActionStage.Program] = [.clip("step_forward"), .director, .triggers(PacksTests.standing), .posture(Self.breathing)]
        for program in programs {
            var stage = FigureActionStage(program: program, states: FigureStates.bundled, stripTolerance: 3, time: Self.t0)
            for k in 1...90 {
                // On the grid (the borrow), then 13 ms past it (a copy advanced).
                for t in [Self.t0 + Double(k) * FigureActionStage.tick, Self.t0 + Double(k) * FigureActionStage.tick + 0.013] {
                    stage.advance(to: t)
                    let p = stage.engineNow()
                    let at = FigureGround.point(along: stage.offset(of: p), slopeDegrees: p.slopeDegrees)
                    #expect(stage.pose() == p.pose().moved(x: at.x, y: at.y), "\(program) at \(t - Self.t0)")
                    #expect(stage.frame() == p.frame().moved(x: at.x, y: at.y), "\(program) at \(t - Self.t0)")
                    #expect(stage.groundDistance == stage.offset(of: p))
                }
            }
        }
    }

    @Test("the values unoptimized builds copy from frame to frame stay small inline (512 KB worker stacks on Apple platforms)")
    func smallInline() {
        // 8 November 2026: the player was 4,408 bytes and the stage 9,379; the player's largest members and the stage's director
        // are boxed (`CopyOnWriteBox`): 968 and 1,299 on 64-bit platforms.
        #expect(MemoryLayout<FigureActionPlayer>.size <= 1_280, "the player: \(MemoryLayout<FigureActionPlayer>.size) bytes")
        #expect(MemoryLayout<FigureActionStage>.size <= 1_600, "the stage: \(MemoryLayout<FigureActionStage>.size) bytes")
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
