import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// What the Home Screen widget plays, for every state a day can have, with the clips it ships (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.8.3; Roger, 24 December 2026: "就走一下然后就不动了"). Two claims: in a
/// daytime state nothing holds, he walks without a stop (or runs with the person); and the states in which he does not are the ones
/// listed here, each with its reason. A new posture, a pack drawn later or a changed table has to be entered here by hand.
@Suite("What the Home Screen widget plays, for every state of a day")
struct DrawnFigurePlaysTests {

    /// A state of the day as the picture carries it: what the person is seen doing, whether he is drawn tired, whether a focus session
    /// runs, whether the body still recovers from a workout.
    private struct Moment: Hashable, CustomStringConvertible {
        let posture: Posture
        let tired: Bool
        let session: Bool
        let recovering: Bool

        var description: String {
            "\(posture)" + (tired ? ", tired" : "") + (session ? ", in a session" : "") + (recovering ? ", after a workout" : "")
        }

        static let all: [Moment] = Posture.allCases.flatMap { posture in
            [false, true].flatMap { tired in
                [false, true].flatMap { session in
                    [false, true].map { Moment(posture: posture, tired: tired, session: session, recovering: $0) }
                }
            }
        }
    }

    /// The clips of a child's, a grown-up's and an old man's day, by their names in `drawn-loops.json`.
    private struct Clips: Equatable {
        let child: String
        let middle: String
        let old: String

        func of(_ age: FigureAgeLevel) -> String {
            switch age {
            case .child: child
            case .middle: middle
            case .old: old
            }
        }

        static let walking = Clips(child: "walk", middle: "middle.walk", old: "old.walk")
        static let running = Clips(child: "child.run", middle: "middle.run", old: "old.walk")
        static let seat = Clips(child: "seated", middle: "middle.seat", old: "old.seat")
        static let tiredSeat = Clips(child: "child.idleTiredSeat", middle: "middle.seat", old: "old.seat")
        static let stand = Clips(child: "walkStopStretch", middle: "middle.stand", old: "old.stand")
        static let tiredStand = Clips(child: "tiredYawn", middle: "middle.stand", old: "old.stand")
        static let afterAWorkout = Clips(child: "knees", middle: "middle.stand", old: "old.stand")
        /// Tired and on the way: the child stops and yawns, the other two have no tired walk and keep walking.
        static let tiredWalk = Clips(child: "tiredYawn", middle: "middle.walk", old: "old.walk")
        static let tiredRun = Clips(child: "tiredYawn", middle: "middle.run", old: "old.walk")
    }

    /// Why he does not simply walk, and what he does then; nil: nothing holds him.
    private static func held(_ moment: Moment) -> Clips? {
        switch (moment.posture, moment.tired, moment.recovering) {
        // He rests: a Very low morning, right after a workout, from half an hour before bed (`PostureMapper`).
        case (.resting, false, _): .seat
        case (.resting, true, _): .tiredSeat
        // A workout is still in the body, whatever the person does now.
        case (.reading, false, true): .seat
        case (.reading, true, true): .tiredSeat
        case (.standing, _, true), (.walking, _, true), (.running, _, true): .afterAWorkout
        // Low energy.
        case (.reading, true, false): .tiredSeat
        case (.standing, true, false): .tiredStand
        case (.walking, true, false): .tiredWalk
        case (.running, true, false): .tiredRun
        // A focus session: he keeps the session's own posture.
        case (.reading, false, false): moment.session ? .seat : nil
        case (.standing, false, false): moment.session ? .stand : nil
        case (.walking, false, false), (.running, false, false): nil
        }
    }

    private static func parameters(_ moment: Moment, band: SpiritBand, age: FigureAgeLevel) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: 0.8, weather: .clear, body: .level, spirit: band.spirit,
            posture: moment.posture, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, figureAge: age, figureAgeCause: .usual, recovering: moment.recovering
        )
    }

    /// The clip the widget plays for one entry, by its name; nil: a still.
    private static func played(_ entry: SceneWidgetEntry, table: DrawnFigureLoops) -> String? {
        typealias Motion = DrawnFigureMotion
        let shown: SceneParameters = entry.pictured.parameters
        let decision: Motion.Decision
        if let play = DrawnFigurePlays.play(parameters: shown, age: shown.figureAge, chosen: nil, table: table) {
            let wanted = Motion.decide(play: play, environment: .homeScreen)
            decision = play.isCycle
                ? Motion.resolve(wanted, cycleAvailability: table.availability(cycle: play.pack) { _ in true })
                : Motion.resolve(wanted, packAvailability: table.availability(play.pack) { _ in true })
        } else {
            let drawing = DrawnFigureDrawing(parameters: shown)
            decision = Motion.resolve(
                Motion.decide(drawing: drawing, environment: .homeScreen), drawing: drawing,
                sequence: drawing.sequence.map { table.availability($0) { _ in true } } ?? .notInTable,
                loop: table.availability(drawing.loop) { _ in true }
            )
        }
        #expect(decision.plays == (decision.clipName != nil))
        return decision.clipName
    }

    @Test("By day, with nothing to hold him, he walks without a stop at every age, whether the person walks, stands or sits; he runs when they run; and every other state is one of those listed, with a clip that moves")
    func everyState() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Widget/DrawnFigure/drawn-loops.json")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: url))
        for moment in Moment.all {
            for band in SpiritBand.allCases where (band == .low || band == .drained) == moment.tired {
                for age in FigureAgeLevel.allCases {
                    let entry = SceneWidgetEntry(
                        date: Fixture.at(hour: 11), parameters: Self.parameters(moment, band: band, age: age), showsAgeLine: false,
                        focusActive: moment.session, focusTimer: nil, placeholder: nil
                    )
                    let expected: Clips = Self.held(moment) ?? (moment.posture == .running ? .running : .walking)
                    #expect(Self.played(entry, table: table) == expected.of(age), "\(moment), \(band), \(age)")
                }
            }
        }
    }
}

extension DrawnFigureMotion.Decision {
    /// The clip's name in `drawn-loops.json`; nil for a still.
    fileprivate var clipName: String? {
        switch self {
        case .play(let loop): loop.rawValue
        case .playSequence(let sequence): sequence.rawValue
        case .playPack(let pack), .playCycle(let pack): pack.rawValue
        case .still: nil
        }
    }
}
