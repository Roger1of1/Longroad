import Foundation
import SceneEngine
import SceneRendering

// The drawn prototype's choices read from a scene (27 November 2026: moved here, unchanged, from DrawnFigurePrototype.swift and
// DrawnFigureLoops.swift). The band the rig's figure is drawn at is SceneRendering's (`figureEnergyBand`, beside the rig's pose
// source), so these two need SceneRendering's SwiftUI side; the rest of the drawn figure's arithmetic needs only Foundation and
// SceneEngine, and builds and is tested on Linux (tools/linux-check/Package.swift.linux, `pureWidgetCore`).

extension DrawnFigureDrawing {
    /// The drawing for a scene: its posture, the band the rig's figure is drawn at (`SceneParameters.figureEnergyBand`) and
    /// `recovering`.
    public init(parameters: SceneParameters) {
        self = Self.drawing(posture: parameters.posture, band: parameters.figureEnergyBand, recovering: parameters.recovering)
    }
}

extension DrawnFigureMotion {
    /// The decision for a scene: its drawing (`DrawnFigureDrawing(parameters:)`).
    public static func decide(parameters: SceneParameters, environment: Environment) -> Decision {
        decide(drawing: DrawnFigureDrawing(parameters: parameters), environment: environment)
    }
}
