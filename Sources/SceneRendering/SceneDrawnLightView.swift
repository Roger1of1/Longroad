import FigureRig
import SceneEngine
import SwiftUI

/// A light picture for a drawn figure's moving clip (18 November 2026; Roger, TestFlight 1962.2: the Internal and Beta builds'
/// drawn-figure prototype was a black box on his Home Screen, with no crash and no memory kill of the widget, while its motion
/// test, a plain sky and the loop alone, moved on the same phone). The painted scene, with its effects over the figure, and the
/// loop's 60 timer lanes together looked to be more than WidgetKit's renderer draws, so where the prototype plays a clip it draws
/// this picture instead: the painted scene's layout and art, each piece plain, and nothing over the figure.
///
/// - **The coast** (since 25 December 2026; D-UI-27): where the environment carries one (`sceneCoast`; the widget's is its own small
///   set), the bay with its own sky, the dunes, the path and the grass stand behind him in place of the sky's wash and the hill
///   (`SceneDrawnLightCoast`), at rest, with the scene Home's soft pool of shadow on the path (`WatercolorPathShadow`) and, where the
///   road is not known, its dashes: also for a day not known at all, on which he waits in the pale light. One ink is drawn as before, and so
///   is everything where there is no coast:
///   Since 1 January 2027 (D-UI-35) the host can give it the ground itself, a strip that goes back under his steps (`SceneDrawnGround`): it
///   lies where the path and the grass lie, with his pool of shadow on it, and they are not drawn then, nor are the dashes (the pale strip has
///   them painted in it: dashes that stand still over a path that goes back would march on the spot).
/// - **The sky** (the watercolour's since 4 December 2026; Roger: "完全没有显示天气的效果"; until then a plain gradient in the
///   picture's sky colours and no piece): the sky's wash for the weather and the sky's piece (the sun or the moon, the cloud, the
///   rain) where the painted scene puts it (`WatercolorSky`: in the half of the sky the figure is not in), each one plain picture.
///   The night's art from the middle of dusk (`SceneDaylight.night` at least a half), where the painted scene lets the night fall
///   from the top and lays a twilight glow over the sky; the sun sinks and fades at dusk and the moon shows at night, as there.
///   The gradient in the picture's sky colours where the wash cannot be read; the paper where the sky is blank (a sketch, no
///   forecast). In one ink no wash, and the piece as an ink silhouette, as the painted scene draws it.
/// - **The ground** (at the slope's own angle again since 4 December 2026; Roger: "坡度完全没有看到"): the hill's wash under the
///   line (the palette's hill colour where it cannot be read) with a rainy day's shade, the line in pencil and the projection's
///   dashes, as the painted scene draws them (`PlaceholderLayout`: one straight line across the picture at the slope's angle; ink
///   and no wash in one ink, dashed in a sketch). From 2 to 4 December 2026 the line lay level under the figure (a landing), which
///   on the small widget flattened nearly all of the slope; until 25 December it was only straightened there, where the road
///   turned. The road no longer turns (D-UI-26), so the line needs nothing under him.
/// - **The figure**: the clip where the still would stand (`FigurePlacement.scene`: its origin pixel on the rig figure's ground
///   point at u, the reference's scale, so a tile baked at 3x is pixel for pixel on the 170 pt reference), its corner on whole
///   device pixels; on a slope, bent to it about its ground point, so the clips, drawn on level ground, stand on the line with their
///   uprights upright: the whole slope at the soles and, since 28 December 2026 (D-UI-33; Roger: "整个脸是歪着的"), none under the eyes
///   (`SceneFigureBend`). Until then the whole clip was sheared at the road's gradient, and the face with it. Somebody else may be on the
///   road with him for a moment (`SceneDrawnPerson`), each bent about the point he stands on himself, and each on a pool of shadow of their own.
/// - **The pool of shadow under the figure** (since 7 December 2026; Roger: "小人坐着的时候，他没有影子"): the painted scene's
///   (`FigureGroundShadow`), where it lays one, as it lays one under a drawn figure: the rig's still pose of the environment's body
///   (`sceneFigureBody`; the widget names the clip's age), lit by the picture's light. Part of the backdrop, on the hill and under
///   the pencil line, cut to the ground under the line; its pigment multiplied by the hill's own colour beforehand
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
    private let people: [SceneDrawnPerson]
    private let moving: SceneDrawnGround?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.copyLanguage) private var language
    /// The body the pool of shadow is the rig's still of (`SceneFigureBody`; nil, the reference): the widget names the clip's age.
    @Environment(\.sceneFigureBody) private var sceneFigureBody
    /// The coast behind him; nil, the painted sky's wash and hill.
    @Environment(\.sceneCoast) private var sceneCoast

    /// Him alone, on a ground that stands still.
    public init(parameters: SceneParameters, context: SceneRenderContext, motion: SceneDrawnFigure.Motion) {
        self.init(parameters: parameters, context: context, people: [SceneDrawnPerson(motion)], ground: nil)
    }

    /// `people`: whoever is on the road, the one who passes before the others last. `ground`: the strip that goes back under them; nil, or in a
    /// picture that has no coast, the ground stands still.
    public init(parameters: SceneParameters, context: SceneRenderContext, people: [SceneDrawnPerson], ground: SceneDrawnGround?) {
        self.parameters = parameters
        self.context = context
        self.people = people
        self.moving = ground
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
            ZStack(alignment: .topLeading) {
                if context.layers.contains(.backdrop) {
                    let figureBody: FigureBody? = sceneFigureBody.flatMap { $0.isComplete ? $0.body : nil }
                    SceneDrawnLightBackdrop(
                        layout: layout, palette: palette, paper: picture.paper, parameters: parameters,
                        daylight: context.daylight, dark: appearance.paper.relativeLuminance < 0.5,
                        shadow: !hasOwnPerson ? nil : Self.shadow(
                            parameters: parameters, layout: layout, palette: palette, daylight: context.daylight, body: figureBody
                        ),
                        coast: SceneDrawnLightCoast(
                            sceneCoast, behind: parameters, layout: layout, daylight: context.daylight,
                            monochrome: context.drawsMonochrome, hasRoad: moving == nil
                        ),
                        ground: moving.map { ground in
                            SceneDrawnGroundView(ground: ground, place: place(of: ground, in: layout), size: layout.size)
                        }
                    )
                }
                if context.layers.contains(.figure) {
                    let pools: [String: SceneDrawnLightShadow] = pools(in: layout, palette: palette)
                    ZStack(alignment: .topLeading) {
                        ForEach(people) { person in
                            view(of: person, over: Self.bodyUnder(person).flatMap { pools[$0.id] }, in: layout)
                        }
                    }
                    .changesAtOnce()
                }
            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SceneVocabulary.accessibilityLabel(for: parameters, language: language)))
        // Laid as two views, only the backdrop's speaks, as `SceneView` does.
        .accessibilityHidden(!context.layers.contains(.backdrop))
    }

    private func place(of ground: SceneDrawnGround, in layout: PlaceholderLayout) -> SceneGroundPlace {
        SceneGroundPlace(ground.strip, in: layout, at: parameters.position, displayScale: Double(displayScale))
    }

    /// Whether the picture's own person is there, whose pool of shadow belongs to what is behind them all.
    private var hasOwnPerson: Bool {
        people.contains { if case .scene = $0.shadow { true } else { false } }
    }

    /// The pools that go with the people themselves, by the body that casts them: there is one for each body, however many pictures of it there are.
    private func pools(in layout: PlaceholderLayout, palette: PlaceholderPalette) -> [String: SceneDrawnLightShadow] {
        var pools: [String: SceneDrawnLightShadow] = [:]
        for body in people.compactMap(Self.bodyUnder) where pools[body.id] == nil {
            pools[body.id] = Self.shadow(parameters: parameters, layout: layout, palette: palette, daylight: context.daylight, body: body)
        }
        return pools
    }

    /// Whose pool of shadow goes with a person's picture; nil: none does.
    private static func bodyUnder(_ person: SceneDrawnPerson) -> FigureBody? {
        guard case .own(let drawn) = person.shadow else { return nil }
        return drawn.flatMap { $0.isComplete ? $0.body : nil } ?? .reference
    }

    /// One of the people on the road, bent to the slope about the point they stand on themselves. A picture that the host plays in lanes is drawn bare,
    /// for nothing may hold those; one that has a pool of shadow of its own or shutters over it is drawn with them in one view.
    @ViewBuilder
    private func view(of person: SceneDrawnPerson, over shadow: SceneDrawnLightShadow?, in layout: PlaceholderLayout) -> some View {
        let stand: FigurePlacement = Self.placement(of: person, layout: layout, position: parameters.position)
        let tall: CGFloat? = person.motion?.tall.map { CGFloat($0 * stand.pointsPerUnit) }
        let bend = SceneFigureBend(gradient: layout.figureShear, tall: tall)
        let tile: CGRect? = person.motion.map { motion in
            Self.box(motion, at: stand, displayScale: Double(displayScale))
        }
        if let motion = person.motion, let tile, shadow == nil, person.cover == nil {
            picture(motion, at: stand, in: tile, size: tile.size)
                .frame(width: tile.width, height: tile.height)
                .modifier(SceneDrawnBend(bend: bend, foot: CGPoint(x: stand.origin.x - tile.minX, y: stand.origin.y - tile.minY)))
                .offset(x: tile.minX, y: tile.minY)
        } else if let laid = SceneDrawnPersonBox(
            tile: tile, pool: shadow.map { $0.pool.onPath.laid(under: stand.origin, scale: $0.placement.pointsPerUnit) }, stand: stand.origin,
            growth: person.growth, displayScale: Double(displayScale)
        ) {
            let group = SceneDrawnPersonGroup(
                laid: laid, strength: shadow?.pool.strength ?? 0,
                picture: person.motion.flatMap { motion in laid.tile.map { picture(motion, at: stand, in: $0, size: $0.size) } }
            )
            Self.covered(group, by: person.cover, size: laid.size)
                .frame(width: laid.size.width, height: laid.size.height, alignment: .topLeading)
                .transformEffect(CGAffineTransform(scaleX: laid.growth, y: laid.growth))
                .modifier(SceneDrawnBend(bend: bend, foot: laid.foot))
                .offset(x: laid.corner.x, y: laid.corner.y)
        }
    }

    private func picture(_ motion: SceneDrawnFigure.Motion, at stand: FigurePlacement, in tile: CGRect, size: CGSize) -> SceneDrawnMotionView {
        SceneDrawnMotionView(
            motion: motion, style: WatercolorFigureStyle(parameters: parameters), placement: stand.relative(to: tile.origin), size: size, silhouette: nil
        )
    }

    private static func covered(_ group: SceneDrawnPersonGroup, by cover: SceneDrawnPerson.Cover?, size: CGSize) -> AnyView {
        cover.map { $0(AnyView(group), size) } ?? AnyView(group)
    }

    /// The pool of shadow under the figure standing at `parameters.position`, as the painted scene lays one under a drawn figure
    /// (`WatercolorFigureLayer`): the rig's still pose of `body` (nil: the reference) on the layout's slope, lit by the picture's
    /// light (`WatercolorSceneView.ground`, the sky's piece on the side the layout puts it), at the body's scale; nil where the
    /// painted scene lays none (no painted ground: one ink, a dashed ground; a sketched figure). On the living widget he has one on every
    /// road, a road not known too: he is the drawn person there, never a sketch; and it is the same one whatever he does there
    /// (`SceneLivingShadow`).
    static func shadow(
        parameters: SceneParameters, layout: PlaceholderLayout, palette: PlaceholderPalette, daylight: SceneDaylight,
        body: FigureBody?
    ) -> SceneDrawnLightShadow? {
        let side: Double = Double(layout.weatherPlace(figureAt: parameters.position).side)
        let painted: FigureGroundShadow.Light? = WatercolorSceneView.ground(
            parameters: parameters, layout: layout, palette: palette, daylight: daylight, placeBlend: side
        )
        guard let light = painted ?? livingLight(parameters: parameters, layout: layout, palette: palette, daylight: daylight, side: side)
        else { return nil }
        let source: any FigurePoseSource = body.map { FigurePoseSources.source(for: $0) } ?? FigurePoseSources.current
        let slope: Double = layout.figureSlopeDegrees
        let pool: FigureGroundShadow
        if layout.composition == .living {
            pool = SceneLivingShadow.pool(of: body, in: parameters, slopeDegrees: slope, source: source).lit(by: light)
        } else {
            let pose: FigurePose = source.pose(for: FigurePoseRequest(parameters: parameters, slopeDegrees: slope, time: nil))
            pool = FigureGroundShadow.pool(under: pose, slopeDegrees: slope, bodyHeight: FigureGroundShadow.bodyHeight(of: body)).lit(by: light)
        }
        let placement: FigurePlacement = FigurePlacement.scene(
            layout, at: parameters.position, bodyScale: FigureBodyFit.scale(of: body)
        )
        return SceneDrawnLightShadow(pool: pool, placement: placement)
    }

    /// The light the living widget's pool lies in where the painted scene lays none; nil in one ink and in every other composition.
    private static func livingLight(
        parameters: SceneParameters, layout: PlaceholderLayout, palette: PlaceholderPalette, daylight: SceneDaylight, side: Double
    ) -> FigureGroundShadow.Light? {
        guard layout.composition == .living, palette.skyTop != nil else { return nil }
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        return FigureGroundShadow.Light(side: side, glow: daylight.glow, night: daylight.night, weather: weather)
    }

    /// Where somebody on the road stands: on the figure's ground point at `position`, or as far along the road from it as he is.
    static func placement(of person: SceneDrawnPerson, layout: PlaceholderLayout, position: Double) -> FigurePlacement {
        var placement: FigurePlacement = FigurePlacement.scene(layout, at: position)
        let along = CGFloat(person.along / (person.motion?.pixelsPerUnit ?? 1) * placement.pointsPerUnit)
        guard along != 0, along.isFinite else { return placement }
        placement.origin.x += along
        placement.origin.y += layout.figureShear * along
        return placement
    }

    /// Where the loop is drawn (points) by the one who stands at `position`.
    static func box(motion: SceneDrawnFigure.Motion, layout: PlaceholderLayout, position: Double, displayScale: Double) -> CGRect {
        box(motion, at: placement(of: SceneDrawnPerson(motion), layout: layout, position: position), displayScale: displayScale)
    }

    /// Where somebody's picture is drawn (points) who stands at `stand`: placed as the still is (its origin pixel on the point he stands on), its
    /// top-left corner on the nearest whole device pixel at `displayScale` (left as placed for a scale that is not positive).
    static func box(_ motion: SceneDrawnFigure.Motion, at stand: FigurePlacement, displayScale: Double) -> CGRect {
        let placed: CGRect = stand.rect(motion.figureRect)
        guard displayScale.isFinite, displayScale > 0 else { return placed }
        let x: Double = (Double(placed.minX) * displayScale).rounded() / displayScale
        let y: Double = (Double(placed.minY) * displayScale).rounded() / displayScale
        return CGRect(x: x, y: y, width: placed.width, height: placed.height)
    }
}

/// The figure bent to the slope about `foot`, its ground point in its box (`SceneFigureBend`): one transform over all of his lanes. On
/// level ground no transform at all, so the clip stays pixel for pixel where it is drawn; where the slope goes all the way up, a plain
/// shear, as from 4 to 28 December 2026.
private struct SceneDrawnBend: ViewModifier {
    let bend: SceneFigureBend
    let foot: CGPoint

    @ViewBuilder
    func body(content: Content) -> some View {
        if bend.isLevel {
            content
        } else if bend.upright == nil {
            content.transformEffect(CGAffineTransform(a: 1, b: bend.gradient, c: 0, d: 1, tx: 0, ty: -bend.gradient * foot.x))
        } else {
            content.projectionEffect(Self.projection(bend.rows(about: foot)))
        }
    }

    private static func projection(_ rows: [[CGFloat]]) -> ProjectionTransform {
        var transform = ProjectionTransform()
        transform.m11 = rows[0][0]
        transform.m12 = rows[0][1]
        transform.m13 = rows[0][2]
        transform.m21 = rows[1][0]
        transform.m22 = rows[1][1]
        transform.m23 = rows[1][2]
        transform.m31 = rows[2][0]
        transform.m32 = rows[2][1]
        transform.m33 = rows[2][2]
        return transform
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
/// it). On the coast the sky's piece stands behind the ground, and nothing is masked.
struct SceneDrawnLightBackdrop: View {
    let layout: PlaceholderLayout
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
    /// The coast in place of the sky's wash and the hill, or nil.
    var coast: SceneDrawnLightCoast? = nil
    /// The ground that goes back under him in place of the coast's path and grass, or nil. Drawn on the coast only.
    var ground: SceneDrawnGroundView? = nil

    var body: some View {
        let size: CGSize = layout.size
        ZStack(alignment: .topLeading) {
            if let coast {
                onTheCoast(coast)
            } else {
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
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// The scene Home's order (`WatercolorCoast`), all of it behind him: the grass too, which stands before him there. On a ground that goes
    /// back under him the grass is in the strip, so his pool of shadow lies over both.
    @ViewBuilder
    private func onTheCoast(_ coast: SceneDrawnLightCoast) -> some View {
        coast.bay
        if let weather = visibleWeather {
            pieces(weather)
        }
        coast.dunes
        if let ground {
            ground.changesAtOnce()
            pathShadow.changesAtOnce()
        } else {
            coast.path
            if let dashes = coast.dashes {
                line(SceneColor(hex: dashes.ink), opacity: dashes.strength)
            }
            pathShadow
            coast.grass
        }
    }

    @ViewBuilder
    private var pathShadow: some View {
        if let shadow {
            WatercolorPathShadow(pool: shadow.pool.onPath, placement: shadow.placement, layout: layout)
        }
    }

    /// One ink (the palette paints no sky colour at all).
    private var monochrome: Bool { palette.skyTop == nil }
    /// The night's art from the middle of dusk (`SceneDaylight.paintsNight`); the painted scene fades it in.
    private var night: Bool { daylight.paintsNight }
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
        let area: Path = WatercolorBackdrop.groundArea(layout)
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
    /// (`WatercolorGroundShadow`: turned to the slope, its ground line on the line), cut to the ground under it; its pigment
    /// multiplied by the hill's colour (`hillTint`) and laid plainly, one still picture with no blend. Nothing where the palette
    /// fills no hill or the sprite cannot be read.
    @ViewBuilder
    private func pool(_ shadow: SceneDrawnLightShadow) -> some View {
        let pool: FigureGroundShadow = shadow.pool
        if pool.opacity > 0, pool.length > 0, pool.depth > 0, let tint = hillTint, let sprite = WatercolorArt.image("shadow") {
            let placement: FigurePlacement = shadow.placement
            let layout: PlaceholderLayout = layout
            let frame: CGRect = WatercolorGroundShadow.frame(of: pool, placement: placement, layout: layout)
            let image = Image(decorative: sprite, scale: 1).interpolation(.high)
            let multiply: Color = tint.color
            Canvas { context, _ in
                WatercolorGroundShadow.draw(
                    pool, sprite: image, placement: placement, layout: layout, origin: frame.origin, tint: multiply, in: &context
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

    /// The ground line and the projection's dashes and end dot, as the painted scene draws them (`WatercolorBackdrop`).
    private var lines: some View {
        ZStack(alignment: .topLeading) {
            groundLine
            if let projected = parameters.projectedPosition {
                projection(to: projected)
            }
        }
    }

    /// The ground line in pencil (ink in one ink, dashed in a sketch).
    private var groundLine: some View {
        let pencil: SceneColor = palette.paintsWash ? WatercolorArt.Daylight.pencil(daylight) : WatercolorArt.pencil(dark: dark)
        return line(monochrome ? palette.line : pencil, opacity: palette.lineOpacity * (monochrome ? 1 : WatercolorArt.pencilOpacity))
    }

    /// The line he walks on, dashed where the road is not known.
    private func line(_ color: SceneColor, opacity: Double) -> some View {
        let dashed: Bool = parameters.sketch.contains(.dashedGround)
        let plainWidth: CGFloat = monochrome ? SceneTheme.strokeWidth : WatercolorArt.pencilWidth
        let width: CGFloat = dashed ? SceneTheme.sketchStrokeWidth : plainWidth
        let style = StrokeStyle(
            lineWidth: width, lineCap: .round, lineJoin: .round, dash: dashed ? SceneTheme.dashedGroundPattern : []
        )
        var ground = Path()
        ground.addLines(layout.groundPolyline)
        return ground.stroke(color.color.opacity(opacity), style: style)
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

    /// The sky's pieces for `weather`, back to front (`WatercolorSky`), clear of the grass along the coast's path.
    private func pieces(_ weather: Weather) -> some View {
        let pieces: [SkyPiece] = WatercolorSky.pieces(
            weather, in: layout, at: layout.weatherPlaceOverGrass(figureAt: parameters.position)
        )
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
                art(.moon, in: piece.rect, night: true)
                    .opacity(daylight.moon)
            }
        case .cloud, .rainCloud, .rain:
            art(piece.art, in: piece.rect, isMirrored: piece.isMirrored, night: night)
        }
    }

    /// One piece's art in `rect`, turned over left for right if `isMirrored`: its picture (the night's where `night`), and in one ink an
    /// ink silhouette of the appearance's art, the moon's always the night's (`WatercolorBackdrop`).
    @ViewBuilder
    private func art(_ art: SkyPiece.Art, in rect: CGRect, isMirrored: Bool = false, night: Bool) -> some View {
        if let image = WatercolorArt.image(art.rawValue, dark: monochrome ? dark || art == .moon : night) {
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
            .scaleEffect(x: isMirrored ? -1 : 1)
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
}
