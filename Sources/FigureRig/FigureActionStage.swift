import Foundation

/// One figure's actions on a scene's clock (the figure-animation handoff, backlog item 4, "Actions in the app"): an action
/// player (`FigureActionPlayer`), or a director over one (`FigureDirector`), run by a program, advanced to the scene's time,
/// its pose placed on the ground where the player's root is.
///
/// - **Programs.** `clip` plays one clip again and again, through its chain: a seated clip sits down first (`sit_down`, which
///   chains to the held `sit_idle`), a held loop is released after one turn (at least `minimumHold` seconds), the figure stands
///   up again, rests `rest` seconds and starts over from a fresh player (`reset`), so every turn is the same. `director` runs
///   a state table (`FigureStates`, the lab's `clips/states.json`) and fires the triggers of `tour` in turn after seeded waits;
///   the table's own `idle` trigger draws its clip by weight from the director's seeded generator. `triggers` runs a trigger
///   table (`FigureActionTriggers`): idle picks while the figure stands, and the clips of the cues it is given (`cue`).
///   `posture` plays a posture from the postures manifest (`FigurePostures.Clips`): its `enter` clip, then its `hold` loop,
///   held for as long as the posture lasts; `leave()` releases the hold and plays its `exit` clip, and `hasLeft` says when the
///   figure stands again, for the next posture to take over. With a trigger table (the product's standing figure since
///   4 November 2026; its standing, reading and resting figures since 9 November 2026, `FigurePostureTriggers.recommended`) the
///   posture also plays the table: while the figure idles in its hold (the hold alone, nothing else playing or waiting), an idle
///   pick after each seeded wait (the first, and the first after the figure was away, after the table's `firstWait`) and the
///   clip of each cue it accepts (`accepts(_:)`), over the hold, which takes over again when the pick ends; a pick of the hold
///   itself only keeps it going. Nothing is picked or cued
///   once `leave()` is asked, and a pick still playing then is cut (faded out over its own fade), so it does not keep the next
///   posture waiting. A posture whose hold is a standing loop plays with the layered idle at `standingIdle`, the breath at
///   `standingBreath` and a light breeze at `standingBreeze` (10 November 2026), so it is never still between its picks.
/// - **Time.** Decisions (play, release, fire) are taken on a grid of `tick` seconds from `startTime`, and the player or the
///   director is advanced to each grid time; `pose()` advances a copy from the last grid time to the time asked for. So the
///   same program, seed and times give the same poses, and the pose at a time does not depend on how often frames were asked
///   for: a still taken with `freezeAt` is the same on every run. A gap of more than `FigureActionPlayer.maxCatchUp` (the app
///   was away) is skipped as the player skips it.
/// - **Ground.** The pose is in figure space with its origin on the ground under the root, and the root moves (a step, the
///   seat behind the figure). While the figure stands, `groundDistance` follows it, so `pose()` is placed where the root is from
///   the stage's origin and planted feet stay on the scene's ground. While it walks, stops on a foot plant or starts with a step,
///   it walks in place, as the walk does on Home (the walk's feet slide; how the figure travels is open question 3): counted as
///   travel, the brake from the walk's speed alone would carry it about 215 PSD px. Meanwhile the offset eases back to the
///   origin at `recentreSpeed`, so the figure never drifts out of its picture.
///
/// Pure and deterministic, on Foundation: SceneRendering's `RigPoseSource` holds one per figure that plays actions.
public struct FigureActionStage: Sendable {
    /// What the stage plays.
    public enum Program: Sendable, Hashable {
        /// One clip, again and again, through its chain (a DEBUG preview).
        case clip(String)
        /// A state table on a director, touring its triggers (a DEBUG preview).
        case director
        /// A trigger table: idle picks while standing, clips on cues.
        case triggers(FigureActionTriggers)
        /// A posture's clips (the postures manifest): enter, then hold until `leave()`, then exit; with a trigger table, its idle
        /// picks and cues over the hold while the figure idles in it.
        case posture(FigurePostures.Clips, triggers: FigureActionTriggers? = nil)
    }

    /// The grid of decisions (s).
    public static let tick = 1.0 / 30
    /// The rest between two turns of a clip program (s).
    public static let rest = 1.5
    /// How long a held loop is held at least before it is released (s); a longer loop is held for one turn.
    public static let minimumHold = 2.5
    /// How long a seated clip's figure sits (`sit_idle`) before the clip plays (s).
    public static let sitBeforeClip = 1.5
    /// The director program's triggers, in turn: the walk stops, two idle picks, sit, rise, an idle pick, walk on.
    public static let tour = ["stop", "idle", "idle", "sit", "rise", "idle", "go"]
    /// The waits before each of the tour's triggers (s), drawn uniformly, seeded.
    public static let tourWait: (Double, Double) = (4, 8)
    /// A tour trigger that the table cannot take for this long (s) is skipped.
    public static let tourPatience = 20.0
    /// How fast the ground offset eases back to the origin while the figure walks in place (PSD px a second).
    public static let recentreSpeed = 60.0
    /// The layered idle's amplitude (`FigureActionPlayer.Options.idle`) for a posture whose hold is a standing loop: the smooth
    /// player review's recommendation (`idle: 1`, docs/research/2026-11-01-smooth-core-changes.md, item 3), which Roger took on
    /// 4 November 2026 ("全面开干"). A seated hold and the other programs play without it (0).
    public static let standingIdle = 1.0
    /// The breath's depth (`FigureActionPlayer.Options.breath`) for a posture whose hold is a standing loop (Roger, 9 November
    /// 2026, on TestFlight 1594.2: "不够在手机里活动度"): twice the lab's, so the shoulders and the hanging arms rise and fall
    /// about 1.5 pt on Home with each breath (about 4 s) where they moved under 1 pt. A seated hold and the other programs: 1.
    public static let standingBreath = 2.0
    /// A light breeze (`FigureActionPlayer.Options.breeze`) over a posture whose hold is a standing loop, from the same day: the
    /// scarf's tail leans back and waves slowly and the hair's tips lift in a gust that comes and goes over seconds, so Home's
    /// figure is never still between its picks. A seated hold and the other programs: none (0).
    public static let standingBreeze = 1.0
    /// The clip that sits the figure down before a seated clip, and the seated loop it chains to.
    public static let sitDown = "sit_down"
    public static let sitIdle = "sit_idle"

    public let program: Program
    /// Seconds after `startTime` at which the stage stops moving (a still for screenshots), or nil.
    public let freezeAt: Double?
    public let startTime: Double
    /// The latest time asked for.
    public private(set) var time: Double

    /// The clip, triggers and posture programs' player; the director program's player is the director's.
    var player: FigureActionPlayer
    /// The director program's director. Boxed (`CopyOnWriteBox`): the other programs' stages (the product's posture among them)
    /// do not carry room for a second player inline.
    @CopyOnWriteBox var director: FigureDirector? = nil
    /// Ticks taken since `startTime` (tick 0 is `startTime` itself).
    var ticks = 0
    /// PSD px along the level from the stage's origin to the root at the last tick.
    var ground = 0.0
    /// The engine's `distance` at the last tick.
    var lastDistance = 0.0
    /// When each held clip was first seen held (grid time).
    var heldSince: [String: Double] = [:]
    // The clip program.
    var turns = 0
    var restingSince: Double?
    var seatedClipPlayed = false
    // The director program.
    var tourIndex = 0
    var tourDue = 0.0
    var tourWaiting = 0.0
    var tourRandom: Mulberry32
    // The triggers program.
    var idle: FigureIdleSchedule?
    var cues: [FigureActionTriggers.Cue] = []
    /// No idle pick and no cue's clip at a tick up to this time (`quiet(until:)`).
    var quietUntil = -Double.infinity
    // The posture program.
    var postureStarted = false
    /// `leave()` was asked (taken at the next tick) and, once taken, done.
    public private(set) var isLeaving = false
    var left = false

    /// A stage starting at `time`: standing for the clip and triggers programs, as the table's initial state says for the
    /// director (`states`, required for it; without it the director program stands still). `seed` drives the player's blinks
    /// and breaths, the tour's waits and the idle picks; the director draws from its table's own seed.
    public init(
        program: Program, parameters: WalkParameters = WalkParameters(), clips: FigureClipLibrary = .bundled, states: FigureStates? = nil,
        seed: UInt32 = 1, stripTolerance: Double = FigureRig.defaultStripTolerance, time: Double = 0, freezeAt: Double? = nil,
        body: FigureBody = .reference
    ) {
        self.program = program
        self.freezeAt = freezeAt.map { max(0, $0) }
        startTime = time
        self.time = time
        tourRandom = Mulberry32(seed: seed ^ 0x9E37_79B9)
        var options = FigureActionPlayer.Options()
        if case .posture(let posture, _) = program, let hold = clips[posture.hold], hold.entryPosture != .seated {
            options.idle = Self.standingIdle
            options.breath = Self.standingBreath
            options.breeze = Self.standingBreeze
        }
        player = FigureActionPlayer(parameters: parameters, clips: clips, seed: seed, options: options, stripTolerance: stripTolerance,
                                    time: time, body: body)
        switch program {
        case .director:
            if let states {
                var d = FigureDirector(states: states, player: player)
                d.start()
                director = d
            }
            tourDue = time + tourRandom.uniform(Self.tourWait)
        case .triggers(let table), .posture(_, triggers: let table?):
            idle = FigureIdleSchedule(triggers: table, seed: seed, time: time)
        case .clip, .posture:
            break
        }
        lastDistance = engine.distance
        decide(at: time)
    }

    /// The player that makes the pose (the director's for the director program), borrowed in place: reading it copies no player.
    public var engine: FigureActionPlayer {
        _read {
            if director != nil { yield director!.player } else { yield player }
        }
    }

    /// The director, for the director program.
    public var directorState: String? { director?.state }

    /// Moves the stage to `time` (s): ticks up to it, each advancing the engine and taking the program's decisions. An earlier
    /// time is ignored, and so is one the tick count cannot hold; past `freezeAt` the stage stands still.
    public mutating func advance(to time: Double) {
        guard time.isFinite else { return }
        var t = time
        if let freezeAt { t = min(t, startTime + freezeAt) }
        let grid = ((t - startTime) / Self.tick + 1e-9).rounded(.down)
        guard t > self.time, grid < FigureActionPlayer.maxSteps else { return }
        self.time = t
        let last = Int(grid)
        let catchUp = Int((FigureActionPlayer.maxCatchUp / Self.tick).rounded())
        if last - ticks > catchUp {
            ticks = last - catchUp
            // The figure was away (the app in the background, the picture out of sight): the next idle pick waits from the return
            // itself (the grid time asked for, not the start of the gap's last two seconds that are still played), not a wait that
            // ran out while nothing was drawn, and it is a first wait (`FigureActionTriggers.firstWait`), so the figure soon does
            // something when Home is seen again.
            idle?.refresh()
            if idle?.due != nil { idle?.rearm(at: startTime + Double(last) * Self.tick) }
        }
        while ticks < last {
            ticks += 1
            let g = startTime + Double(ticks) * Self.tick
            step(to: g)
            track()
            decide(at: g)
        }
    }

    /// The posture program: ends the posture at the next tick (its hold released, its exit played).
    public mutating func leave() {
        isLeaving = true
    }

    /// The posture program: whether the posture has been left and the figure stands again, every clip done.
    public var hasLeft: Bool { left && !engine.isBusy && engine.locomotion == .standing }

    /// Gives the triggers program, or a posture with a trigger table, a cue; it plays the cue's clip at the next tick (a posture
    /// only a cue it `accepts`).
    public mutating func cue(_ cue: FigureActionTriggers.Cue) {
        cues.append(cue)
    }

    /// Keeps the posture's trigger table quiet up to `time`: no idle pick starts and a cue waits (`RigPoseSource` calls it while a
    /// posture change's blend draws this stage, so nothing is picked during a change). The idle wait starts again after it.
    public mutating func quiet(until time: Double) {
        if time.isFinite { quietUntil = max(quietUntil, time) }
    }

    /// Whether the stage plays `cue` now: the triggers program every cue; a posture with a trigger table, until it is left, the
    /// cues that fit its hold: `focusEnded` (a stretch, from the stand) on a standing hold, `longSeated` on a seated one. The
    /// other programs play none.
    public func accepts(_ cue: FigureActionTriggers.Cue) -> Bool {
        switch program {
        case .triggers:
            return true
        case .posture(let clips, let triggers?):
            guard !isLeaving, triggers.cues[cue] != nil else { return false }
            let seated: Bool = engine.library[clips.hold]?.entryPosture == .seated
            switch cue {
            case .focusEnded: return !seated
            case .longSeated: return seated
            }
        case .clip, .director, .posture:
            return false
        }
    }

    /// Where the pose is placed from the stage's origin (PSD px along the level) at the latest time.
    public var groundDistance: Double {
        withEngineNow { (p: FigureActionPlayer) -> Double in offset(of: p) }
    }

    /// The figure at the latest time, placed on the ground where its root is (figure space with the stage's origin on the
    /// scene's ground point), in the first PSD's 20 parts with their attachments; a hidden part keeps its strips and says so
    /// (`PartPose.isHidden`).
    public func pose() -> FigurePose {
        withEngineNow { (p: FigureActionPlayer) -> FigurePose in
            let at: (x: Double, y: Double) = FigureGround.point(along: offset(of: p), slopeDegrees: p.slopeDegrees)
            return p.pose().moved(x: at.x, y: at.y)
        }
    }

    /// `pose()` cut at another strip tolerance (PSD px), for `FigureStripBudget`.
    public func pose(stripTolerance: Double) -> FigurePose {
        withEngineNow { (p: FigureActionPlayer) -> FigurePose in
            let at: (x: Double, y: Double) = FigureGround.point(along: offset(of: p), slopeDegrees: p.slopeDegrees)
            let tolerance: Double = max(0.25, stripTolerance)
            let layout: StripLayout = tolerance == p.stripTolerance ? p.layout : StripLayout(tolerance: tolerance, hairBends: true, body: p.body)
            return p.pose(layout: layout).moved(x: at.x, y: at.y)
        }
    }

    // MARK: - Engine

    /// The engine at the latest time: a copy advanced from the last tick (its `joints()` are in figure space, origin under the
    /// root; add `groundDistance` along the ground for the scene's).
    public func engineNow() -> FigureActionPlayer {
        var p = engine
        p.advance(to: time)
        return p
    }

    /// `body` on the engine at the latest time, as `engineNow()` gives it: the engine itself, borrowed, when it is there already
    /// (a frame at a tick's own time, the strip budget's decisions on its grid; advancing would change nothing), else one copy
    /// advanced from the last tick. The poses, frames and tilings at the latest time all go through it, so none copies the
    /// player more than once.
    func withEngineNow<R>(_ body: (FigureActionPlayer) -> R) -> R {
        guard time > engine.time else { return body(engine) }
        var p: FigureActionPlayer = engine
        p.advance(to: time)
        return body(p)
    }

    func offset(of p: FigureActionPlayer) -> Double {
        p.locomotion == .standing ? ground + p.distance - lastDistance : ground
    }

    mutating func step(to g: Double) {
        if director != nil {
            director!.advance(by: g - director!.player.time)
        } else {
            player.advance(to: g)
        }
    }

    /// Follows the root at a tick: standing, a step moves the figure on the ground; the walk (with its stop and its start)
    /// walks in place and eases back to the origin.
    mutating func track() {
        let d: Double = engine.distance
        if engine.locomotion != .standing {
            let ease = Self.recentreSpeed * Self.tick
            ground = abs(ground) <= ease ? 0 : ground - (ground > 0 ? ease : -ease)
        } else {
            ground += d - lastDistance
        }
        lastDistance = d
    }

    // MARK: - Programs

    mutating func decide(at g: Double) {
        switch program {
        case .clip(let name): decideClip(name, at: g)
        case .director: decideDirector(at: g)
        case .triggers(let table): decideTriggers(table, at: g)
        case .posture(let clips, let triggers): decidePosture(clips, triggers: triggers, at: g)
        }
    }

    /// The posture program's decision at a tick: the enter clip (or the hold) first; the hold whenever the figure stands idle
    /// before the posture is left; with a trigger table, its cues and idle picks over the hold (`decidePicks`); on leaving, a
    /// pick still playing cut, the hold released and the exit played unless the hold's own chain plays it.
    mutating func decidePosture(_ clips: FigurePostures.Clips, triggers: FigureActionTriggers?, at g: Double) {
        if !postureStarted {
            postureStarted = true
            player.play(clip: clips.enter ?? clips.hold)
            return
        }
        if isLeaving {
            guard !left else { return }
            left = true
            idle?.disarm()
            cues = []
            if let triggers {
                // The table's clips still playing (not the hold) fade out now over their own fades, so a pick or a cue's clip
                // does not hold the figure in the posture after it was left.
                let picked: Set<String> = Set(triggers.clips).subtracting([clips.hold])
                for track in FigureClip.Track.allCases where player.playing.contains(where: { $0.track == track && picked.contains($0.clip) }) {
                    player.cut(track: track)
                }
            }
            let playing = player.playing
            for track in FigureClip.Track.allCases where playing.last(where: { $0.track == track })?.held == true {
                player.release(track: track)
            }
            if let exit = clips.exit, player.library[clips.hold]?.next != exit { player.play(clip: exit) }
            return
        }
        if let triggers { decidePicks(clips, triggers, at: g) }
        if !player.isBusy && player.locomotion == .standing { player.play(clip: clips.hold) }
    }

    /// Whether the figure idles in its posture's hold: the hold alone on the tracks, held, nothing waiting, the legs standing.
    func idles(holding hold: String) -> Bool {
        let playing = player.playing
        return player.queue.isEmpty && player.locomotion == .standing && playing.count == 1 && playing[0].clip == hold && playing[0].held
    }

    /// A posture's trigger table at a tick: each cue it accepts plays its clip (over whatever plays: a session's end is not kept
    /// waiting); while the figure idles in the hold, the idle schedule waits and picks (a pick of the hold itself, or of a clip
    /// the library lacks, only starts the next wait); while anything else plays, the schedule waits for the hold again.
    mutating func decidePicks(_ clips: FigurePostures.Clips, _ table: FigureActionTriggers, at g: Double) {
        guard g > quietUntil else {
            idle?.disarm()
            return
        }
        while !cues.isEmpty {
            let cue = cues.removeFirst()
            if accepts(cue), let clip = table.cues[cue], player.play(clip: clip) {
                // A cue's clip counts as the figure's first action: the next pick waits an idle wait.
                idle?.disarm()
                idle?.isFresh = false
            }
        }
        guard var schedule = idle else { return }
        defer { idle = schedule }
        guard idles(holding: clips.hold) else {
            schedule.disarm()
            return
        }
        guard schedule.due != nil else {
            schedule.rearm(at: g)
            return
        }
        guard let pick = schedule.pick(at: g) else { return }
        if pick == clips.hold || !player.play(clip: pick) { schedule.rearm(at: g) }
    }

    /// The held loops on top of their tracks (`release` ends the top's hold), with how long each has been held; forgets the
    /// others.
    mutating func heldLoops(at g: Double) -> [(playing: FigureActionPlayer.Playing, seconds: Double)] {
        let playing = engine.playing
        let tops = FigureClip.Track.allCases.compactMap { track in playing.last { $0.track == track } }
        let held = tops.filter(\.held)
        heldSince = heldSince.filter { name, _ in held.contains { $0.clip == name } }
        return held.map { p in
            let since = heldSince[p.clip] ?? g
            heldSince[p.clip] = since
            return (p, g - since)
        }
    }

    /// How long a held clip is held: one turn of its loop, at least `minimumHold`.
    func holdSeconds(_ name: String) -> Double {
        guard let loop = engine.library[name]?.loop else { return Self.minimumHold }
        return max(Self.minimumHold, loop.end - loop.start)
    }

    /// Whether `clip` is played from the seat (its entry posture), so the figure sits down first.
    static func isSeated(_ clip: FigureClip) -> Bool {
        clip.entryPosture == .seated
    }

    mutating func decideClip(_ name: String, at g: Double) {
        guard let clip = player.library[name] else { return }
        let seatChain = [Self.sitDown, Self.sitIdle, "stand_up"].contains(name)
        let opener: String? = seatChain || Self.isSeated(clip) ? Self.sitDown : nil
        if let since = restingSince {
            guard !player.isBusy, player.locomotion == .standing, g - since >= (turns == 0 ? 0 : Self.rest) else { return }
            if turns > 0 {
                player.reset()
                heldSince = [:]
                ground = 0
                lastDistance = player.distance
            }
            restingSince = nil
            turns += 1
            seatedClipPlayed = seatChain || opener == nil
            player.play(clip: opener ?? name)
            return
        }
        if turns == 0 {
            restingSince = g
            decideClip(name, at: g)
            return
        }
        for (playing, seconds) in heldLoops(at: g) {
            if playing.clip == Self.sitIdle && !seatedClipPlayed {
                guard seconds >= Self.sitBeforeClip else { continue }
                player.play(clip: name)
                seatedClipPlayed = true
                heldSince[playing.clip] = nil
            } else if seconds >= holdSeconds(playing.clip) {
                player.release(track: playing.track)
                heldSince[playing.clip] = nil
            }
        }
        if !player.isBusy && player.locomotion == .standing { restingSince = g }
    }

    mutating func decideDirector(at g: Double) {
        // In place (no copy of the director and its player out of the stage and back).
        guard director != nil, director!.pending == nil, g >= tourDue else { return }
        let trigger = Self.tour[tourIndex % Self.tour.count]
        if director!.available.contains(trigger) {
            director!.fire(trigger)
        } else {
            tourWaiting += Self.tick
            guard tourWaiting >= Self.tourPatience else { return }
        }
        tourIndex += 1
        tourWaiting = 0
        tourDue = g + tourRandom.uniform(Self.tourWait)
    }

    mutating func decideTriggers(_ table: FigureActionTriggers, at g: Double) {
        while !cues.isEmpty {
            let cue = cues.removeFirst()
            if let clip = table.cues[cue], player.play(clip: clip) { idle?.disarm() }
        }
        for (playing, seconds) in heldLoops(at: g) where seconds >= holdSeconds(playing.clip) {
            player.release(track: playing.track)
            heldSince[playing.clip] = nil
        }
        guard var schedule = idle else { return }
        defer { idle = schedule }
        guard !player.isBusy, player.locomotion == .standing else {
            schedule.disarm()
            return
        }
        guard schedule.due != nil else {
            schedule.rearm(at: g)
            return
        }
        if let clip = schedule.pick(at: g) { player.play(clip: clip) }
    }
}

extension FigureActionPlayer {
    /// `pose()` cut by another strip layout (another tolerance), for `FigureActionStage.pose(stripTolerance:)`: the same parts,
    /// attachments and draw order (`ActionStageTests` checks that the two agree on the player's own layout).
    func pose(layout: StripLayout) -> FigurePose {
        Self.pose(interpolated(), flex: parameters.flex, layout: layout, skeleton: skeleton)
    }
}
