import Foundation

/// The director's table (`examples/character-parts-lab/clips/states.json`, format `longroad-states`; FORMAT.md, appendix
/// "State machine"): states (the walk, the stand, or a clip, whose loop holds), and transitions taken by a trigger or
/// automatically, with a crossfade, a wait for a foot plant or for the clip's end, and weights for seeded random choices.
/// `parseStates` in `lab/editor-states.js` is its JavaScript reader; this one checks the same and, as `FigureClip`, skips keys
/// it does not know.
///
/// The triggers are placeholders: when actions play in the app is Roger's decision (the figure-animation handoff, open
/// question 2), so nothing in a Release build fires them yet. The table is bundled beside the clips (`sync_clips.py`); DEBUG
/// builds run it with `-DVFigureDirector` (the handoff's backlog item 4).
public struct FigureStates: Sendable, Equatable {
    public static let format = "longroad-states"
    public static let version = 1

    /// What a state plays.
    public enum Locomotion: String, Sendable, CaseIterable {
        case walk, stand
    }

    public struct State: Sendable, Equatable {
        public var title: String?
        /// The walk or the stand; nil for a clip state.
        public var locomotion: Locomotion?
        /// The clip a clip state plays.
        public var clip: String?
        /// The state holds the clip's loop while it lasts (default: whether the clip has a loop).
        public var loop: Bool
    }

    public struct Transition: Sendable, Equatable {
        /// A state, or "*" (any state; needs a trigger).
        public var from: String
        public var to: String
        /// The trigger that takes it; nil: automatic.
        public var trigger: String?
        /// Automatic only: taken this many seconds after entering `from`.
        public var after: Double?
        /// Seconds the target clip fades in (default its `fadeIn`).
        public var crossfade: Double?
        /// While walking, start at the next foot plant.
        public var footPlant: Bool
        /// False: wait until the current state's clip has finished (a held loop: the end of its cycle).
        public var canInterrupt: Bool
        /// Above 0: several transitions eligible at once, one drawn by weight.
        public var weight: Double
    }

    public var title: String?
    public var note: String?
    /// Seeds the director's random choices.
    public var seed: UInt32
    public var initial: String
    /// Trigger names (their titles are for people).
    public var triggers: [String: String?]
    public var states: [String: State]
    /// The states in the file's order (the director looks up "the first stand state" and "a state that plays a clip" in it).
    public var stateOrder: [String]
    /// In the file's order: it breaks ties in routes and fixes the order of weighted draws.
    public var transitions: [Transition]

    /// Reads a states file, checked against `clips` (the clips its states play).
    public init(json data: Data, clips: FigureClipLibrary) throws {
        let parsed: ClipJSON
        do {
            parsed = try ClipJSON(data)
        } catch {
            throw FigureClip.FormatError(clip: "states", problems: ["\(error)"])
        }
        try self.init(parsing: parsed.tree, stateOrder: parsed.listing["states"], clips: clips)
    }

    /// Reads a states tree (`stateOrder`: the file's order of the states, which a tree does not keep; sorted without it).
    public init(parsing tree: FigureClip.Value, stateOrder listed: [String]? = nil, clips: FigureClipLibrary) throws {
        var problems: [String] = []
        func problem(_ s: String) { problems.append(s) }
        func isName(_ s: String) -> Bool {
            guard let first = s.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
            return s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
        }
        guard let o = tree.object else { throw FigureClip.FormatError(clip: "states", problems: ["not an object"]) }
        if o["format"]?.string != Self.format { problem("format must be \"\(Self.format)\"") }
        let version = o["version"]?.number ?? .nan
        if !(version >= 1 && version < 2) { problem("version must be \(Self.version)") }
        title = o["title"]?.string
        note = o["note"]?.string
        let seedValue = o["seed"].map { $0.number ?? .nan } ?? 1
        if !(seedValue >= 0 && seedValue == seedValue.rounded() && seedValue < 4_294_967_296) { problem("seed must be a whole number >= 0") }
        seed = seedValue.isFinite && seedValue >= 0 && seedValue < 4_294_967_296 ? UInt32(seedValue.rounded(.down)) : 1
        triggers = [:]
        for (name, t) in o["triggers"]?.object ?? [:] {
            if !isName(name) { problem("triggers: \"\(name)\" must be lower_snake_case") }
            triggers.updateValue(t.object?["title"]?.string, forKey: name)
        }
        let stateTrees = o["states"]?.object ?? [:]
        if stateTrees.isEmpty { problem("states: needs at least one state") }
        let listed = (listed ?? []).filter { stateTrees[$0] != nil }
        stateOrder = listed + stateTrees.keys.filter { !listed.contains($0) }.sorted()
        states = [:]
        for name in stateOrder {
            let s = stateTrees[name]?.object ?? [:]
            if !isName(name) { problem("states: \"\(name)\" must be lower_snake_case") }
            let clip = s["clip"]?.string, locoTree = s["locomotion"]
            if (s["clip"] == nil) == (locoTree == nil) { problem("states.\(name): needs either clip or locomotion") }
            var locomotion: Locomotion?
            if let locoTree {
                locomotion = locoTree.string.flatMap(Locomotion.init(rawValue:))
                if locomotion == nil { problem("states.\(name).locomotion must be walk or stand") }
            }
            if s["clip"] != nil && (clip == nil || clips[clip!] == nil) { problem("states.\(name).clip: no clip \"\(clip ?? "?")\"") }
            var loop = clip.flatMap { clips[$0]?.loop } != nil
            if let l = s["loop"] {
                if let b = l.bool { loop = b } else { problem("states.\(name).loop must be true or false") }
                if loop, let c = clip, let found = clips[c], found.loop == nil { problem("states.\(name).loop: clip \"\(c)\" has no loop") }
            }
            states[name] = State(title: s["title"]?.string, locomotion: locomotion, clip: clip, loop: loop)
        }
        initial = o["initial"]?.string ?? ""
        if states[initial] == nil { problem("initial: no state \"\(initial)\"") }
        transitions = []
        if let t = o["transitions"], t.array == nil { problem("transitions must be a list") }
        for (i, item) in (o["transitions"]?.array ?? []).enumerated() {
            let t = item.object ?? [:], at = "transitions[\(i)]"
            let from = t["from"]?.string ?? "", to = t["to"]?.string ?? ""
            if from != "*" && states[from] == nil { problem("\(at).from: no state \"\(from)\"") }
            if states[to] == nil { problem("\(at).to: no state \"\(to)\"") }
            let trigger = t["trigger"]?.string
            if t["trigger"] != nil && (trigger == nil || triggers[trigger!] == nil) { problem("\(at).trigger: no trigger \"\(trigger ?? "?")\"") }
            var after: Double?
            if let a = t["after"] {
                after = a.number
                if !(after.map { $0 >= 0 } ?? false) { problem("\(at).after must be seconds >= 0") }
                if t["trigger"] != nil { problem("\(at): after is for automatic transitions (no trigger)") }
            }
            if from == "*" && t["trigger"] == nil { problem("\(at): a transition from any state needs a trigger") }
            var crossfade: Double?
            if let c = t["crossfade"] {
                crossfade = c.number
                if !(crossfade.map { $0 >= 0 } ?? false) { problem("\(at).crossfade must be seconds >= 0") }
            }
            func flag(_ key: String, _ fallback: Bool) -> Bool {
                guard let v = t[key] else { return fallback }
                guard let b = v.bool else {
                    problem("\(at).\(key) must be true or false")
                    return fallback
                }
                return b
            }
            let weight = t["weight"].map { $0.number ?? .nan } ?? 1
            if !(weight > 0 && weight.isFinite) { problem("\(at).weight must be > 0") }
            transitions.append(Transition(from: from, to: to, trigger: trigger, after: after, crossfade: crossfade,
                                          footPlant: flag("footPlant", false), canInterrupt: flag("canInterrupt", true), weight: weight))
        }
        if !problems.isEmpty { throw FigureClip.FormatError(clip: "states", problems: problems) }
    }

    /// The shortest route of transitions from one state to another (breadth-first, in file order; the lab's `statesRoute`):
    /// transition indices, empty when already there, nil when there is none.
    public func route(from start: String, to goal: String) -> [Int]? {
        if start == goal { return [] }
        var previous: [String: (state: String, transition: Int)?] = [start: nil]
        var queue = [start]
        var head = 0
        while head < queue.count {
            let s = queue[head]
            head += 1
            for (k, t) in transitions.enumerated() where (t.from == s || t.from == "*") && previous[t.to] == nil {
                previous[t.to] = (s, k)
                if t.to == goal {
                    var route: [Int] = []
                    var x = goal
                    while let step = previous[x] ?? nil {
                        route.insert(step.transition, at: 0)
                        x = step.state
                    }
                    return route
                }
                queue.append(t.to)
            }
        }
        return nil
    }
}

/// Runs a `FigureStates` table on an action player (the lab's `createDirector` in `lab/editor-states.js`): triggers start
/// transitions, which wait for a foot plant or the current clip's end as the table says; automatic transitions follow the
/// clips; weighted choices draw from mulberry32 seeded with the table's seed. It drives the player only through its public
/// calls (`placeWalking`, `placeStanding`, `play`, `release`, `startWalking`, `stopWalking`, `seat`, `advance`) and adds nothing
/// to it. Deterministic: the same table, seed and calls give the same frames.
///
/// ```swift
/// var director = FigureDirector(states: try FigureStates(json: statesJSON, clips: .bundled), player: FigureActionPlayer())
/// director.start()
/// director.fire("sit")
/// let changes = director.advance(by: 1.0 / 30).changes
/// ```
public struct FigureDirector: Sendable {
    /// A change of state.
    public struct Change: Sendable, Equatable {
        /// The director's time (s since `start`).
        public var time: Double
        public var from: String?
        public var to: String
        /// "initial", a trigger's name, "auto", "chain" (the clip's own `next`) or "return" (back to the stand).
        public var how: String
    }

    /// A transition waiting to start, and what it waits for ("footPlant", "loopEnd", "end") or nil.
    public struct Pending: Sendable, Equatable {
        public var to: String
        public var trigger: String?
        public var waiting: String?
    }

    public let states: FigureStates
    public private(set) var player: FigureActionPlayer
    /// Where the figure starts (lab units along the level).
    public let startX: Double

    public private(set) var state: String?
    public private(set) var time = 0.0
    /// Seconds in the current state.
    public private(set) var inState = 0.0
    var random: Mulberry32
    var pendingTransition: (index: Int, plant: Bool, wrap: Bool)?
    var waiting: String?
    var entering: (to: String, wait: String)?
    var routeLegs: [Int]?
    public private(set) var target: String?
    var started = false
    var finished = false
    var queuedChanges: [Change] = []

    public init(states: FigureStates, player: FigureActionPlayer, x: Double = 0) {
        self.states = states
        self.player = player
        startX = x
        random = Mulberry32(seed: states.seed)
    }

    var clips: FigureClipLibrary { player.library }

    func clip(of name: String?) -> FigureClip? { name.flatMap { states.states[$0]?.clip }.flatMap { clips[$0] } }

    /// The playing instance of the state's clip (the last on its track with its name).
    func instance(of name: String?) -> FigureActionPlayer.Playing? {
        guard let c = clip(of: name) else { return nil }
        return player.playing.last { $0.track == c.track && $0.clip == c.name }
    }

    mutating func choose(_ list: [Int]) -> Int {
        if list.count < 2 { return list[0] }
        let total = list.reduce(0) { $0 + states.transitions[$1].weight }
        var r = random.next() * total
        for k in list {
            r -= states.transitions[k].weight
            if r < 0 { return k }
        }
        return list[list.count - 1]
    }

    mutating func enter(_ name: String, _ changes: inout [Change], how: String) {
        let from = state
        state = name
        inState = 0
        started = states.states[name]?.clip == nil
        finished = false
        changes.append(Change(time: time, from: from, to: name, how: how))
    }

    /// Places the figure (walking or standing at `x`, as the initial state says) and enters the initial state; a clip state
    /// starts standing and plays its clip. The change comes with the next `advance`.
    public mutating func start() {
        let s = states.states[states.initial]!
        if s.locomotion == .walk { player.placeWalking(at: startX) } else { player.placeStanding(at: startX) }
        var changes: [Change] = []
        enter(states.initial, &changes, how: "initial")
        queuedChanges = changes
        if let c = s.clip {
            player.play(clip: c)
            entering = (states.initial, "clip")
        }
    }

    /// Changes its player's blink profile (`FigureActionPlayer.setBlinkProfile(_:)`), the one player call the director does not
    /// make itself.
    public mutating func setBlinkProfile(_ profile: FigureActionPlayer.BlinkProfile) {
        player.setBlinkProfile(profile)
    }

    /// Fires a trigger: one of the transitions it takes from the current state (or from any state) becomes the pending one,
    /// drawn by weight when there are several. Returns the target state, or nil when the trigger does nothing here. A trigger
    /// fired by hand cancels a route.
    @discardableResult
    public mutating func fire(_ trigger: String) -> String? { fire(trigger, viaRoute: false) }

    mutating func fire(_ trigger: String, viaRoute: Bool) -> String? {
        if !viaRoute {
            routeLegs = nil
            target = nil
        }
        let list = states.transitions.indices.filter {
            let t = states.transitions[$0]
            return (t.from == state || t.from == "*") && t.trigger == trigger
        }
        guard !list.isEmpty else { return nil }
        let k = choose(list)
        pendingTransition = (k, false, false)
        return states.transitions[k].to
    }

    /// Travels to `goal` by the shortest route, firing each leg's trigger as the figure reaches the leg's start and waiting
    /// for automatic legs. Returns false when there is no route.
    @discardableResult
    public mutating func travel(to goal: String) -> Bool {
        guard let s = state, let r = states.route(from: s, to: goal) else { return false }
        routeLegs = r
        target = goal
        return true
    }

    /// The transition waiting to start, if any.
    public var pending: Pending? {
        pendingTransition.map { p in
            let t = states.transitions[p.index]
            return Pending(to: t.to, trigger: t.trigger, waiting: waiting)
        }
    }

    /// The states the route still goes through.
    public var route: [String]? { routeLegs.map { $0.map { states.transitions[$0].to } } }

    /// The triggers that do something from the current state.
    public var available: [String] {
        var out: [String] = []
        for t in states.transitions where (t.from == state || t.from == "*") {
            if let trigger = t.trigger, !out.contains(trigger) { out.append(trigger) }
        }
        return out
    }

    func stopsItself(_ name: String) -> Bool {
        guard let s = states.states[name] else { return false }
        return s.locomotion == .stand || (s.clip.flatMap { clips[$0] }?.entry == .stand)
    }

    var locomotion: FigureActionPlayer.Locomotion { player.locomotion }

    /// Takes transition `k` (the lab's `begin`).
    mutating func begin(_ k: Int, _ changes: inout [Change]) {
        let t = states.transitions[k]
        let current = state.flatMap { states.states[$0] }, currentClip = clip(of: state)
        let goal = states.states[t.to]!, goalClip = goal.clip.flatMap { clips[$0] }
        let held = currentClip != nil && (current?.loop ?? false)
        pendingTransition = nil
        let how = t.trigger ?? "auto"
        if let goalClip {
            if held, let c = currentClip, c.next == goalClip.name, c.track == goalClip.track {
                player.release(track: c.track)   // the player chains it itself
            } else if let c = currentClip, !held, c.next == goalClip.name, state != t.to, !finished {
                // The chain plays it at the clip's end.
            } else {
                if goalClip.usesSeat && current?.clip == nil { player.seat = nil }   // a new sit: the seat goes where the clip starts
                player.play(clip: goalClip.name, fade: t.crossfade ?? goalClip.fadeIn)
            }
            enter(t.to, &changes, how: how)
            entering = (t.to, "clip")
        } else if goal.locomotion == .walk {
            if held, let c = currentClip { player.release(track: c.track) }
            player.startWalking()
            enter(t.to, &changes, how: how)
            entering = locomotion == .walking ? nil : (t.to, "walking")
        } else {
            if held, let c = currentClip { player.release(track: c.track) }
            if locomotion == .walking || locomotion == .starting { player.stopWalking() }
            enter(t.to, &changes, how: how)
            entering = locomotion == .standing && !player.isBusy ? nil : (t.to, locomotion == .standing ? "clipEnd" : "stopped")
        }
    }

    /// What the pending transition still waits for, or nil (the lab's `ready`).
    func readiness(_ p: (index: Int, plant: Bool, wrap: Bool)) -> String? {
        let t = states.transitions[p.index]
        if t.footPlant && locomotion == .walking && !stopsItself(t.to) && !p.plant { return "footPlant" }
        if !t.canInterrupt && clip(of: state) != nil {
            if states.states[state!]!.loop {
                if !p.wrap { return "loopEnd" }
            } else if !finished {
                return "end"
            }
        }
        return nil
    }

    /// The automatic transitions due now (the lab's `autos`).
    func automatic(_ near: (FigureStates.Transition) -> Bool) -> [Int] {
        let list = states.transitions.indices.filter { states.transitions[$0].from == state && states.transitions[$0].trigger == nil }
        let timed = list.filter { states.transitions[$0].after.map { inState >= $0 } ?? false }
        if !timed.isEmpty {
            let first = timed.map { states.transitions[$0].after! }.min()!
            return timed.filter { states.transitions[$0].after == first }
        }
        let onEnd = list.filter { states.transitions[$0].after == nil }
        if onEnd.isEmpty || (state.flatMap { states.states[$0]?.loop } ?? false) { return [] }
        return onEnd.filter { near(states.transitions[$0]) }
    }

    /// Advances the director and its player by `dt` seconds (the lab's `update`): the route, the automatic transitions, the
    /// pending one when ready, then the player, whose events the director follows (clip starts and ends, chains, foot plants,
    /// loop wraps). Returns the player's events and the director's changes of state.
    @discardableResult
    public mutating func advance(by dt: Double) -> (events: [FigureActionPlayer.Event], changes: [Change]) {
        var changes = queuedChanges
        queuedChanges = []
        time += dt
        inState += dt
        // A route fires its next trigger when it is at that leg's start.
        if let legs = routeLegs, pendingTransition == nil, entering == nil {
            if state == target {
                routeLegs = nil
                target = nil
            } else if let first = legs.first, states.transitions[first].from == state || states.transitions[first].from == "*" {
                if states.transitions[first].trigger != nil {
                    routeLegs!.removeFirst()
                    pendingTransition = (first, false, false)
                }
            } else {
                let r = state.flatMap { s in target.flatMap { states.route(from: s, to: $0) } }
                routeLegs = r.flatMap { $0.isEmpty ? nil : $0 }
                if routeLegs == nil { target = nil }
            }
        }
        // Automatic transitions.
        if pendingTransition == nil && started {
            let c = clip(of: state), playing = instance(of: state), finishedNow = finished
            let near = { (t: FigureStates.Transition) -> Bool in
                guard let c else { return false }
                let goalClip = states.states[t.to]?.clip.flatMap { clips[$0] }
                if let goalClip, c.next == goalClip.name { return false }   // the player's own chain: followed below
                guard let goalClip else { return finishedNow }               // to the walk or the stand: when the clip has ended
                let lead = t.crossfade ?? goalClip.fadeIn
                return finishedNow || (playing.map { !$0.held && $0.time >= c.duration - lead - 1e-9 } ?? false)
            }
            var list = automatic(near)
            if let first = routeLegs?.first, states.transitions[first].trigger == nil, list.contains(first) {
                list = [first]
                routeLegs!.removeFirst()
            }
            if !list.isEmpty { pendingTransition = (choose(list), false, false) }
        }
        if let p = pendingTransition {
            waiting = readiness(p)
            if waiting == nil { begin(p.index, &changes) }
        }
        let events = player.advance(to: player.time + dt)
        // Follow the player: starts, ends, chains, plants, loop wraps.
        let current = clip(of: state)
        for e in events {
            if e.name == "footPlant" && pendingTransition != nil { pendingTransition!.plant = true }
            if e.name == "loopStart", let c = current, e.source == c.name, pendingTransition != nil { pendingTransition!.wrap = true }
            if e.name == "clipStart", let c = current, e.source == c.name {
                started = true
                if let entry = entering, entry.to == state { entering = nil }
            }
            if e.name == "clipEnd", let c = current, e.source == c.name { finished = true }
            if e.name == "clipStart", let c = current, e.source != c.name, c.next == e.source {
                finished = true
                // The chain went on: the automatic transition to the state that plays it.
                let k = states.transitions.indices.first {
                    let t = states.transitions[$0]
                    return t.from == state && t.trigger == nil && states.states[t.to]?.clip == e.source
                }
                let next = k.map { states.transitions[$0].to } ?? states.stateOrder.first { states.states[$0]?.clip == e.source }
                if let next {
                    if let k, routeLegs?.first == k { routeLegs!.removeFirst() }
                    enter(next, &changes, how: "chain")
                    started = true
                    entering = nil
                }
            }
            if e.name == "stopped", let entry = entering, entry.wait == "stopped" { entering = nil }
            if e.name == "walking", let entry = entering, entry.wait == "walking" { entering = nil }
        }
        if let entry = entering, entry.wait == "clipEnd", !player.isBusy { entering = nil }
        // A clip state that ended with nowhere to go returns to the stand.
        if let c = current, finished, pendingTransition == nil, !player.isBusy, state != nil, clip(of: state)?.name == c.name,
           let stand = states.stateOrder.first(where: { states.states[$0]?.locomotion == .stand }),
           !states.transitions.contains(where: { $0.from == state && $0.trigger == nil }) {
            enter(stand, &changes, how: "return")
        }
        return (events, changes)
    }
}
