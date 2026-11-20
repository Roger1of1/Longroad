import SceneEngine
import SwiftUI

/// A light picture for a drawn figure's moving loop (18 November 2026; Roger, TestFlight 1962.2: the Internal and Beta builds'
/// drawn-figure prototype was a black box on his Home Screen, with no crash and no memory kill of the widget, while its motion
/// test, a plain sky and the loop alone, moved on the same phone). The painted scene and the loop's 60 timer lanes together look
/// to be more than WidgetKit's renderer draws, so where the prototype plays a loop it draws this picture instead of the
/// watercolour one:
///
/// - the sky as a plain gradient in the picture's sky colours (`PlaceholderPalette` in the time of day's theme,
///   `SceneTheme.picture`: the tokens the watercolour sky is tinted with; the paper where the sky is blank or in one ink);
/// - the ground line as both renderers lay it (`PlaceholderLayout`: the slope at its tier's angle), the hill's colour under it,
///   dashed in a sketch as the placeholder draws it;
/// - the loop where the still would stand (`FigurePlacement.scene`: its origin pixel on the rig figure's ground point at u, the
///   reference's scale, so a tile baked at 3x is pixel for pixel on the 170 pt reference), its corner on whole device pixels.
///
/// No painted art, no weather piece, no pool of shadow, no blend or light over the figure: the loop is drawn as the motion test
/// draws it, but treated as the still is where the still would be (`SceneDrawnMotionView`, since 20 November 2026, the outside
/// review's W-8: until then a sketch, the picture's "not sure" for stale or missing data, faded only the ground under a
/// full-colour moving figure): colourless and faded in a sketch, at the figure's opacity; in full colour and unsketched exactly as
/// before. `context.layers` says which part this view draws, the backdrop (sky and ground) or the figure (the loop), so a widget
/// lays the figure over the backdrop as a second view, `.widgetAccentable()`, as it lays the scene (`LayeredSceneView`); `.all`
/// draws both. Only the prototype draws it (nothing else holds a `SceneDrawnFigure.Motion`), so every other picture is drawn as
/// before.
public struct SceneDrawnLightView: View {
    private let parameters: SceneParameters
    private let context: SceneRenderContext
    private let motion: SceneDrawnFigure.Motion

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.copyLanguage) private var language

    public init(parameters: SceneParameters, context: SceneRenderContext, motion: SceneDrawnFigure.Motion) {
        self.parameters = parameters
        self.context = context
        self.motion = motion
    }

    public var body: some View {
        GeometryReader { proxy in
            let layout = PlaceholderLayout(
                size: proxy.size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets,
                composition: context.composition
            )
            let picture: SceneTheme = SceneTheme.picture(
                SceneTheme.resolve(colorScheme), parameters: parameters, monochrome: context.drawsMonochrome, daylight: context.daylight
            )
            let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: context.drawsMonochrome)
            ZStack(alignment: .topLeading) {
                if context.layers.contains(.backdrop) {
                    SceneDrawnLightBackdrop(
                        layout: layout, palette: palette, paper: picture.paper, dashed: parameters.sketch.contains(.dashedGround)
                    )
                }
                if context.layers.contains(.figure) {
                    let box: CGRect = Self.box(
                        motion: motion, layout: layout, position: parameters.position, displayScale: Double(displayScale)
                    )
                    let placement: FigurePlacement = FigurePlacement.scene(layout, at: parameters.position).relative(to: box.origin)
                    SceneDrawnMotionView(
                        motion: motion, style: WatercolorFigureStyle(parameters: parameters), placement: placement, size: box.size,
                        silhouette: nil
                    )
                    .frame(width: box.width, height: box.height)
                    .offset(x: box.minX, y: box.minY)
                }
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SceneVocabulary.accessibilityLabel(for: parameters, language: language)))
        // Laid as two views, only the backdrop's speaks, as `SceneView` does.
        .accessibilityHidden(!context.layers.contains(.backdrop))
    }

    /// Where the loop is drawn (points): `motion`'s picture placed as the still is (its origin pixel on the figure's ground point
    /// at `position`), its top-left corner on the nearest whole device pixel at `displayScale` (left as placed for a scale that is
    /// not positive).
    static func box(motion: SceneDrawnFigure.Motion, layout: PlaceholderLayout, position: Double, displayScale: Double) -> CGRect {
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: position)
        let placed: CGRect = placement.rect(motion.figureRect)
        guard displayScale.isFinite, displayScale > 0 else { return placed }
        let x: Double = (Double(placed.minX) * displayScale).rounded() / displayScale
        let y: Double = (Double(placed.minY) * displayScale).rounded() / displayScale
        return CGRect(x: x, y: y, width: placed.width, height: placed.height)
    }
}

/// The light picture's backdrop: the sky's gradient from its top colour to its horizon colour at the ground line (the paper
/// where the palette paints no sky), and the ground: the hill's colour under the line, where the palette has one, and the line.
private struct SceneDrawnLightBackdrop: View {
    let layout: PlaceholderLayout
    let palette: PlaceholderPalette
    let paper: SceneColor
    let dashed: Bool

    var body: some View {
        let size: CGSize = layout.size
        let top: Color = (palette.skyTop ?? paper).color
        let horizon: Color = (palette.skyHorizon ?? paper).color
        let groundShare: Double = Double(max(layout.groundStart.y, 1) / max(size.height, 1))
        let stroke = StrokeStyle(
            lineWidth: dashed ? SceneTheme.sketchStrokeWidth : SceneTheme.strokeWidth, lineCap: .round, lineJoin: .round,
            dash: dashed ? SceneTheme.dashedGroundPattern : []
        )
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [top, horizon], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: groundShare))
            if layout.showsGround {
                if let fill = palette.groundFill {
                    Self.ground(layout.groundPolyline, closedIn: size)
                        .fill(fill.color)
                }
                Self.ground(layout.groundPolyline, closedIn: nil)
                    .stroke(palette.line.color.opacity(palette.lineOpacity), style: stroke)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// The ground line through `points`; closed along the bottom of a canvas of `size` when one is given (the hill under it).
    static func ground(_ points: [CGPoint], closedIn size: CGSize?) -> Path {
        var path = Path()
        path.addLines(points)
        if let size {
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
        }
        return path
    }
}
