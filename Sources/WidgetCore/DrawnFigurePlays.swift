import Foundation
import SceneEngine
import VitalsCore

/// A state the drawn figure's choice tells apart (28 November 2026): the ones the child's drawings already distinguish
/// (`DrawnFigureDrawing.drawing(posture:band:recovering:)`): seated (resting or reading; recovering or not), standing, walking or
/// running, each fine or tired (the low and drained bands), and recovering on foot.
public enum DrawnFigurePlayState: String, Sendable, CaseIterable, Hashable {
    case seated
    case seatedTired
    case standing
    case standingTired
    case walking
    case walkingTired
    case running
    case runningTired
    /// Standing, walking or running after a workout (`SceneParameters.recovering`); a recovering seat is `seated`.
    case recovering

    public init(posture: Posture, band: SpiritBand, recovering: Bool) {
        let tired: Bool = band == .low || band == .drained
        switch posture {
        case .resting, .reading:
            self = tired ? .seatedTired : .seated
        case .standing:
            self = recovering ? .recovering : (tired ? .standingTired : .standing)
        case .walking:
            self = recovering ? .recovering : (tired ? .walkingTired : .walking)
        case .running:
            self = recovering ? .recovering : (tired ? .runningTired : .running)
        }
    }
}

/// What the drawn widget plays: a list of steps, each a pack and how long it runs. Today every play has one step, which runs for
/// the whole entry (`seconds` nil), and the widget plays only the first step; the list is there so a mix of packs can be written
/// down when one is wanted (docs/handoffs/drawn-ages.md, "Mixing packs", says what playing several steps in a row would take).
/// Since 2 December 2026 the mix the widget plays is baked: a cycle (`isCycle`, `DrawnFigureCycle`), a period that rests and
/// acts, one step for the whole entry.
public struct DrawnFigurePlay: Sendable, Equatable {
    public struct Step: Sendable, Equatable {
        public let pack: DrawnFigurePack
        /// How long the step runs (seconds); nil for the whole entry.
        public let seconds: Int?

        public init(_ pack: DrawnFigurePack, seconds: Int? = nil) {
            self.pack = pack
            self.seconds = seconds
        }
    }

    public let steps: [Step]
    /// The pack names a cycle of the table's `cycles` (`DrawnFigureLoops.cycle(_:)`), not a clip of its `ages`.
    public let isCycle: Bool

    /// A play of `steps`, in order; nil for no step.
    public init?(steps: [Step]) {
        guard !steps.isEmpty else { return nil }
        self.steps = steps
        self.isCycle = false
    }

    /// One pack for the whole entry: every play but a cycle.
    public init(_ pack: DrawnFigurePack) {
        self.steps = [Step(pack)]
        self.isCycle = false
    }

    /// One cycle for the whole entry (2 December 2026): a period that rests and acts, baked as one.
    public init(cycle pack: DrawnFigurePack) {
        self.steps = [Step(pack)]
        self.isCycle = true
    }

    /// The pack the widget plays: the first step's (several steps in a row are not played yet).
    public var pack: DrawnFigurePack { steps[0].pack }
}

/// Which pack each state plays (28 November 2026; Roger: the actions and ages are packs to combine freely, never a set fixed once
/// drawn; docs/handoffs/drawn-ages.md). **One table**: each state maps to an ordered list of actions, and the first one the day's
/// age has in the loops' table (a cycle of `DrawnFigureLoops.cycles` or a pack of its `ages`, usable) plays; when none has,
/// today's choice plays (the child's drawings, their sequences and loops, exactly as before). The lists already name the packs
/// planned but not drawn (the action-packs matrix, section 8: `tell`, `tiredSeat`, `recover`), so a pack drawn later plays by
/// itself where its name is listed; to change which pack a state plays, change its line. `byAge` overrides a state's list for
/// one age.
///
/// **Which states play a cycle** (2 December 2026; Roger: the idle states look stiff, a loop of a second or two for hours): the
/// idle ones, seated and standing and their tired forms, list their cycles first (`idleSeat`, `idleStand`, `idleTiredSeat`,
/// `idleTiredStand`). A tired state tries its tired cycle, then its tired pack, then the fine cycle, then the fine pack: a tired
/// figure shows its tiredness before it shows the fine cycle's actions. A fine state never falls back on a tired cycle: a yawn
/// says tired, and a fine day shows no tiredness (Roger's action pruning of 14 November 2026: no action out of nowhere). The test
/// cycle of that day is the child's `idleTiredSeat` (his seat held and his seated yawn now and then; since the evening of
/// 2 December 2026 composed from the moves table, tools/drawn-moves/moves.json, twice in every half minute): the tired seated child
/// plays it, the fine seated child his seated loop as before, and every other age and state plays as before.
///
/// With the eight packs planned for the hand-over (the child's run, the grown-up's walk, stand, seat and run, the older man's
/// walk, stand and seat) this is the mapping agreed on 28 November 2026, to be confirmed with Roger on the phone: seated the seat;
/// standing the stand; walking the walk; running the run, else (the older man) the walk; recovering on foot the stand; tired as
/// fine; the child his own drawings everywhere but the fine run. Seven of them are installed on 28 November 2026; the older man's
/// walk is still being drawn, so until it joins the table his walking and running days play the child's drawings (today's
/// choice), and it plays by itself once baked.
public enum DrawnFigurePlays {

    /// Each state's actions, first choice first.
    public static let table: [DrawnFigurePlayState: [DrawnFigureAction]] = [
        .seated: [.idleSeat, .seat],
        .seatedTired: [.idleTiredSeat, .tiredSeat, .idleSeat, .seat],
        .standing: [.idleStand, .stand],
        .standingTired: [.idleTiredStand, .tell, .idleStand, .stand],
        .walking: [.walk],
        .walkingTired: [.tell, .walk],
        .running: [.run, .walk],
        .runningTired: [.run, .walk],
        .recovering: [.recover, .tell, .stand],
    ]

    /// A state's list for one age, where it differs from `table`. The tired child who runs keeps his yawn (his drawings, not a
    /// pack), as before the packs.
    public static let byAge: [FigureAgeLevel: [DrawnFigurePlayState: [DrawnFigureAction]]] = [
        .child: [.runningTired: []],
    ]

    /// The actions `state` tries at `age`, first choice first.
    public static func actions(_ state: DrawnFigurePlayState, age: FigureAgeLevel) -> [DrawnFigureAction] {
        byAge[age]?[state] ?? table[state] ?? []
    }

    /// The play for `state` at `age` from `table`: the first action of its list the table holds usable at that age, as a cycle
    /// or a pack; nil for today's choice.
    public static func play(_ state: DrawnFigurePlayState, age: FigureAgeLevel, table: DrawnFigureLoops?) -> DrawnFigurePlay? {
        guard let table else { return nil }
        for action in actions(state, age: age) {
            if let play = play(DrawnFigurePack(age, action), table: table) { return play }
        }
        return nil
    }

    /// The play `pack` names in `table`: its cycle where the table holds one usable, else its pack's clip; nil for neither.
    public static func play(_ pack: DrawnFigurePack, table: DrawnFigureLoops) -> DrawnFigurePlay? {
        if table.cycle(pack) != nil { return DrawnFigurePlay(cycle: pack) }
        if table.clip(pack) != nil { return DrawnFigurePlay(pack) }
        return nil
    }

    /// The play a drawn widget plays in `state`, or nil for today's choice: `chosen` (the beta builds' clip preview, whatever
    /// the day's age and state) where set and `table` holds it usable, else `state` at `age` (nil: the child, as a day with no
    /// age, a sketched figure or no snapshot draws him). The scene's version, `play(parameters:age:chosen:table:)`, reads the
    /// state from a scene (DrawnFigurePrototype+Scene.swift).
    public static func play(
        _ state: DrawnFigurePlayState, age: FigureAgeLevel?, chosen: DrawnFigurePack?, table: DrawnFigureLoops?
    ) -> DrawnFigurePlay? {
        guard let table else { return nil }
        if let chosen, let picked = play(chosen, table: table) { return picked }
        return play(state, age: age ?? .child, table: table)
    }
}
