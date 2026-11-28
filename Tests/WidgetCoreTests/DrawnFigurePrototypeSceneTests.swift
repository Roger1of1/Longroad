import Foundation
import SceneEngine
import SceneRendering
import Testing
@testable import WidgetCore

/// The drawn-figure prototype's drawing and decision read from a scene (Sources/WidgetCore/DrawnFigurePrototype+Scene.swift):
/// they read the band the rig's figure is drawn at (SceneRendering's `figureEnergyBand`, SwiftUI's side), so these run on the Mac
/// only. Moved here unchanged from `DrawnFigurePrototypeTests` on 28 November 2026, as `DrawnFigureAgesSceneTests` holds the
/// packs' scene tests, so `DrawnFigurePrototypeTests` builds and runs on Linux too (tools/linux-check/Package.swift.linux).
@Suite("Drawn figure prototype: the drawing and the decision read from a scene")
struct DrawnFigurePrototypeSceneTests {

    @Test("a scene's drawing reads its posture, the band its figure is drawn at and recovering")
    func drawingForParameters() {
        for posture in Posture.allCases {
            for band in SpiritBand.allCases {
                for recovering in [false, true] {
                    let parameters = Self.parameters(posture: posture, spirit: band.spirit, recovering: recovering)
                    let expected = DrawnFigureDrawing.drawing(posture: posture, band: band, recovering: recovering)
                    #expect(DrawnFigureDrawing(parameters: parameters) == expected, "\(posture) \(band) recovering \(recovering)")
                }
            }
        }
    }

    @Test("a scene's decision reads its drawing")
    func decisionForParameters() {
        for posture in Posture.allCases {
            for sketch in [SketchFlags(), [.figureSketch], [.dashedGround]] {
                let parameters = Self.parameters(posture: posture, sketch: sketch)
                let expected = DrawnFigureMotion.decide(drawing: DrawnFigureDrawing(parameters: parameters), environment: .homeScreen)
                #expect(DrawnFigureMotion.decide(parameters: parameters, environment: .homeScreen) == expected, "\(posture) \(sketch)")
                #expect(expected == .play(DrawnFigureDrawing(parameters: parameters).loop), "\(posture) \(sketch)")
            }
        }
    }

    // MARK: - Helpers

    private static func parameters(posture: Posture, spirit: Spirit, recovering: Bool) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: spirit,
            posture: posture, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, recovering: recovering
        )
    }

    private static func parameters(posture: Posture, sketch: SketchFlags) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, recovering: false
        )
    }
}
