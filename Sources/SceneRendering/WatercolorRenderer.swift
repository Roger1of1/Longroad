import SceneEngine
import SwiftUI

/// The watercolor renderer (UI decision D-UI-13, 24 October 2026: the picture follows the illustrator's painting): her
/// figure on a hill, under a sky, sun, cloud and rain painted in the same manner (`WatercolorArt`).
///
/// - Geometry is the placeholder's (`PlaceholderLayout`): the slope at its tier's screen angle, the figure's ground point on
///   the line at u, the projection to û, the weather in the half of the sky the figure is not in. Which parts show and their
///   colours follow `PlaceholderPalette`. Only the drawing differs, so both renderers read every parameter the same way.
/// - The figure is the illustrator's 20 parts in a pose from `poseSource` (`FigurePoseSources.current`: the skeleton's walk,
///   the PSD's drawn pose for the other postures), drawn strip by strip (`WatercolorFigure`); the source reads posture, body
///   and spirit.
/// - Limb animation (ruling R-P6-6): with `context.animatesLimbs` the figure layer drives its own clock and asks the pose source
///   for every frame, and a walking segment travels along the line; after a focus session's end (`context.focusEnd`) the
///   walking figure stretches first. Widgets and Reduce Motion draw the settled still pose.
/// - The light follows the local time of day (UI decision D-UI-17, `context.daylight`): a painted picture is drawn in the day's
///   or the night's colours whatever the appearance (`SceneTheme.picture`, `WatercolorBackdrop`), and the figure takes the
///   light's colour (`WatercolorArt.Daylight.figure`: white by day, so the day's figure is exactly the painting).
/// - Under the figure, on a painted ground, lies a pool of the hill's own pigment (picture 2: `FigureGroundShadow`,
///   `WatercolorGroundShadow`), from each frame's pose and the light (`WatercolorPictureLife`).
/// - Where the environment names a coast (`sceneCoast`, with the drawn figure's frames; D-UI-27, 25 December 2026: the scene Home and
///   the pages' headers), it takes the place of the sky's wash and the hill (`WatercolorCoast`) in every picture that paints anything;
///   the figure's layer draws it, for the road goes back by what his shoe covers.
/// - When the art cannot be read (`WatercolorArt.isAvailable`), `SceneRendererRegistry` draws the placeholder instead.
struct WatercolorRenderer: SceneRenderer {
    var kind: SceneRendererKind { .watercolor }
    var poseSource: any FigurePoseSource = FigurePoseSources.current

    /// Whether this renderer's own clock drives the picture: only the context's flag (app screen true; widgets and Reduce
    /// Motion false), as for the placeholder.
    static func drivesLimbClock(in context: SceneRenderContext) -> Bool {
        context.animatesLimbs
    }

    @MainActor
    func scene(for parameters: SceneParameters, in context: SceneRenderContext, theme: SceneTheme) -> WatercolorSceneView {
        WatercolorSceneView(parameters: parameters, context: context, theme: theme, poseSource: poseSource)
    }
}

/// The watercolor picture: backdrop (sky, hill, line, projection, weather, focus track) and figure, each by `context.layers`.
struct WatercolorSceneView: View {
    let parameters: SceneParameters
    let context: SceneRenderContext
    let theme: SceneTheme
    var poseSource: any FigurePoseSource = FigurePoseSources.current
    /// When this picture appeared: the living sky's clock starts there (`SkyLife`), at its rest phase.
    @State private var skyStart = Date()
    /// What this picture's drawn figure plays and how far its road has gone, unless the host keeps it (`sceneFigurePlayer`).
    @State private var ownPlayer = SceneFigurePlayer()

    @Environment(\.sceneFigurePlayer) private var givenPlayer
    @Environment(\.sceneFigureFrames) private var figureFrames
    @Environment(\.sceneCoast) private var sceneCoast
    @Environment(\.sceneCoastTower) private var coastTower

    private var player: SceneFigurePlayer { givenPlayer ?? ownPlayer }

    var body: some View {
        GeometryReader { proxy in
            let layout = PlaceholderLayout(
                size: proxy.size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets,
                composition: context.composition, screenBottomInset: context.screenBottomInset
            )
            let picture: SceneTheme = SceneTheme.picture(
                theme, parameters: parameters, monochrome: context.drawsMonochrome, daylight: context.daylight
            )
            let palette = PlaceholderPalette(theme: picture, parameters: parameters, monochrome: context.drawsMonochrome)
            let still: WatercolorCoast? = drawnCoast(layout: layout, palette: palette)
            // The sky's piece keeps to the half the figure is not in; when the figure crosses the middle it dissolves to the other
            // half (`WeatherPlaceDissolve`), and the figure's pool of shadow turns with it.
            WeatherPlaceClock(
                side: Double(layout.weatherPlace(figureAt: parameters.position).side), animates: context.animatesLimbs
            ) { placeBlend in
                ZStack(alignment: .topLeading) {
                    let life = WatercolorPictureLife(
                        light: Self.figureLight(parameters: parameters, palette: palette, daylight: context.daylight),
                        ground: Self.ground(
                            parameters: parameters, layout: layout, palette: palette, daylight: context.daylight, placeBlend: placeBlend
                        )
                    )
                    let backdrop = WatercolorBackdrop(
                        parameters: parameters, layout: layout, palette: palette, theme: theme, daylight: context.daylight,
                        fillsBlankSky: !(context.sketchesOnPage && !palette.paintsWash), placeBlend: placeBlend,
                        skyStart: context.animatesLimbs ? skyStart : nil
                    )
                    let coast: WatercolorCoast? = still?.under(backdrop)
                    if let coast, !context.layers.contains(.figure) {
                        coast.behind(gone: 0)
                        coast.before(gone: 0)
                    }
                    if context.layers.contains(.backdrop), coast == nil {
                        backdrop
                        if layout.showsGround, let timer = context.focusTimer {
                            PlaceholderTimerTrack(timer: timer, anchor: parameters.position, layout: layout, color: palette.track)
                        }
                        if !context.layers.contains(.figure) {
                            // The backdrop drawn alone (a widget lays the figure over it as a second view): the pool belongs to the
                            // ground, so it is drawn here, under the still the figure layer will draw.
                            life.shadow(
                                under: poseSource.pose(for: FigurePoseRequest(parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: nil)),
                                at: parameters.position, layout: layout, body: nil
                            )
                        }
                    }
                    if context.layers.contains(.figure) {
                        WatercolorFigureLayer(
                            parameters: parameters,
                            drivesLimbClock: WatercolorRenderer.drivesLimbClock(in: context),
                            travel: context.focusTimer?.travel,
                            focusEnd: context.focusEnd,
                            layout: layout,
                            theme: picture,
                            silhouette: context.drawsMonochrome ? palette.figure : nil,
                            poseSource: poseSource,
                            player: player,
                            coast: coast,
                            // The figure drawn alone (a widget's second view, a test's figure layer) leaves the pool to the backdrop.
                            life: context.layers.contains(.backdrop) ? life : WatercolorPictureLife(light: life.light)
                        )
                    }
                }

            }
            .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        }
    }

    /// The coast in this picture, or nil where the sky and the hill are painted as ever: without a coast, for a figure that is not the
    /// drawn frames' (only his drawings know the ground they cover), in one ink, for a full sketch (pencil on the page), for the figure
    /// alone, and when its art cannot be read.
    private func drawnCoast(layout: PlaceholderLayout, palette: PlaceholderPalette) -> WatercolorCoast? {
        guard let sceneCoast, layout.showsGround, palette.paintsWash, !context.drawsMonochrome, context.layers.contains(.backdrop),
              figureFrames != nil || !context.layers.contains(.figure)
        else { return nil }
        let daylight: SceneDaylight = context.daylight
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        let knowsRoad: Bool = !parameters.sketch.contains(.dashedGround)
        let light = SceneCoastLight(weather: weather, knowsRoad: knowsRoad, night: daylight.night)
        let place = SceneCoastLayout(
            table: sceneCoast.table, layout: layout, position: parameters.position, began: player.began(at: parameters.position),
            tower: coastTower
        )
        guard let pictures = sceneCoast.pictures(in: light, of: place, changes: daylight.isTwilight) else { return nil }
        let chalk: SceneColor = WatercolorArt.pencil(dark: true)
        return WatercolorCoast(
            place: place,
            pictures: pictures,
            size: layout.size,
            daylight: daylight,
            glow: WatercolorArt.Daylight.glowAmount(daylight, under: weather),
            dashes: knowsRoad ? nil : WatercolorArt.Daylight.pencil(daylight),
            line: layout.groundY(at: 0),
            track: context.focusTimer.map {
                PlaceholderTimerTrack(timer: $0, anchor: parameters.position, layout: layout, color: chalk)
            }
        )
    }

    /// The light the figure's ground shadow is seen in, or nil where there is no pool: only on a painted ground (not a dashed
    /// one, not in monochrome), under a figure that is painted too (a sketched figure is pencil: it casts none), in a family
    /// with a ground.
    static func ground(
        parameters: SceneParameters, layout: PlaceholderLayout, palette: PlaceholderPalette, daylight: SceneDaylight,
        placeBlend: Double
    ) -> FigureGroundShadow.Light? {
        guard layout.showsGround, palette.groundFill != nil, !parameters.sketch.contains(.figureSketch) else { return nil }
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        return FigureGroundShadow.Light(
            side: placeBlend, glow: daylight.glow, night: daylight.night,
            weather: weather
        )
    }

    /// The figure's light: the time of day's in a painted picture (its glow muted under cloud and rain), white (none) in a
    /// sketch and in monochrome.
    static func figureLight(parameters: SceneParameters, palette: PlaceholderPalette, daylight: SceneDaylight) -> SceneColor {
        guard palette.paintsWash else { return .white }
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        return WatercolorArt.Daylight.figure(daylight, under: weather)
    }
}
