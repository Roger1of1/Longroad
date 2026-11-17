import Foundation
import SceneEngine

extension SceneGeometry {
    /// The geometry for the body the host draws (`SceneFigureBody`, the one it puts in the environment): its height over the child's
    /// is `FigureBodyFit`'s, as the renderer's own. nil, or a body not complete, is the child.
    public init(size: CGSize, parameters: SceneParameters, context: SceneRenderContext, figureBody: SceneFigureBody?) {
        let ratio: Double = figureBody.flatMap { $0.isComplete ? FigureBodyFit.heightRatio(of: $0.body) : nil } ?? 1
        self.init(size: size, parameters: parameters, context: context, figureHeightRatio: ratio)
    }
}
