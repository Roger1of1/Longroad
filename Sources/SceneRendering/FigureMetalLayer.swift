import FigureRig
import SceneEngine
import SwiftUI

/// What the Metal path draws, besides the time: the inputs of `WatercolorFigureLayer`'s moving frame, so that a frame at scene
/// time `t` is the figure the `Canvas` path would draw at `t` (the same request, the same placement), and where its layer goes.
/// Pure arithmetic on the scene's own types; Equatable, so the view knows when its inputs changed (a pose that held is drawn
/// again then).
struct FigureMetalScene: Equatable {
    let parameters: SceneParameters
    let layout: PlaceholderLayout
    let travel: SceneFocusTimer.Travel?
    /// When the last focus session ended (s since the reference date), for the stretch after it.
    let focusEnd: Double?
    let actions: FigureActions?
    /// DEBUG: when a posture's clips stop (`FigurePoseRequest.postureFreezeAt`), or nil.
    let postureFreezeAt: Double?
    /// The picture the figure is drawn in (`FigurePoseRequest.picture`), or nil.
    let picture: FigurePicture?
    /// The layer's rect in the scene (points): everywhere the figure can draw (`PlaceholderLayout.figureReach`), grown to whole
    /// device pixels so that the drawable is exactly the layer's size.
    let reach: CGRect

    init(
        parameters: SceneParameters, layout: PlaceholderLayout, travel: SceneFocusTimer.Travel?, focusEnd: Date?,
        actions: FigureActions?, pixelsPerPoint: CGFloat, postureFreezeAt: Double? = nil, picture: FigurePicture? = nil
    ) {
        self.picture = picture
        self.parameters = parameters
        self.layout = layout
        self.travel = travel
        self.focusEnd = focusEnd?.timeIntervalSinceReferenceDate
        self.actions = actions
        self.postureFreezeAt = postureFreezeAt
        reach = Self.pixelAligned(layout.figureReach(at: parameters.position, travel: travel), pixelsPerPoint: pixelsPerPoint)
    }

    /// `rect` grown outward to whole pixels at `pixelsPerPoint`.
    static func pixelAligned(_ rect: CGRect, pixelsPerPoint: CGFloat) -> CGRect {
        let scale: CGFloat = pixelsPerPoint > 0 && pixelsPerPoint.isFinite ? pixelsPerPoint : 1
        let minX: CGFloat = (rect.minX * scale).rounded(.down) / scale
        let minY: CGFloat = (rect.minY * scale).rounded(.down) / scale
        let maxX: CGFloat = (rect.maxX * scale).rounded(.up) / scale
        let maxY: CGFloat = (rect.maxY * scale).rounded(.up) / scale
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// Whether the figure moves along the ground at or after scene time `time` (a walking segment that has not ended): its frames
    /// never hold then (`FigureHold`, the `Canvas` clock's rule).
    func travels(at time: Double) -> Bool {
        FigureHold.travels(showsGround: layout.showsGround, travel: travel, at: Date(timeIntervalSinceReferenceDate: time))
    }

    /// Whether the frame posed at scene time `time` may be held (`FigureHold.mayStop`): its pose `settled` and the figure does not
    /// travel.
    func mayStop(settled: Bool, at time: Double) -> Bool {
        FigureHold.mayStop(settled: settled, showsGround: layout.showsGround, travel: travel, at: Date(timeIntervalSinceReferenceDate: time))
    }

    /// The figure's position along the line at scene time `time` (`WatercolorFigureLayer.position(at:)`).
    func position(at time: Double) -> Double {
        guard layout.showsGround, let travel else { return parameters.position }
        return travel.position(at: Date(timeIntervalSinceReferenceDate: time))
    }

    /// The pose request of the frame at scene time `time` (`WatercolorFigureLayer.figure(at:time:)`'s).
    func request(at time: Double) -> FigurePoseRequest {
        FigurePoseRequest(
            parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: time, focusEnd: focusEnd, travels: travels(at: time),
            actions: actions, postureFreezeAt: postureFreezeAt, picture: picture
        )
    }

    /// Figure space to the layer's points at scene time `time`: the scene's placement, from the layer's top-left corner.
    func placement(at time: Double) -> FigurePlacement {
        FigurePlacement.scene(layout, at: position(at: time)).relative(to: reach.origin)
    }

    /// Figure space to clip space for a drawable of `width` × `height` pixels covering the layer.
    func clipTransform(at time: Double, width: Int, height: Int) -> FigureClipTransform {
        let map: RigAffine = placement(at: time).map
        let sx: Double = reach.width > 0 ? Double(width) / Double(reach.width) : 0
        let sy: Double = reach.height > 0 ? Double(height) / Double(reach.height) : 0
        let pixels = RigAffine(a: map.a * sx, b: map.b * sy, c: map.c * sx, d: map.d * sy, tx: map.tx * sx, ty: map.ty * sy)
        return FigureClipTransform(pixels, width: Double(width), height: Double(height))
    }

    /// The drawable's size (pixels) for the layer at `pixelsPerPoint`.
    func drawableSize(pixelsPerPoint: CGFloat) -> (width: Int, height: Int) {
        let scale: CGFloat = pixelsPerPoint > 0 && pixelsPerPoint.isFinite ? pixelsPerPoint : 1
        return (max(1, Int((reach.width * scale).rounded())), max(1, Int((reach.height * scale).rounded())))
    }
}

/// The app screen's moving figure drawn by Metal (the DEBUG switch `-DVFigureRenderer metal`, `SceneFigureRenderer`; the GPU mesh
/// plan's phase P2), in place of `SceneAnimationClock` and the `Canvas`: a `CAMetalLayer` over the figure's reach driven by its own
/// display link (`FigureMetalView`), with the figure's anchor (`.sceneFigureAnchor()`) where the figure stands at this update.
/// The pause rules are `SceneAnimationClock`'s, read here the same way (the scene phase, the host's `sceneAnimationPaused`, the
/// scroll view's sight through `SceneViewport`), plus the view's own (`FigurePlaybackGate`). The `TimelineView` is never made
/// alongside it.
///
/// `WatercolorFigureLayer` chooses it (`draws(...)`) only for the moving, opaque, coloured figure without a book, on a device
/// with Metal and UIKit, from a pose source that gives mesh frames; anything else stays on `Canvas`. If the renderer cannot be
/// made (`FigureMetalRenderer.isUnavailable`), it draws `fallback`, the `Canvas` path, instead of a blank figure.
struct FigureMetalLayer: View {
    let scene: FigureMetalScene
    let poseSource: any FigureMeshPoseSource
    /// The drawn figure's bounds at this update's position (scene points), for the anchor.
    let anchor: CGRect
    /// The `Canvas` path, drawn instead when the renderer cannot be made.
    let fallback: () -> AnyView

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.sceneAnimationPaused) private var hostPaused
    @Environment(\.sceneFrameLog) private var frameLog
    /// Low Power Mode and heat (`SceneEnergy`): the display link's rate.
    @Environment(\.sceneEnergy) private var energy
    /// Some of the reach lies where the scroll view shows its content, or there is no scroll view.
    @State private var inViewport = true
    /// The renderer could not be made (the view said so): `fallback` instead.
    @State private var unavailable = false

    /// The Metal path for `WatercolorFigureLayer`'s moving figure, or nil when it stays on `Canvas` (`draws(...)`). The anchor is
    /// where the figure stands at this update (a walking segment's travel moves it between updates: the widget, which reads the
    /// anchor, never draws this path).
    init?(
        renderer: SceneFigureRenderer, parameters: SceneParameters, layout: PlaceholderLayout, travel: SceneFocusTimer.Travel?,
        focusEnd: Date?, actions: FigureActions?, silhouette: SceneColor?, poseSource: any FigurePoseSource, displayScale: CGFloat,
        postureFreezeAt: Double? = nil, picture: FigurePicture? = nil, fallback: @escaping () -> AnyView = { AnyView(EmptyView()) }
    ) {
        // The Release build's path, and every build's without the DEBUG switch: the first test, nothing else is computed.
        guard renderer == .metal else { return nil }
        guard Self.draws(
            renderer: renderer, drivesLimbClock: true, style: WatercolorFigureStyle(parameters: parameters), silhouette: silhouette,
            poseSource: poseSource
        ), let meshSource = poseSource as? any FigureMeshPoseSource else { return nil }
        let scene = FigureMetalScene(
            parameters: parameters, layout: layout, travel: travel, focusEnd: focusEnd, actions: actions, pixelsPerPoint: displayScale,
            postureFreezeAt: postureFreezeAt, picture: picture
        )
        self.scene = scene
        self.poseSource = meshSource
        self.fallback = fallback
        let placement: FigurePlacement = FigurePlacement.scene(layout, at: scene.position(at: Date().timeIntervalSinceReferenceDate))
        anchor = placement.rect(FigurePartArt.restBounds)
    }

    /// Whether the Metal path draws this figure: it wants to (`wants`) and the platform can (`isAvailable`).
    static func draws(
        renderer: SceneFigureRenderer, drivesLimbClock: Bool, style: WatercolorFigureStyle, silhouette: SceneColor?,
        poseSource: any FigurePoseSource
    ) -> Bool {
        wants(renderer: renderer, drivesLimbClock: drivesLimbClock, style: style, silhouette: silhouette, poseSource: poseSource)
            && isAvailable
    }

    /// Whether the figure is one the Metal path draws: the switch is `metal`, the figure moves (`drivesLimbClock`), it is drawn
    /// opaque and in colour without a book (`style`, `silhouette`), and the pose source gives mesh frames. Every other figure
    /// (widgets, Reduce Motion, sketches, silhouettes, the reading book, stills) stays on `Canvas`.
    static func wants(
        renderer: SceneFigureRenderer, drivesLimbClock: Bool, style: WatercolorFigureStyle, silhouette: SceneColor?,
        poseSource: any FigurePoseSource
    ) -> Bool {
        renderer == .metal && drivesLimbClock && silhouette == nil && !style.isSketch && !style.holdsBook && style.layerOpacity >= 1
            && poseSource is any FigureMeshPoseSource
    }

    /// Whether this platform can host the Metal view (an iPhone or iPad with Metal; never macOS, where SceneRendering only runs
    /// its tests), and the renderer has not failed to be made in this process.
    static var isAvailable: Bool {
        #if canImport(UIKit) && canImport(Metal)
        FigureMetalRenderer.isSupported && !FigureMetalRenderer.isUnavailable
        #else
        false
        #endif
    }

    var body: some View {
        if unavailable {
            fallback()
        } else {
            metalLayer
        }
    }

    /// The layer over the reach, and the figure's anchor.
    private var metalLayer: some View {
        let reach: CGRect = scene.reach
        return ZStack(alignment: .topLeading) {
            metalView
                .frame(width: reach.width, height: reach.height)
                .position(x: reach.midX, y: reach.midY)
            Color.clear
                .frame(width: anchor.width, height: anchor.height)
                .sceneFigureAnchor()
                .position(x: anchor.midX, y: anchor.midY)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: Bool.self) { proxy in
            let viewport: CGRect? = SceneViewport.viewport(
                scrollBounds: proxy.bounds(of: .scrollView), windowTop: -proxy.frame(in: .global).minY
            )
            return SceneViewport.shows(reach, in: viewport)
        } action: { shows in
            inViewport = shows
        }
    }

    @ViewBuilder
    private var metalView: some View {
        #if canImport(UIKit) && canImport(Metal)
        FigureMetalView(
            scene: scene, poseSource: poseSource, isActive: scenePhase == .active, isCovered: hostPaused, isInViewport: inViewport,
            frameRate: energy.frameRate, frameLog: frameLog, onUnavailable: { unavailable = true }
        )
        .allowsHitTesting(false)
        #else
        Color.clear
        #endif
    }
}
