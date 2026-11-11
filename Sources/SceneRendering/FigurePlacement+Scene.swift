import FigureRig
import Foundation

extension FigurePlacement {

    /// The figure in a scene: the layout's drawn height tall (`PlaceholderLayout.figureHeight`), its ground point on the ground
    /// line at u (clamped to the line), or, where the family has no ground, the drawn figure's bounds centred in the layout's
    /// figure box. `bodyScale`: `FigureBodyFit.scale(of:)`, 1 for the reference.
    static func scene(_ layout: PlaceholderLayout, at position: Double, bodyScale: Double = 1) -> FigurePlacement {
        let height = Double(layout.figureHeight) * bodyScale
        let unit: Double = FigurePartArt.figureHeight > 0 ? height / FigurePartArt.figureHeight : 0
        guard layout.showsGround else {
            let box: CGRect = layout.figureFrame(at: position)
            let bounds: RigRect = FigurePartArt.restBounds
            let center = CGPoint(x: bounds.x + bounds.width / 2, y: bounds.y + bounds.height / 2)
            return FigurePlacement(
                origin: CGPoint(x: Double(box.midX) - unit * center.x, y: Double(box.midY) - unit * center.y), pointsPerUnit: unit
            )
        }
        return FigurePlacement(origin: layout.groundPoint(at: position), pointsPerUnit: unit)
    }
}

extension PlaceholderLayout {
    /// The slope the pose source stands the figure on (degrees, rising to the right); level where there is no ground.
    var figureSlopeDegrees: Double {
        showsGround ? slopeRadians * 180 / .pi : 0
    }
}
