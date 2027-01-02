import FigureRig
import SwiftUI

/// The pool of darker ground pigment under the figure, drawn (picture 2, 10 November 2026; `FigureGroundShadow` holds the
/// rule): the hill wash's own pigment (`watercolor-shadow`) multiplied over the hill, its upper edge on the ground line,
/// turned to the slope and cut at the line, so nothing of it lies in the sky.
///
/// One draw: one sprite in a `Canvas` just large enough for it, blended with the picture below it by multiply. It sits under
/// the figure's parts (the figure layer draws it first) and over the hill, its pencil line and the projection's dashes. A
/// picture that is not painted has none: a sketched figure, a dashed ground, the monochrome families.
struct WatercolorGroundShadow: View {
    /// The pool, as the light shows it (figure units).
    let pool: FigureGroundShadow
    /// Figure space to the scene's points.
    let placement: FigurePlacement
    let layout: PlaceholderLayout

    var body: some View {
        if pool.opacity > 0, pool.length > 0, pool.depth > 0, let sprite = WatercolorArt.image("shadow") {
            let frame: CGRect = Self.frame(of: pool, placement: placement, layout: layout)
            let image = Image(decorative: sprite, scale: 1).interpolation(.high)
            let pool: FigureGroundShadow = pool
            let placement: FigurePlacement = placement
            let layout: PlaceholderLayout = layout
            Canvas { context, _ in
                Self.draw(pool, sprite: image, placement: placement, layout: layout, origin: frame.origin, in: &context)
            }
            .frame(width: frame.width, height: frame.height)
            .blendMode(.multiply)
            .position(x: frame.midX, y: frame.midY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The pool's middle on the ground line (scene points): `center` along the slope from the figure's ground point.
    static func anchor(of pool: FigureGroundShadow, placement: FigurePlacement, layout: PlaceholderLayout) -> CGPoint {
        let along: Double = pool.center * placement.pointsPerUnit
        return CGPoint(
            x: Double(placement.origin.x) + along, y: Double(placement.origin.y) - along * tan(layout.slopeRadians)
        )
    }

    /// The square of the scene that holds the sprite however the slope turns it (whole points, a point of margin).
    static func frame(of pool: FigureGroundShadow, placement: FigurePlacement, layout: PlaceholderLayout) -> CGRect {
        let anchor: CGPoint = anchor(of: pool, placement: placement, layout: layout)
        let size: CGSize = spriteSize(of: pool, placement: placement)
        let reach: CGFloat = (hypot(size.width / 2, size.height) + 1).rounded(.up)
        return CGRect(x: (anchor.x - reach).rounded(.down), y: (anchor.y - reach).rounded(.down), width: 2 * reach, height: 2 * reach)
    }

    /// The sprite's size on screen (points): the pool's length, and its depth under the sheet's ground line.
    static func spriteSize(of pool: FigureGroundShadow, placement: FigurePlacement) -> CGSize {
        let under: CGFloat = 1 - WatercolorArt.Shadow.line / WatercolorArt.Shadow.sheet.height
        return CGSize(
            width: pool.length * placement.pointsPerUnit, height: pool.depth * placement.pointsPerUnit / Double(under)
        )
    }

    /// The sprite, in a context whose origin is `origin` of the scene: clipped to the ground under the line, turned to the slope
    /// about the pool's middle on the line, the sheet's ground line on the scene's. `tint`: a colour its pigment is multiplied by
    /// first (the widget's light picture lays the pool plainly, its pigment multiplied by the hill's own colour beforehand); nil,
    /// the pigment as painted (the painted scene multiplies the whole sprite over the hill).
    static func draw(
        _ pool: FigureGroundShadow, sprite: Image, placement: FigurePlacement, layout: PlaceholderLayout, origin: CGPoint,
        tint: Color? = nil, in context: inout GraphicsContext
    ) {
        let anchor: CGPoint = anchor(of: pool, placement: placement, layout: layout)
        let size: CGSize = spriteSize(of: pool, placement: placement)
        guard size.width > 0, size.height > 0 else { return }
        context.translateBy(x: -origin.x, y: -origin.y)
        context.clip(to: WatercolorBackdrop.groundArea(layout))
        context.translateBy(x: anchor.x, y: anchor.y)
        context.rotate(by: .radians(-layout.slopeRadians))
        context.opacity = pool.opacity
        if let tint {
            context.addFilter(.colorMultiply(tint))
        }
        let above: CGFloat = size.height * WatercolorArt.Shadow.line / WatercolorArt.Shadow.sheet.height
        context.draw(sprite, in: CGRect(x: -size.width / 2, y: -above, width: size.width, height: size.height))
    }
}

/// The pool under him where he walks along the coast (D-UI-27, 25 December 2026): flat on the path, soft to its edge all round, on both
/// sides of the line he walks on, leaning with the road. Cut at that line, as over the painted hill, it had a hard straight edge across
/// the sand.
struct WatercolorPathShadow: View {
    /// The pool, as the light shows it, on a path (`FigureGroundShadow.onPath`, figure units).
    let pool: FigureGroundShadow
    /// Figure space to the scene's points.
    let placement: FigurePlacement
    let layout: PlaceholderLayout

    var body: some View {
        if pool.strength > 0, pool.length > 0, pool.depth > 0 {
            let middle: CGPoint = WatercolorGroundShadow.anchor(of: pool, placement: placement, layout: layout)
            let length: CGFloat = pool.length * placement.pointsPerUnit
            let fall: CGFloat = layout.figureShear
            Self.gradient(strength: pool.strength)
                .frame(width: length, height: pool.depth * placement.pointsPerUnit)
                .transformEffect(CGAffineTransform(a: 1, b: fall, c: 0, d: 1, tx: 0, ty: -fall * length / 2))
                .position(middle)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The pool itself, in the view it fills: dark in the middle, nothing at the edge.
    static func gradient(strength: Double) -> EllipticalGradient {
        let stops: [Gradient.Stop] = WatercolorArt.Shadow.pathStops.map { stop in
            Gradient.Stop(color: WatercolorArt.Shadow.path.color.opacity(stop.opacity * strength), location: stop.location)
        }
        return EllipticalGradient(stops: stops)
    }
}

extension FigureGroundShadow {

    /// The body's height in figure units, for the pool's rule: the reference's drawn height, another body's by its own drawing
    /// (`FigureBodyFit.heightRatio`: the grown-up in her long coat is 1.19 of it). The pool is drawn in the placement's own scale,
    /// so the body's height in its own units is what the rule's lengths are shares of.
    static func bodyHeight(of body: FigureBody?) -> Double {
        FigurePartArt.figureHeight * FigureBodyFit.heightRatio(of: body)
    }
}
