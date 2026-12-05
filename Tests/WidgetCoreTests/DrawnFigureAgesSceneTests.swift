import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// The drawn figure's packs read from a scene (28 November 2026; docs/handoffs/drawn-ages.md): the state a scene plays by, that
/// the child's choice is exactly as before the packs, and the beta builds' clip preview. Apart from `DrawnFigureAgesTests`
/// because a scene's state needs SceneRendering's band (`SceneParameters.figureEnergyBand`), so these run on the Mac only; the
/// rest of the packs' tests run on Linux too (tools/linux-check/Package.swift.linux, `pureWidgetCore`). The fixture's helpers
/// are `DrawnFigureAgesTests`'.
@Suite("Drawn figure prototype: the packs as a scene asks for them, the child unchanged, and the clip preview")
struct DrawnFigureAgesSceneTests {

    typealias Clip = DrawnFigureLoops.Clip
    typealias Motion = DrawnFigureMotion

    @Test("a scene plays by its state (posture, the rig's band, recovering); no age (a sketch, no snapshot) is the child")
    func sceneAsks() {
        let table = DrawnFigureLoops(loops: [:], ages: DrawnFigureAgesTests.ages(without: []))
        for posture in Posture.allCases {
            for spirit in Self.spirits {
                for recovering in [false, true] {
                    let parameters = Self.parameters(posture: posture, spirit: spirit, recovering: recovering)
                    let state = DrawnFigurePlayState(posture: posture, band: parameters.figureEnergyBand, recovering: recovering)
                    #expect(DrawnFigurePlayState(parameters: parameters) == state)
                    for age in FigureAgeLevel.allCases {
                        #expect(
                            DrawnFigurePlays.play(parameters: parameters, age: age, chosen: nil, table: table)
                                == DrawnFigurePlays.play(state, age: age, table: table), "\(posture) \(age)"
                        )
                    }
                    #expect(
                        DrawnFigurePlays.play(parameters: parameters, age: nil, chosen: nil, table: table)
                            == DrawnFigurePlays.play(parameters: parameters, age: .child, chosen: nil, table: table)
                    )
                }
            }
        }
    }

    @Test("today's choice for the child, bit for bit: with no ages, or with every pack but the child's run, the child plays exactly what he played; with the child's run he plays it only where he runs fine")
    func childUnchanged() {
        let walk = DrawnFigureAgesTests.loop(family: "LRDrawnWalk")
        let tables: [DrawnFigureLoops?] = [
            nil,
            DrawnFigureLoops(loops: ["walk": walk]),
            DrawnFigureLoops(loops: ["walk": walk], ages: [:]),
            DrawnFigureLoops(loops: ["walk": walk], ages: DrawnFigureAgesTests.ages(without: [DrawnFigurePack(.child, .run)])),
        ]
        let environments: [Motion.Environment] = [
            .homeScreen, Motion.Environment(family: .systemMedium), Motion.Environment(reduceMotion: true),
            Motion.Environment(switchedOff: true), Motion.Environment(luminanceReduced: true), Motion.Environment(family: .other),
        ]
        let full = DrawnFigureLoops(loops: ["walk": walk], ages: DrawnFigureAgesTests.ages(without: []))
        for posture in Posture.allCases {
            for spirit in Self.spirits {
                for recovering in [false, true] {
                    for sketch in [SketchFlags(), [.figureSketch]] {
                        let parameters = Self.parameters(posture: posture, spirit: spirit, recovering: recovering, sketch: sketch)
                        let state = DrawnFigurePlayState(parameters: parameters)
                        for age in [nil, FigureAgeLevel.child] {
                            for table in tables {
                                #expect(DrawnFigurePlays.play(parameters: parameters, age: age, chosen: nil, table: table) == nil)
                            }
                            let runs: Bool = state == .running
                            let withRun = DrawnFigurePlays.play(parameters: parameters, age: age, chosen: nil, table: full)
                            #expect(withRun == (runs ? DrawnFigurePlay(DrawnFigurePack(.child, .run)) : nil), "\(posture) \(spirit) \(recovering)")
                        }
                        // Today's decisions (the drawing's) are the same functions as before and do not read the table.
                        let drawing = DrawnFigureDrawing(parameters: parameters)
                        for environment in environments {
                            let today = Motion.decide(parameters: parameters, environment: environment)
                            #expect(today == Motion.decide(drawing: drawing, environment: environment))
                            if case .playPack = today { Issue.record("today's decision plays a pack") }
                        }
                    }
                }
            }
        }
        // The running child's stand-in until now: the walking drawing (its sequence A, else the walk loop).
        let running = Self.parameters(posture: .running, spirit: SceneConstants.Scene.SpiritByTier.go, recovering: false)
        #expect(DrawnFigureDrawing(parameters: running) == .walking)
    }

    @Test("the clip preview: a chosen pack plays whatever the day's age and state, where the table holds it (one drawn later too); one it does not hold leaves the day's choice")
    func preview() {
        let walk = DrawnFigureAgesTests.loop(family: "LRDrawnWalk")
        var withTell = DrawnFigureAgesTests.ages(without: [])
        withTell[.middle]?[.tell] = DrawnFigureAgesTests.loop(family: "LRDrawnMiddleTell")
        let full = DrawnFigureLoops(loops: ["walk": walk], ages: withTell)
        for chosen in full.packs {
            for posture in Posture.allCases {
                let parameters = Self.parameters(posture: posture, spirit: SceneConstants.Scene.SpiritByTier.recover, recovering: false)
                for age in [nil, FigureAgeLevel.child, .middle, .old] {
                    #expect(DrawnFigurePlays.play(parameters: parameters, age: age, chosen: chosen, table: full) == DrawnFigurePlay(chosen))
                    var without = withTell
                    without[chosen.age]?[chosen.action] = nil
                    let table = DrawnFigureLoops(loops: ["walk": walk], ages: without)
                    let day = DrawnFigurePlays.play(parameters: parameters, age: age, chosen: nil, table: table)
                    #expect(DrawnFigurePlays.play(parameters: parameters, age: age, chosen: chosen, table: table) == day)
                    #expect(DrawnFigurePlays.play(parameters: parameters, age: age, chosen: chosen, table: nil) == nil)
                }
            }
        }
        #expect(full.packs.contains(DrawnFigurePack(.middle, .tell)), "a pack drawn later is offered")
    }

    // MARK: - Helpers

    /// Spirits that give every energy band the drawn figure reads.
    private static let spirits: [Spirit] = [
        SceneConstants.Scene.SpiritByTier.go, SceneConstants.Scene.SpiritByTier.steady, SceneConstants.Scene.SpiritByTier.care,
        SceneConstants.Scene.SpiritByTier.recover,
    ]

    private static func parameters(
        posture: Posture, spirit: Spirit, recovering: Bool, sketch: SketchFlags = SketchFlags()
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: spirit,
            posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, recovering: recovering
        )
    }
}
