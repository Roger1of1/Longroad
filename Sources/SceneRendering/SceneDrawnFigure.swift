import CoreGraphics
import FigureRig
import Foundation
import ImageIO
import SceneEngine
import SwiftUI

/// A drawn still of the figure, drawn instead of the rig's figure (D-UI-21, 16 November 2026: AI-made frames are allowed for the
/// figure's animation; the Home Screen prototype of 17 November 2026): one whole picture and where figure space lies in it.
///
/// Figure space is FigureRig's: one unit is one pixel of the illustrator's PSD, x forward, y down, its origin the ground point
/// under the standing hip. `pixelsPerUnit` is the image's pixels per figure unit, `originPixel` the image's pixel (from its
/// top-left corner, y down) at figure space's origin.
///
/// Set as the environment's `sceneDrawnFigure`, it replaces the figure's still (`WatercolorFigureLayer`: the widgets, Reduce
/// Motion, critical heat): its origin pixel lands where the rig figure's origin lands (`FigurePlacement.scene`: the ground point at
/// u, or the circular family's centred figure) at the reference's scale, whatever body `sceneFigureBody` names; it takes the
/// figure's light, is drawn in one ink from its alpha in monochrome (so `.widgetAccentable()` still separates it), colourless and
/// faded in a sketch, and at the figure's opacity, as the rig's figure is (`SceneDrawnFigureView`). The pool of ground shadow
/// under it is the rig's still's. Not drawn: the reading book (a drawing holds what it holds), and the slope (a drawing stands on
/// level ground, so on a hill one foot sinks a little and the other floats; the scene Home's frames carry a `slopeContact`
/// since 3 December 2026, and the drawn widget levels its ground instead, `SceneGroundLanding`). The moving figure (Home's clock) ignores it: a still
/// does not walk. Nil, the default, draws the rig's figure exactly as before. A `motion` (18 November 2026: the prototype
/// widget's timer-font clip) is drawn by the light picture (`SceneDrawnLightView`), treated as the still is (`SceneDrawnMotionView`:
/// colourless and faded in a sketch, at the figure's opacity); the painted scene draws the still whether or not the figure
/// carries one (20 November 2026, the outside review's W-9: the painted scene's moving path was never reached, the prototype
/// drawing the light picture wherever its figure moves).
public struct SceneDrawnFigure: Sendable {
    /// The picture, as SwiftUI draws it.
    let image: Image
    /// The picture's size (pixels).
    let pixelSize: CGSize
    public let pixelsPerUnit: Double
    public let originPixel: CGPoint
    /// A moving picture to draw instead of the still where it can be drawn (`Motion`; the prototype widget's loop, 18 November
    /// 2026); nil, the still.
    public var motion: Motion?
    /// How the picture stands on a slope (3 December 2026: the scene Home's drawn frames, their clip's
    /// `SceneFrameTable.Clip.ground`; `WatercolorFigureLayer` bends its low body to the slope); nil: as drawn, on level ground
    /// (the widgets' stills).
    public var slopeContact: SceneSlopeContact?

    /// `image` with its scale and origin; nil for an empty image or a scale or origin that is not a finite number (a scale must be
    /// positive).
    public init?(image: CGImage, pixelsPerUnit: Double, originPixel: CGPoint) {
        guard image.width > 0, image.height > 0, pixelsPerUnit.isFinite, pixelsPerUnit > 0,
              Double(originPixel.x).isFinite, Double(originPixel.y).isFinite
        else { return nil }
        self.image = Image(decorative: image, scale: 1)
        self.pixelSize = CGSize(width: image.width, height: image.height)
        self.pixelsPerUnit = pixelsPerUnit
        self.originPixel = originPixel
        self.motion = nil
        self.slopeContact = nil
    }

    /// A moving drawn figure (the drawn-figure widget prototype's clip, 18 November 2026): a view the host draws (its timer-font
    /// lanes), filling a picture of `pixelSize` pixels placed as a still is, its `originPixel` on the rig figure's origin at
    /// `pixelsPerUnit`. Drawn by `SceneDrawnLightView`, colourless and faded in a sketch as the still (`SceneDrawnMotionView`).
    public struct Motion: Sendable {
        let pixelSize: CGSize
        public let pixelsPerUnit: Double
        public let originPixel: CGPoint
        /// The ground levelled under the figure on a slope (3 December 2026, `SceneGroundLanding`: the clip's landing in the
        /// widget's table), which the light picture draws; nil: the ground line as it is.
        public let landing: SceneGroundLanding?
        /// The moving picture for a view of the given size (points).
        let content: @MainActor @Sendable (CGSize) -> AnyView

        /// Nil for an empty picture, or a scale or origin that is not a finite number (a scale must be positive).
        public init?(
            pixelSize: CGSize, pixelsPerUnit: Double, originPixel: CGPoint, landing: SceneGroundLanding? = nil,
            content: @escaping @MainActor @Sendable (CGSize) -> AnyView
        ) {
            guard Double(pixelSize.width) > 0, Double(pixelSize.height) > 0, Double(pixelSize.width).isFinite,
                  Double(pixelSize.height).isFinite, pixelsPerUnit.isFinite, pixelsPerUnit > 0, Double(originPixel.x).isFinite,
                  Double(originPixel.y).isFinite
            else { return nil }
            self.pixelSize = pixelSize
            self.pixelsPerUnit = pixelsPerUnit
            self.originPixel = originPixel
            self.landing = landing
            self.content = content
        }

        /// Where the picture lies in figure space, as `SceneDrawnFigure.figureRect`.
        var figureRect: RigRect {
            SceneDrawnFigure.figureRect(pixelSize: pixelSize, pixelsPerUnit: pixelsPerUnit, originPixel: originPixel)
        }
    }

    /// The picture in the image file at `url` (PNG), or nil when it cannot be read. Read once: the caller keeps the value, which
    /// holds the image, decoded when first drawn and cached by ImageIO from then on.
    public static func load(contentsOf url: URL, pixelsPerUnit: Double, originPixel: CGPoint) -> SceneDrawnFigure? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        return SceneDrawnFigure(image: cgImage, pixelsPerUnit: pixelsPerUnit, originPixel: originPixel)
    }

    /// Where the picture lies in figure space: its origin pixel at the origin, `pixelsPerUnit` pixels to a unit.
    var figureRect: RigRect {
        Self.figureRect(pixelSize: pixelSize, pixelsPerUnit: pixelsPerUnit, originPixel: originPixel)
    }

    /// A picture of `pixelSize` pixels in figure space: `originPixel` at the origin, `pixelsPerUnit` pixels to a unit.
    static func figureRect(pixelSize: CGSize, pixelsPerUnit: Double, originPixel: CGPoint) -> RigRect {
        let unit: Double = 1 / pixelsPerUnit
        let x: Double = -Double(originPixel.x) * unit
        let y: Double = -Double(originPixel.y) * unit
        return RigRect(x: x, y: y, width: Double(pixelSize.width) * unit, height: Double(pixelSize.height) * unit)
    }
}

/// The environment's drawn still, nil by default: the rig's figure.
struct SceneDrawnFigureKey: EnvironmentKey {
    static let defaultValue: SceneDrawnFigure? = nil
}

extension EnvironmentValues {
    /// A drawn still to draw instead of the figure's still (`SceneDrawnFigure`); nil, the rig's figure.
    public var sceneDrawnFigure: SceneDrawnFigure? {
        get { self[SceneDrawnFigureKey.self] }
        set { self[SceneDrawnFigureKey.self] = newValue }
    }
}

extension SceneParameters {
    /// The energy band the figure is drawn at (the packs' column, `RigPoseSource.energy(_:)`): the reading's band, steady when the
    /// reading is unknown; without a reading, the band whose vector the spirit is, else the nearest by eye brightness. What a drawn
    /// still is chosen by (WidgetCore's `DrawnFigureDrawing`), so it reads the energy the rig's figure plays.
    public var figureEnergyBand: SpiritBand {
        switch RigPoseSource.energy(self) {
        case .high: .high
        case .steady: .steady
        case .low: .low
        case .drained: .drained
        }
    }
}

/// A drawn figure's moving picture (`SceneDrawnFigure.Motion`) filling a view of `size` points: in one ink from its alpha where
/// `silhouette` is given, else as drawn. The light picture draws it (`SceneDrawnLightView`), with no silhouette: its figure layer
/// is `.widgetAccentable()`, so the tinted and clear Home Screens ink it as they ink the scene's figure.
///
/// Never inside a mask, an opacity, a saturation or any other group effect (20 November 2026; Roger, TestFlight 2056.2: the
/// motion test did not flicker, the prototype's seated loop did, "proto只有坐在地上围巾飘动但是还会闪"). The motion test draws its
/// lanes bare; the prototype wrapped them in `.mask { … }.opacity(α)` whenever the figure was faded (`figureOpacity` < 1, a wide
/// body-age range) or sketched, so every timer's change re-composited the whole group. The figure's opacity, a sketch's fade
/// included, is now a veil of the backdrop drawn over it (`SceneDrawnLightView`); a sketch's figure stays in colour.
struct SceneDrawnMotionView: View {
    let motion: SceneDrawnFigure.Motion
    let style: WatercolorFigureStyle
    let placement: FigurePlacement
    let size: CGSize
    let silhouette: SceneColor?

    var body: some View {
        let moving = motion.content(size)
            .frame(width: size.width, height: size.height)
        if let silhouette {
            Rectangle()
                .fill(silhouette.color)
                .mask { moving }
                .frame(width: size.width, height: size.height)
        } else {
            moving
        }
    }
}

/// A drawn still (`SceneDrawnFigure`) filling a view of `size` points, treated as `WatercolorFigure` treats the rig's figure: in one
/// ink from its alpha (`silhouette`: the Lock Screen and tinted widgets), colourless with the sketch's fade (a sketch), at the
/// figure's opacity. `placement` puts figure space into this view's points (the sketch's fade runs from the picture's top down to
/// the ground point).
struct SceneDrawnFigureView: View {
    let figure: SceneDrawnFigure
    let style: WatercolorFigureStyle
    let placement: FigurePlacement
    let size: CGSize
    let silhouette: SceneColor?

    var body: some View {
        let drawn = figure.image
            .resizable()
            .interpolation(.high)
            .antialiased(true)
            .frame(width: size.width, height: size.height)
        let inked = Group {
            if let silhouette {
                Rectangle()
                    .fill(silhouette.color)
                    .mask { drawn }
            } else if style.isSketch {
                drawn
                    .saturation(0)
            } else {
                drawn
            }
        }
        .frame(width: size.width, height: size.height)
        if style.isSketch || style.layerOpacity < 1 {
            inked
                .mask {
                    WatercolorFigure.fadeMask(sketch: style.isSketch, top: 0, ground: placement.origin.y, height: size.height)
                }
                .opacity(style.layerOpacity)
        } else {
            inked
        }
    }
}
