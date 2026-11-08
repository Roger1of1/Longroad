#if canImport(UIKit) && canImport(Metal)
import FigureRig
import Foundation
import Metal
import QuartzCore
import SwiftUI
import UIKit
import os

/// The Metal path's view (the GPU mesh plan, "Frame pacing: a display link with the cap kept"; phase P2): a `UIView` whose layer
/// is a `CAMetalLayer` over the figure's reach, drawn on a `CADisplayLink` by `FigureMetalPlayer`. It takes no touches and is not
/// an accessibility element: the picture above it is one labelled element, and Home's locked picture is a button.
struct FigureMetalView: UIViewRepresentable {
    let scene: FigureMetalScene
    let poseSource: any FigureMeshPoseSource
    /// `scenePhase == .active`.
    let isActive: Bool
    /// The host hides the picture (`sceneAnimationPaused`).
    let isCovered: Bool
    /// Some of the reach lies in the scroll view's sight (`SceneViewport`).
    let isInViewport: Bool
    /// What the device's power and heat allow (`SceneEnergy.frameRate`): 30 or 15 frames a second, or none.
    let frameRate: SceneEnergy.FrameRate
    let frameLog: SceneFrameLog?
    /// Called once if the renderer cannot be made (`FigureMetalRenderer.prepared()` gave nil): the layer falls back to `Canvas`.
    let onUnavailable: @MainActor () -> Void

    func makeCoordinator() -> FigureMetalPlayer {
        FigureMetalPlayer()
    }

    func makeUIView(context: Context) -> FigureMetalHostView {
        let view = FigureMetalHostView(frame: .zero)
        context.coordinator.attach(view)
        update(context.coordinator)
        return view
    }

    func updateUIView(_ view: FigureMetalHostView, context: Context) {
        update(context.coordinator)
    }

    private func update(_ player: FigureMetalPlayer) {
        player.update(
            scene: scene, poseSource: poseSource, isActive: isActive, isCovered: isCovered, isInViewport: isInViewport,
            frameRate: frameRate, frameLog: frameLog, onUnavailable: onUnavailable
        )
    }

    static func dismantleUIView(_ view: FigureMetalHostView, coordinator: FigureMetalPlayer) {
        coordinator.stop()
    }
}

/// A `UIView` backed by a `CAMetalLayer`: transparent, its drawable as large as its bounds in device pixels, telling its owner
/// when it enters or leaves a window and when its size changes.
final class FigureMetalHostView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }

    /// Its layer (the class's own layer type).
    var metalLayer: CAMetalLayer? { layer as? CAMetalLayer }
    /// Called with whether the view is now in a window.
    var windowChanged: ((Bool) -> Void)?
    /// Called after the drawable's size changed.
    var resized: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isOpaque = false
        backgroundColor = .clear
        isAccessibilityElement = false
        if let layer = metalLayer {
            layer.pixelFormat = FigureMetalRenderer.pixelFormat
            layer.framebufferOnly = true
            layer.isOpaque = false
            // The encoded values are sRGB, as the images and `Canvas` are (the plan's risk 2).
            layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
            layer.maximumDrawableCount = 3
            // Presented on its own, not in Core Animation's transaction (the plan's risk 3): scrolling moves the layer as a whole.
            layer.presentsWithTransaction = false
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("FigureMetalHostView is made in code")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // A layer-backed view of its own draws at 1x unless told the display's scale.
        let displayScale: CGFloat = traitCollection.displayScale
        if window != nil, displayScale > 0 { contentScaleFactor = displayScale }
        updateDrawableSize()
        windowChanged?(window != nil)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateDrawableSize()
    }

    /// Bounds × scale, in whole pixels (the scene's reach is already on the pixel grid).
    private func updateDrawableSize() {
        guard let layer = metalLayer else { return }
        let scale: CGFloat = contentScaleFactor
        layer.contentsScale = scale
        let size = CGSize(width: max(1, (bounds.width * scale).rounded()), height: max(1, (bounds.height * scale).rounded()))
        if layer.drawableSize != size {
            layer.drawableSize = size
            resized?()
        }
    }
}

/// Runs the Metal path's frames: a `CADisplayLink` on the main run loop (`.common` modes, so it keeps going while a finger
/// scrolls Home) asking for Roger's 30 fps cap (`FigurePlayback.FrameRate.exactly(30)` as `preferredFrameRateRange`), or 15 under Low
/// Power Mode or when seriously hot (`SceneEnergy`, `rate(for:)`); each
/// callback poses the figure at the frame's `targetTimestamp` mapped onto the scene clock (`FigurePlaybackClock`: monotonic,
/// anchored afresh at each resume), builds its mesh frame from the pose source, and has the renderer draw and present it, the
/// presented time going to the frame log. The link runs only while `FigurePlaybackGate` says so: the app active, the picture
/// uncovered and in sight, the view in a window, the renderer ready (made off the main thread on first use, `prepared()`), and
/// the last frame not holding (a pose that does not change with time is drawn once, by the `Canvas` clock's rule: the pose
/// source's `isSettled` and a segment that has ended; the link starts again when the scene's inputs change, and its first frame
/// then carries `resumesHold`, as `SceneAnimationClock`'s does, so a posture change blends from the held pose). It is invalidated when SwiftUI dismantles the view. Signposts (`SceneRenderingSignposts.figure`: "pose", "encode") mark
/// each frame's work for Instruments.
@MainActor
final class FigureMetalPlayer: NSObject {
    /// Roger's cap (D-UI-16), the same as `SceneAnimationClock`'s minimum interval.
    static let frameRate = FigurePlayback.FrameRate.exactly(Float((1 / SceneRenderingConstants.Animation.minimumFrameInterval).rounded()))

    /// The link's request for `rate`: exactly 30 or 15 frames a second (`SceneEnergy.FrameRate.minimumInterval`), nil for the still.
    static func rate(for rate: SceneEnergy.FrameRate) -> FigurePlayback.FrameRate? {
        rate.minimumInterval.map { FigurePlayback.FrameRate.exactly(Float((1 / $0).rounded())) }
    }

    private weak var view: FigureMetalHostView?
    private var link: CADisplayLink?
    private var renderer: FigureMetalRenderer?
    private var preparing: Task<Void, Never>?
    private var scene: FigureMetalScene?
    private var poseSource: (any FigureMeshPoseSource)?
    private var frameLog: SceneFrameLog?
    /// Tells the layer the renderer could not be made.
    private var onUnavailable: (@MainActor () -> Void)?
    private var clock = FigurePlaybackClock()
    private var gate = FigurePlaybackGate()
    private var redraw = FigureRedraw<FigureMetalFrameKey>()
    private var stopped = false
    /// The rate asked of the link (`SceneEnergy`).
    private var energyRate: SceneEnergy.FrameRate = .full
    /// The next frame follows a frame held in sight (`FigurePlaybackGate.resumesHold`).
    private var resumesHold = false

    /// Takes over `view`: its window and size changes, the display link (paused until the gate opens) and the renderer's first-use
    /// work.
    func attach(_ view: FigureMetalHostView) {
        self.view = view
        view.windowChanged = { [weak self] inWindow in
            guard let self else { return }
            // Back in a window, the layer may have let its contents go: one fresh frame, whatever it is.
            if inWindow { self.redraw.forget() }
            self.change { gate in
                gate.isInWindow = inWindow
                if inWindow { gate.holds = false }
            }
        }
        view.resized = { [weak self] in
            guard let self else { return }
            self.redraw.forget()
            self.change { $0.holds = false }
        }
        link = Self.makeLink(target: FigureMetalLinkTarget(player: self))
        applyRate()
        link?.isPaused = true
        link?.add(to: .main, forMode: .common)
        preparing = Task { [weak self] in
            let renderer: FigureMetalRenderer? = await FigureMetalRenderer.prepared()
            guard let self, !self.stopped else { return }
            self.renderer = renderer
            self.view?.metalLayer?.device = renderer?.device
            if renderer == nil { self.onUnavailable?() }
            if let renderer, self.frameLog != nil {
                let ms: String = String(format: "%.1f", renderer.preparationSeconds * 1000)
                print("[frame-log metal] renderer ready: \(ms) ms of first-use work off the main thread")
            }
            self.change { $0.isReady = renderer != nil }
        }
    }

    /// The scene's inputs at a SwiftUI update: a change draws again (a frame that held is drawn anew).
    func update(
        scene: FigureMetalScene, poseSource: any FigureMeshPoseSource, isActive: Bool, isCovered: Bool, isInViewport: Bool,
        frameRate: SceneEnergy.FrameRate, frameLog: SceneFrameLog?, onUnavailable: @escaping @MainActor () -> Void
    ) {
        self.onUnavailable = onUnavailable
        if frameRate != energyRate {
            energyRate = frameRate
            applyRate()
        }
        let changed: Bool = scene != self.scene
        // Back from the background, the layer may have let its contents go: one fresh frame, whatever it is.
        let reactivated: Bool = isActive && !gate.isActive
        if reactivated { redraw.forget() }
        self.scene = scene
        self.poseSource = poseSource
        self.frameLog = frameLog
        change { gate in
            gate.isActive = isActive
            gate.isCovered = isCovered
            gate.isInViewport = isInViewport
            gate.isAnimating = frameRate.animates
            if changed || reactivated { gate.holds = false }
        }
    }

    /// Asks the link for the energy policy's rate (none for the still: the gate keeps the link paused then).
    private func applyRate() {
        guard let rate = Self.rate(for: energyRate) else { return }
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: rate.minimum, maximum: rate.maximum, preferred: rate.preferred)
    }

    /// Ends the link and drops the renderer's work (SwiftUI dismantled the view).
    func stop() {
        stopped = true
        link?.invalidate()
        link = nil
        preparing?.cancel()
        view?.windowChanged = nil
        view?.resized = nil
    }

    /// Applies a change to the gate: the link runs or pauses as it says, and the clock is anchored afresh when it starts again.
    private func change(_ edit: (inout FigurePlaybackGate) -> Void) {
        let old: FigurePlaybackGate = gate
        edit(&gate)
        if FigurePlaybackGate.resumes(from: old, to: gate) {
            clock.anchor(host: CACurrentMediaTime(), wall: Date().timeIntervalSinceReferenceDate)
        }
        if FigurePlaybackGate.resumesHold(from: old, to: gate) { resumesHold = true }
        if !gate.runs && !gate.holds { resumesHold = false }
        link?.isPaused = !gate.runs
    }

    /// One display-link callback (from the link's target): the frame for `targetTimestamp`, drawn unless it is the frame already
    /// shown.
    fileprivate func step(_ link: CADisplayLink) {
        guard gate.runs, let view, let layer = view.metalLayer, let renderer, let scene, let poseSource else { return }
        let target: Double = link.targetTimestamp
        guard let time = clock.time(atTarget: target) else { return }
        let signposter: OSSignposter = SceneRenderingSignposts.figure
        let poseState = signposter.beginInterval("pose")
        var request: FigurePoseRequest = scene.request(at: time)
        request.resumesHold = resumesHold
        resumesHold = false
        let pose: FigureMeshPose? = poseSource.meshPose(for: request)
        let size = layer.drawableSize
        let transform: FigureClipTransform = scene.clipTransform(at: time, width: Int(size.width), height: Int(size.height))
        signposter.endInterval("pose", poseState)
        guard let pose else { return }
        let key = FigureMetalFrameKey(frame: pose.frame, transform: transform)
        if redraw.needsDraw(key) {
            let encodeState = signposter.beginInterval("encode")
            let log: SceneFrameLog? = frameLog
            let drawn: Bool = renderer.draw(pose.frame, transform: transform, in: layer) { presented in
                log?.recordPresented(date: time, target: target, presented: presented)
            }
            signposter.endInterval("encode", encodeState)
            if drawn { redraw.drew(key) }
            guard drawn else {
                // Posed but never drawn (no free vertex buffer, no drawable): the frame log counts it as dropped.
                log?.recordPresented(date: time, target: target, presented: 0)
                return
            }
        }
        if scene.mayStop(settled: pose.holds, at: time) {
            change { $0.holds = true }
        }
    }

    /// A display link calling `target`'s `step(_:)`. Without the Objective-C runtime (the Linux type-check) there is none.
    private static func makeLink(target: FigureMetalLinkTarget) -> CADisplayLink? {
        #if _runtime(_ObjC)
        CADisplayLink(target: target, selector: #selector(FigureMetalLinkTarget.step(_:)))
        #else
        nil
        #endif
    }
}

/// The display link's target: the link retains its target, so this holds the player weakly and the player can go when SwiftUI
/// lets it go.
private final class FigureMetalLinkTarget: NSObject {
    weak var player: FigureMetalPlayer?

    init(player: FigureMetalPlayer) {
        self.player = player
    }

    #if _runtime(_ObjC)
    @MainActor @objc func step(_ link: CADisplayLink) {
        player?.step(link)
    }
    #endif
}

/// What a drawn frame depends on: the mesh frame and where it goes. Equal keys draw the same picture.
struct FigureMetalFrameKey: Equatable, Sendable {
    let frame: FigureMeshFrame
    let transform: FigureClipTransform
}
#endif
