import Foundation
import SceneEngine
import SceneRendering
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

    /// A scene's state: its posture, the band the rig's figure is drawn at (`SceneParameters.figureEnergyBand`) and
    /// `recovering`.
    public init(parameters: SceneParameters) {
        self.init(posture: parameters.posture, band: parameters.figureEnergyBand, recovering: parameters.recovering)
    }
}

/// What the drawn widget plays: a list of steps, each a pack and how long it runs. Today every play has one step, which runs for
/// the whole entry (`seconds` nil), and the widget plays only the first step; the list is there so a mix of packs can be written
/// down when one is wanted (docs/handoffs/drawn-ages.md, "Mixing packs", says what playing several steps in a row would take).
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

    /// A play of `steps`, in order; nil for no step.
    public init?(steps: [Step]) {
        guard !steps.isEmpty else { return nil }
        self.steps = steps
    }

    /// One pack for the whole entry: every play today.
    public init(_ pack: DrawnFigurePack) {
        self.steps = [Step(pack)]
    }

    /// The pack the widget plays: the first step's (several steps in a row are not played yet).
    public var pack: DrawnFigurePack { steps[0].pack }
}

/// Which pack each state plays (28 November 2026; Roger: the actions and ages are packs to combine freely, never a set fixed once
/// drawn; docs/handoffs/drawn-ages.md). **One table**: each state maps to an ordered list of actions, and the first one the day's
/// age has in the loops' table (`DrawnFigureLoops.ages`, usable) plays; when none has, today's choice plays (the child's drawings,
/// their sequences and loops, exactly as before). The lists already name the packs planned but not drawn (the action-packs
/// matrix, section 8: `tell`, `tiredSeat`, `recover`), so a pack drawn later plays by itself where its name is listed; to change
/// which pack a state plays, change its line. `byAge` overrides a state's list for one age.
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
        .seated: [.seat],
        .seatedTired: [.tiredSeat, .seat],
        .standing: [.stand],
        .standingTired: [.tell, .stand],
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

    /// The play for `state` at `age` from `table`: the first action of its list the table holds usable at that age; nil for
    /// today's choice.
    public static func play(_ state: DrawnFigurePlayState, age: FigureAgeLevel, table: DrawnFigureLoops?) -> DrawnFigurePlay? {
        guard let table else { return nil }
        for action in actions(state, age: age) {
            let pack = DrawnFigurePack(age, action)
            if table.clip(pack) != nil { return DrawnFigurePlay(pack) }
        }
        return nil
    }

    /// The play a drawn widget plays for a scene, or nil for today's choice: `chosen` (the beta builds' clip preview, whatever
    /// the day's age and state) where set and `table` holds it usable, else the scene's own state at `age` (nil: the child, as a
    /// day with no age, a sketched figure or no snapshot draws him).
    public static func play(
        parameters: SceneParameters, age: FigureAgeLevel?, chosen: DrawnFigurePack?, table: DrawnFigureLoops?
    ) -> DrawnFigurePlay? {
        guard let table else { return nil }
        if let chosen, table.clip(chosen) != nil { return DrawnFigurePlay(chosen) }
        return play(DrawnFigurePlayState(parameters: parameters), age: age ?? .child, table: table)
    }
}
