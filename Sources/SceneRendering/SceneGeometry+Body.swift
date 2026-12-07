import FigureRig
import Foundation
import SceneEngine

extension SceneGeometry {
    /// The geometry for the body the host draws (`SceneFigureBody`, the one it puts in the environment): its height over the child's
    /// is `FigureBodyFit`'s, as the renderer's own, and its reach in the parameters' posture `FigureReach`'s. nil, or a body not
    /// complete, is the child.
    public init(size: CGSize, parameters: SceneParameters, context: SceneRenderContext, figureBody: SceneFigureBody?) {
        let drawn: FigureBody? = figureBody.flatMap { $0.isComplete ? $0.body : nil }
        let ratio: Double = drawn.map { FigureBodyFit.heightRatio(of: $0) } ?? 1
        let reach = FigureReach.of(bodyID: drawn?.id, posture: parameters.posture, slope: parameters.slopeTier)
        self.init(size: size, parameters: parameters, context: context, figureHeightRatio: ratio, figureReach: reach)
    }
}
