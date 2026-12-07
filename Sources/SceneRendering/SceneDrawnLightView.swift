import FigureRig
import SceneEngine
import SwiftUI

/// A light picture for a drawn figure's moving clip (18 November 2026; Roger, TestFlight 1962.2: the Internal and Beta builds'
/// drawn-figure prototype was a black box on his Home Screen, with no crash and no memory kill of the widget, while its motion
/// test, a plain sky and the loop alone, moved on the same phone). The painted scene, with its effects over the figure, and the
/// loop's 60 timer lanes together looked to be more than WidgetKit's renderer draws, so where the prototype plays a clip it draws
/// this picture instead: the painted scene's layout and art, each piece plain, and nothing over the figure.
///
/// - **The sky** (the watercolour's since 4 December 2026; Roger: "完全没有显示天气的效果"; until then a plain gradient in the
///   picture's sky colours and no piece): the sky's wash for the weather and the sky's piece (the sun or the moon, the cloud, the
///   rain) where the painted scene puts it (`WatercolorSky`: in the half of the sky the figure is not in), each one plain picture.
///   The night's art from the middle of dusk (`SceneDaylight.night` at least a half), where the painted scene lets the night fall
///   from the top and lays a twilight glow over the sky; the sun sinks and fades at dusk and the moon shows at night, as there.
///   The gradient in the picture's sky colours where the wash cannot be read; the paper where the sky is blank (a sketch, no
///   forecast). In one ink no wash, and the piece as an ink silhouette, as the painted scene draws it.
/// - **The ground** (at the slope's own angle again since 4 December 2026; Roger: "坡度完全没有看到"): the hill's wash under the
///   line (the palette's hill colour where it cannot be read) with a rainy day's shade, the line in pencil and the projection's
///   dashes, as the painted scene draws them (`PlaceholderLayout`: the slope at its tier's angle; ink and no wash in one ink,
///   dashed in a sketch). With a landing (`SceneDrawnLanding`) the line runs straight at the road's gradient under the figure,
///   which differs from the line only where the road turns under it (from 2 to 4 December 2026 it lay level there, which on the
///   small widget flattened nearly all of the slope).
/// - **The figure**: the clip where the still would stand (`FigurePlacement.scene`: its origin pixel on the rig figure's ground
///   point at u, the reference's scale, so a tile baked at 3x is pixel for pixel on the 170 pt reference), its corner on whole
///   device pixels; with a landing on a slope, bent to it: a vertical shear about its ground point at the road's gradient
///   (`PlaceholderLayout.figureShear`), so the clips, drawn on level ground, stand on the line with their uprights upright.
/// - **The pool of shadow under the figure** (since 7 December 2026; Roger: "小人坐着的时候，他没有影子"): the painted scene's
///   (`FigureGroundShadow`), where it lays one, as it lays one under a drawn figure: the rig's still pose of the environment's body
///   (`sceneFigureBody`; the widget names the clip's age), lit by the picture's light. Part of the backdrop, on the hill and under
///   the pencil line, cut to the ground under this picture's line; its pigment multiplied by the hill's own colour beforehand
///   (`WatercolorArt.Shadow.hillTint`) and laid plainly, where the painted scene multiplies it over the hill.
///
/// Nothing over the figure: no blend, mask, opacity, light or veil. The clip is drawn as the motion test draws it, bare, under
/// nothing but the bend's transform (20 November 2026, TestFlight 2056.2: the prototype's seated loop flickered under a mask, an
/// opacity or a saturation over its timers while the bare motion test did not), at full strength: the figure's fade (a wide
/// body-age range, a sketch) stays with the app and the still. From 20 November to 7 December 2026 the fade was a veil, the
/// backdrop drawn again over the figure's box at 1 - α; on Roger's phone it showed as a pale box round the figure
/// ("一个透明的方框，就是淡颜色的"), so it is gone. `context.layers` says which part this view draws, the backdrop (sky, ground and
/// pool) or the figure (the clip), so a widget lays the figure over the backdrop as a second view, `.widgetAccentable()`, as it
/// lays the scene (`LayeredSceneView`); `.all` draws both. Only the prototype draws it (nothing else holds a
/// `SceneDrawnFigure.Motion`), so every other picture is drawn as before.
public struct SceneDrawnLightView: View {
    private let parameters: SceneParameters
    private let context: SceneRenderContext
    private let motion: SceneDrawnFigure.Motion
    private let landing: SceneDrawnLanding?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.copyLanguage) private var language
    /// The body the pool of shadow is the rig's still of (`SceneFigureBody`; nil, the reference): the widget names the clip's age.
    @Environment(\.sceneFigureBody) private var sceneFigureBody

    /// `landing`: where the figure's frames touch the ground (`SceneDrawnLanding`): with one, the figure is bent to the slope and
    /// the line runs straight under it; nil, the figure as drawn on the line as laid out.
    public init(
        parameters: SceneParameters, context: SceneRenderContext, motion: SceneDrawnFigure.Motion, landing: SceneDrawnLanding? = nil
    ) {
        self.parameters = parameters
        self.context = context
        self.motion = motion
        self.landing = landing
    }

    public var body: some View {
        GeometryReader { proxy in
            let layout = PlaceholderLayout(
                size: proxy.size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets,
                composition: context.composition, screenBottomInset: context.screenBottomInset
            )
            let appearance: SceneTheme = SceneTheme.resolve(colorScheme)
            let picture: SceneTheme = SceneTheme.picture(
                appearance, parameters: parameters, monochrome: context.drawsMonochrome, daylight: context.daylight
            )
            let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: context.drawsMonochrome)
            let ground: [CGPoint] = Self.ground(layout: layout, position: parameters.position, landing: landing)
            let shear: CGFloat = Self.shear(layout: layout, landing: landing)
            ZStack(alignment: .topLeading) {
                if context.layers.contains(.backdrop) {
                    let figureBody: FigureBody? = sceneFigureBody.flatMap { $0.isComplete ? $0.body : nil }
                    SceneDrawnLightBackdrop(
                        layout: layout, ground: ground, palette: palette, paper: picture.paper, parameters: parameters,
                        daylight: context.daylight, dark: appearance.paper.relativeLuminance < 0.5,
                        shadow: Self.shadow(
                            parameters: parameters, layout: layout, palette: palette, daylight: context.daylight, body: figureBody
                        )
                    )
                }
                if context.layers.contains(.figure) {
                    let box: CGRect = Self.box(
                        motion: motion, layout: layout, position: parameters.position, displayScale: Double(displayScale)
                    )
                    let placement: FigurePlacement = FigurePlacement.scene(layout, at: parameters.position).relative(to: box.origin)
                    let style = WatercolorFigureStyle(parameters: parameters)
                    let pivot: CGFloat = layout.groundPoint(at: parameters.position).x - box.minX
                    SceneDrawnMotionView(motion: motion, style: style, placement: placement, size: box.size, silhouette: nil)
                        .frame(width: box.width, height: box.height)
                        .modifier(SceneDrawnBend(shear: shear, pivotX: pivot))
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

    /// The ground line (points): the layout's, or with `landing` straight at the road's gradient under the figure standing at
    /// `position`, at the figure's scale (`PlaceholderLayout.groundPolyline(landing:at:pointsPerUnit:)`).
    static func ground(layout: PlaceholderLayout, position: Double, landing: SceneDrawnLanding?) -> [CGPoint] {
        let unit: Double = FigurePlacement.scene(layout, at: position).pointsPerUnit
        return layout.groundPolyline(landing: landing, at: position, pointsPerUnit: unit)
    }

    /// The figure's bend (dy/dx, y down): the road's gradient where a landing is given (`PlaceholderLayout.figureShear`: none on
    /// level ground), none without one.
    static func shear(layout: PlaceholderLayout, landing: SceneDrawnLanding?) -> CGFloat {
        landing == nil ? 0 : layout.figureShear
    }

    /// The vertical shear `shear` about x = `pivotX` (the figure's ground point in its box): x stays, and y moves by `shear` times
    /// the distance from the pivot, so what lies on level ground through the pivot lies on the line of that gradient through it.
    static func bend(_ shear: CGFloat, pivotX: CGFloat) -> CGAffineTransform {
        CGAffineTransform(a: 1, b: shear, c: 0, d: 1, tx: 0, ty: -shear * pivotX)
    }

    /// The pool of shadow under the figure standing at `parameters.position`, as the painted scene lays one under a drawn figure
    /// (`WatercolorFigureLayer`): the rig's still pose of `body` (nil: the reference) on the layout's slope, lit by the picture's
    /// light (`WatercolorSceneView.ground`, the sky's piece on the side the layout puts it), at the body's scale; nil where the
    /// painted scene lays none (no painted ground: one ink, a dashed ground; a sketched figure).
    static func shadow(
        parameters: SceneParameters, layout: PlaceholderLayout, palette: PlaceholderPalette, daylight: SceneDaylight,
        body: FigureBody?
    ) -> SceneDrawnLightShadow? {
        let side: Double = Double(layout.weatherPlace(figureAt: parameters.position).side)
        guard let light = WatercolorSceneView.ground(
            parameters: parameters, layout: layout, palette: palette, daylight: daylight, placeBlend: side
        ) else { return nil }
        let source: any FigurePoseSource = body.map { FigurePoseSources.source(for: $0) } ?? FigurePoseSources.current
        let slope: Double = layout.figureSlopeDegrees
        let pose: FigurePose = source.pose(for: FigurePoseRequest(parameters: parameters, slopeDegrees: slope, time: nil))
        let pool: FigureGroundShadow = FigureGroundShadow
            .pool(under: pose, slopeDegrees: slope, bodyHeight: FigureGroundShadow.bodyHeight(of: body))
            .lit(by: light)
        let placement: FigurePlacement = FigurePlacement.scene(
            layout, at: parameters.position, bodyScale: FigureBodyFit.scale(of: body)
        )
        return SceneDrawnLightShadow(pool: pool, placement: placement)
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

/// The figure bent to the slope (`SceneDrawnLightView.bend`); on level ground no transform at all, so the clip stays pixel for
/// pixel where it is drawn.
private struct SceneDrawnBend: ViewModifier {
    let shear: CGFloat
    let pivotX: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if shear == 0 {
            content
        } else {
            content.transformEffect(SceneDrawnLightView.bend(shear, pivotX: pivotX))
        }
    }
}

/// The pool of shadow the light picture lays under its figure (`SceneDrawnLightView.shadow`): the pool as the light shows it, and
/// figure space to the scene's points (the figure's ground point, the body's scale).
struct SceneDrawnLightShadow: Sendable, Equatable {
    let pool: FigureGroundShadow
    let placement: FigurePlacement
}

/// The light picture's backdrop, back to front: the sky, the ground with the pool of shadow on it, and the sky's piece, each piece
/// of art one plain picture (no blend, no group; the hill's wash masked to the ground, a still mask under the figure, never over
/// it).
struct SceneDrawnLightBackdrop: View {
    let layout: PlaceholderLayout
    /// The ground line (`SceneDrawnLightView.ground`).
    let ground: [CGPoint]
    let palette: PlaceholderPalette
    /// The picture's paper (`SceneTheme.picture`): the sky where the palette paints none.
    let paper: SceneColor
    let parameters: SceneParameters
    /// The time of day the picture is lit at (`SceneRenderContext.daylight`).
    let daylight: SceneDaylight
    /// The appearance is dark (a sketch's pencil, the one-ink silhouettes' art), as `WatercolorBackdrop` reads it.
    let dark: Bool
    /// The pool of shadow under the figure (`SceneDrawnLightView.shadow`), or nil: none.
    var shadow: SceneDrawnLightShadow? = nil

    var body: some View {
        let size: CGSize = layout.size
        ZStack(alignment: .topLeading) {
            sky
            if layout.showsGround {
                hill
                if let shadow {
                    pool(shadow)
                }
                lines
            }
            if let weather = visibleWeather {
                pieces(weather)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// One ink (the palette paints no sky colour at all).
    private var monochrome: Bool { palette.skyTop == nil }
    /// The night's art from the middle of dusk (`SceneDaylight.night` at least a half); the painted scene fades it in.
    private var night: Bool { daylight.night >= 0.5 }
    /// No weather on an empty sky (a sketch) or without a forecast (spec 10.1, "the sky is usually empty").
    private var visibleWeather: Weather? {
        parameters.sketch.contains(.emptySky) ? nil : parameters.weather
    }

    // MARK: - Sky

    /// The weather's wash where the palette paints the sky and the art can be read; else the gradient from the palette's top
    /// colour to its horizon colour at the ground line's lowest point (the paper where it paints no sky).
    @ViewBuilder
    private var sky: some View {
        if palette.paintsSky, let weather = visibleWeather,
           let wash = WatercolorArt.image("sky-" + Self.name(weather), dark: night) {
            Self.fill(wash, size: layout.size)
        } else {
            let top: Color = (palette.skyTop ?? paper).color
            let horizon: Color = (palette.skyHorizon ?? paper).color
            let groundShare: Double = Double(max(layout.groundLowY, 1) / max(layout.size.height, 1))
            LinearGradient(colors: [top, horizon], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: groundShare))
        }
    }

    // MARK: - Ground

    /// The hill's wash under the line, a rainy day's shade over it; the palette's hill colour where the wash cannot be read;
    /// nothing where the palette fills no hill (one ink, a dashed ground).
    @ViewBuilder
    private var hill: some View {
        let area: Path = Self.ground(ground, closedIn: layout.size)
        if let fill = palette.groundFill {
            if let wash = WatercolorArt.image("hill", dark: night) {
                Self.fill(wash, size: layout.size)
                    .mask { area }
                if visibleWeather == .rain {
                    let shade: SceneColor = Self.rainShade(night ? .dark : .light)
                    area.fill(shade.color.opacity(WatercolorArt.rainHillShade))
                }
            } else {
                area.fill(fill.color)
            }
        }
    }

    /// The pool of shadow (`shadow`) on the hill, under the pencil line: the painted scene's sprite where it lays it
    /// (`WatercolorGroundShadow`: turned to the slope, its ground line on the line), cut to the ground under this picture's line;
    /// its pigment multiplied by the hill's colour (`hillTint`) and laid plainly, one still picture with no blend. Nothing where
    /// the palette fills no hill or the sprite cannot be read.
    @ViewBuilder
    private func pool(_ shadow: SceneDrawnLightShadow) -> some View {
        let pool: FigureGroundShadow = shadow.pool
        if pool.opacity > 0, pool.length > 0, pool.depth > 0, let tint = hillTint, let sprite = WatercolorArt.image("shadow") {
            let placement: FigurePlacement = shadow.placement
            let layout: PlaceholderLayout = layout
            let frame: CGRect = WatercolorGroundShadow.frame(of: pool, placement: placement, layout: layout)
            let area: Path = Self.ground(ground, closedIn: layout.size)
            let image = Image(decorative: sprite, scale: 1).interpolation(.high)
            let multiply: Color = tint.color
            Canvas { context, _ in
                WatercolorGroundShadow.draw(
                    pool, sprite: image, placement: placement, layout: layout, origin: frame.origin, ground: area, tint: multiply,
                    in: &context
                )
            }
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
        }
    }

    /// The hill's colour under the pool, as `hill` paints it: the wash's mean (`WatercolorArt.Shadow.hillTint`, the night's from
    /// the middle of dusk) under a rainy day's shade; the palette's hill colour where the wash cannot be read; nil where the
    /// palette fills no hill.
    var hillTint: SceneColor? {
        guard let fill = palette.groundFill else { return nil }
        guard WatercolorArt.image("hill", dark: night) != nil else { return fill }
        let wash: SceneColor = WatercolorArt.Shadow.hillTint(dark: night)
        guard visibleWeather == .rain else { return wash }
        let shade: SceneColor = Self.rainShade(night ? .dark : .light)
        let share: Double = WatercolorArt.rainHillShade
        return SceneColor(
            red: wash.red + (shade.red - wash.red) * share,
            green: wash.green + (shade.green - wash.green) * share,
            blue: wash.blue + (shade.blue - wash.blue) * share
        )
    }

    /// The ground line in pencil (ink in one ink, dashed in a sketch) and the projection's dashes and end dot, as the painted
    /// scene draws them (`WatercolorBackdrop`).
    private var lines: some View {
        let dashed: Bool = parameters.sketch.contains(.dashedGround)
        let pencil: SceneColor = palette.paintsWash ? WatercolorArt.Daylight.pencil(daylight) : WatercolorArt.pencil(dark: dark)
        let color: SceneColor = monochrome ? palette.line : pencil
        let opacity: Double = palette.lineOpacity * (monochrome ? 1 : WatercolorArt.pencilOpacity)
        let plainWidth: CGFloat = monochrome ? SceneTheme.strokeWidth : WatercolorArt.pencilWidth
        let width: CGFloat = dashed ? SceneTheme.sketchStrokeWidth : plainWidth
        let style = StrokeStyle(
            lineWidth: width, lineCap: .round, lineJoin: .round, dash: dashed ? SceneTheme.dashedGroundPattern : []
        )
        return ZStack(alignment: .topLeading) {
            Self.ground(ground, closedIn: nil)
                .stroke(color.color.opacity(opacity), style: style)
            if let projected = parameters.projectedPosition {
                projection(to: projected)
            }
        }
    }

    /// The projection's dashes from u to û, lifted off the line, and their end dot (`PlaceholderLayout.projectionSegment`).
    private func projection(to projected: Double) -> some View {
        let segment: (start: CGPoint, end: CGPoint) = layout.projectionSegment(from: parameters.position, to: projected)
        let color: Color = palette.projection.color.opacity(SceneTheme.Placeholder.projectionOpacity)
        let radius: CGFloat = SceneTheme.Placeholder.projectionEndRadius
        var dashes = Path()
        dashes.move(to: segment.start)
        dashes.addLine(to: segment.end)
        let end = CGRect(x: segment.end.x - radius, y: segment.end.y - radius, width: radius * 2, height: radius * 2)
        let style = StrokeStyle(
            lineWidth: SceneTheme.Placeholder.projectionLineWidth, lineCap: .round, dash: SceneTheme.Placeholder.projectionDash
        )
        return ZStack(alignment: .topLeading) {
            dashes.stroke(color, style: style)
            Path(ellipseIn: end).fill(color)
        }
    }

    // MARK: - The sky's piece

    /// The sky's pieces for `weather`, back to front, where the painted scene puts them (`WatercolorSky`).
    private func pieces(_ weather: Weather) -> some View {
        let pieces: [SkyPiece] = WatercolorSky.pieces(weather, in: layout, figureAt: parameters.position)
        return ZStack(alignment: .topLeading) {
            ForEach(pieces.indices, id: \.self) { index in
                piece(pieces[index])
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }

    /// One piece: the sun by day, sinking a little and fading at dusk; the moon by night; the cloud and the rain in the time of
    /// day's art.
    @ViewBuilder
    private func piece(_ piece: SkyPiece) -> some View {
        switch piece.art {
        case .sun:
            if daylight.sun > 0 {
                let drop: CGFloat = WatercolorArt.Daylight.sunDrop * layout.weatherSize * CGFloat(1 - daylight.sun)
                art(.sun, in: piece.rect.offsetBy(dx: 0, dy: drop), night: false)
                    .opacity(daylight.sun)
            }
        case .moon:
            if daylight.moon > 0 {
                art(.moon, in: piece.rect, night: false)
                    .opacity(daylight.moon)
            }
        case .cloud, .rain:
            art(piece.art, in: piece.rect, night: night)
        }
    }

    /// One piece's art in `rect`: its picture (the night's where `night`; the sun and the moon have one each, as in the painted
    /// scene), and in one ink an ink silhouette of the appearance's art.
    @ViewBuilder
    private func art(_ art: SkyPiece.Art, in rect: CGRect, night: Bool) -> some View {
        if let image = WatercolorArt.image(art.rawValue, dark: monochrome ? dark : night) {
            let picture = Image(decorative: image, scale: 1).resizable()
            Group {
                if monochrome {
                    Rectangle()
                        .fill(palette.weatherGlyph.color)
                        .mask { picture }
                } else {
                    picture
                }
            }
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
        }
    }

    // MARK: - Helpers

    /// A full-bleed wash, filled to the picture.
    private static func fill(_ image: CGImage, size: CGSize) -> some View {
        Image(decorative: image, scale: 1)
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
    }

    /// The darker of gray-blue and the page, as the painted scene shades a rainy hill (the day's gray-blue, the night's paper).
    private static func rainShade(_ theme: SceneTheme) -> SceneColor {
        theme.grayBlue.relativeLuminance < theme.paper.relativeLuminance ? theme.grayBlue : theme.paper
    }

    private static func name(_ weather: Weather) -> String {
        switch weather {
        case .clear: "clear"
        case .cloudy: "cloudy"
        case .rain: "rain"
        }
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
