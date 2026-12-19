import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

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

// The packs' choice read from a scene (28 November 2026: moved here from DrawnFigurePlays.swift, unchanged, so the packs' table
// and plays build on Linux with the rest; the state's band is SceneRendering's, as above).

extension DrawnFigurePlayState {
    /// A scene's state: its posture, the band the rig's figure is drawn at (`SceneParameters.figureEnergyBand`) and
    /// `recovering`.
    public init(parameters: SceneParameters) {
        self.init(posture: parameters.posture, band: parameters.figureEnergyBand, recovering: parameters.recovering)
    }
}

extension DrawnFigurePlays {
    /// The play a drawn widget plays for a scene, or nil for today's choice: `chosen` (the beta builds' clip preview, whatever
    /// the day's age and state) where set and `table` holds it usable, else the scene's own state at `age` (nil: the child, as a
    /// day with no age, a sketched figure or no snapshot draws him).
    public static func play(
        parameters: SceneParameters, age: FigureAgeLevel?, chosen: DrawnFigurePack?, table: DrawnFigureLoops?
    ) -> DrawnFigurePlay? {
        play(DrawnFigurePlayState(parameters: parameters), age: age, chosen: chosen, table: table)
    }
}
