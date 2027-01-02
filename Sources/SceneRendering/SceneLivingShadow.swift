import FigureRig
import Foundation
import SceneEngine

/// The pool of shadow under the person who lives by the road on the Home Screen widget (1 January 2027, D-UI-35;
/// docs/plans/2027-01-01-widget-film.md, 3.4).
///
/// **One pool for everything they do.** In one film the person walks, stands, sits and sleeps, and one still pool lies under all of it: it can
/// only change where an entry of the widget does. Under somebody seated the rig's pool is longer than under somebody who walks (the older man's
/// 0.91 of the child's height, not 0.54). So wherever one entry ended on a seat of the walking film and the next one began on the same seat in
/// the seated one, it grew at once under a person who sat still. Now it is the one halfway between the two, in every entry.
///
/// Foundation and the rig only, so that `tools/figure-rig/app-probe` writes its numbers for the pictures drawn off the Mac.
enum SceneLivingShadow {
    /// The pool under `body` (nil: the reference, the child) in the picture of `parameters`, whatever their posture, before the light moves it
    /// (`FigureGroundShadow.lit`).
    static func pool(
        of body: FigureBody?, in parameters: SceneParameters, slopeDegrees: Double, source: any FigurePoseSource
    ) -> FigureGroundShadow {
        let height: Double = FigurePartArt.figureHeight * FigureBodyFit.heightRatio(of: body)
        func under(_ posture: Posture) -> FigureGroundShadow {
            let request = FigurePoseRequest(parameters: Self.somebody(posture, like: parameters), slopeDegrees: slopeDegrees, time: nil)
            return .pool(under: source.pose(for: request), slopeDegrees: slopeDegrees, bodyHeight: height)
        }
        return under(.walking).halfway(to: under(.resting))
    }

    /// The picture's own numbers a pose goes by, with another posture.
    private static func somebody(_ posture: Posture, like parameters: SceneParameters) -> SceneParameters {
        SceneParameters(
            slopeTier: parameters.slopeTier, position: parameters.position, projectedPosition: nil, weather: parameters.weather,
            body: parameters.body, spirit: parameters.spirit, posture: posture, keyframePhase: parameters.keyframePhase, sketch: parameters.sketch,
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: parameters.sceneVersion
        )
    }
}
