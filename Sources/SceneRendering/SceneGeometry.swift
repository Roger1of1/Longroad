import Foundation
import SceneEngine

/// Where the parts of a picture are, for a host that lays words or touches over it (product v3, 13 November 2026: the scene Home
/// keeps its text off the figure, stands the Notebook's handle under its feet, and opens the Energy page and today's age from the
/// sky's piece and the figure; until 1 December 2026 it also named each part with a note, D-UI-23). A pure value of Foundation
/// only: the same layout the renderer draws from (`PlaceholderLayout`), read for the composition in use, in the points of the
/// canvas `size` (the origin at its top left).
///
///     let geometry = SceneGeometry(size: proxy.size, parameters: parameters, context: .appFullScreen())
///     geometry.figureGround      // the figure's feet
///     geometry.skyRect           // where the sun, the moon, the cloud or the rain is
///
/// The figure's height is the child's drawn height times `figureHeightRatio` (the body's, `SceneFigureBody` with
/// `init(size:parameters:context:figureBody:)`; 1 for the child). It is the standing figure's: `figureRect` holds the standing
/// figure (the tap on it), and `figureZones` hold every frame the body draws in the parameters' posture (`FigureReach`, measured),
/// which is what a host keeps its words off.
public struct SceneGeometry: Sendable, Equatable {
    /// The canvas the geometry is for.
    public let size: CGSize
    public let composition: SceneComposition
    /// The road's two ends: u = 0 at the left and u = 1 at the right. The low end is the left one on an uphill and the right one on
    /// a downhill (Go since SceneEngine 3.14.0); it stands on the composition's baseline either way. The ground line runs on
    /// through both, straight, to the canvas's left and right edges (`groundY(at:)`; until 25 December 2026 it lay level there).
    public let groundStart: CGPoint
    public let groundEnd: CGPoint
    /// The slope's angle as drawn, in degrees (`SlopeTier.degrees`, flatter in the flat Lock Screen picture; a steep road shortened
    /// to make room keeps it): rising to the right, negative for a downhill.
    public let slopeDegrees: Double
    /// The ground line's gradient (`PlaceholderLayout.figureShear`).
    private let gradient: CGFloat
    /// The figure's feet (its ground point) at the parameters' place on the road.
    public let figureGround: CGPoint
    /// Where the figure's range on the ground line begins and ends (u = 0 and u = 1).
    private let walkStart: CGPoint
    private let walkEnd: CGPoint
    /// The standing figure's drawn height.
    public let figureHeight: CGFloat
    /// The standing figure's drawn width (the widest everyday body, hand to cane, as a share of its height).
    public let figureWidth: CGFloat
    /// How far every frame of the body in the parameters' posture reaches round its ground point (`FigureReach`).
    public let figureReach: FigureReach
    /// The centre of the sky's piece, where it is now: on the side of the picture the figure is not on.
    public let skyCenter: CGPoint
    /// The rect that holds the sky's piece in all its parts (the sun or the moon, the cloud, the rain; the sun's lower place at dusk
    /// included); `.zero` for an empty sky (a picture without weather, a close-up without its piece).
    public let skyRect: CGRect
    /// `skyRect`, or, while the sky is blank (no energy reading yet), where a cloud would be: what a finger that means the sky aims at.
    /// `.zero` in a picture that never has a piece.
    public let skyPlace: CGRect
    /// True when the sky's piece is in the right half of the picture (the figure stands in the left half), false when it has
    /// moved to the left.
    public let skyIsTrailing: Bool

    /// The figure's width as a share of its height (the older man's cane included: `FigureBodyFit`'s widest body, 0.418 of his own
    /// height in the stand, and a little over it for the arm that swings).
    static let figureWidthShare: CGFloat = 0.46

    /// - Parameters:
    ///   - figureHeightRatio: the body's drawn height over the child's (`FigureBodyFit.heightRatio`); 1 for the child.
    ///   - figureReach: where the body's frames reach (`FigureReach.of(bodyID:posture:slope:)`); nil, the child's in the
    ///     parameters' posture and slope.
    public init(
        size: CGSize, parameters: SceneParameters, context: SceneRenderContext, figureHeightRatio: Double = 1,
        figureReach: FigureReach? = nil
    ) {
        let layout = PlaceholderLayout(
            size: size, canvas: context.canvas, slope: parameters.slopeTier, insets: context.layoutInsets,
            composition: context.composition, screenBottomInset: context.screenBottomInset
        )
        let place: WeatherPlace = layout.weatherPlace(figureAt: parameters.position)
        let height: CGFloat = layout.figureHeight * CGFloat(figureHeightRatio.isFinite && figureHeightRatio > 0 ? figureHeightRatio : 1)
        self.size = layout.size
        self.composition = layout.composition
        self.groundStart = layout.groundStart
        self.groundEnd = layout.groundEnd
        self.slopeDegrees = layout.slopeRadians * 180 / .pi
        self.gradient = layout.figureShear
        self.figureGround = layout.groundPoint(at: parameters.position)
        self.walkStart = layout.groundPoint(at: 0)
        self.walkEnd = layout.groundPoint(at: 1)
        self.figureHeight = height
        self.figureWidth = height * Self.figureWidthShare
        self.figureReach = figureReach ?? FigureReach.of(bodyID: nil, posture: parameters.posture, slope: parameters.slopeTier)
        self.skyCenter = place.center
        self.skyIsTrailing = place.side > 0
        let weather: Weather? = parameters.sketch.contains(.emptySky) ? nil : parameters.weather
        if layout.showsSkyPiece {
            self.skyPlace = Self.skyReach(WatercolorSky.pieces(weather ?? .cloudy, in: layout, at: place), weatherSize: layout.weatherSize)
        } else {
            self.skyPlace = .zero
        }
        self.skyRect = weather == nil ? .zero : skyPlace
    }

    /// The rect that holds the paint of the sky's `pieces`. The sun sinks as it fades at dusk (`WatercolorArt.Daylight.sunDrop`, 0.35
    /// weather sizes): the rect holds both its places.
    static func skyReach(_ pieces: [SkyPiece], weatherSize: CGFloat) -> CGRect {
        var reach: CGRect = .null
        for piece in pieces {
            let paint: CGRect = piece.paintRect
            reach = reach.union(paint)
            if piece.art == .sun { reach = reach.union(paint.offsetBy(dx: 0, dy: sunDrop * weatherSize)) }
        }
        return reach.isNull ? .zero : reach
    }

    /// The ground line's height at `x`, on the road and beyond it: one straight line from the canvas's left edge to its right edge.
    /// What lies under it is the hill.
    public func groundY(at x: CGFloat) -> CGFloat { groundStart.y + gradient * (x - groundStart.x) }

    /// The point `u` (0 to 1) of the figure's range on the ground line: the part of the line the figure walks.
    public func groundPoint(at u: Double) -> CGPoint {
        let t = CGFloat(u.isFinite ? min(max(u, 0), 1) : 0)
        return CGPoint(x: walkStart.x + (walkEnd.x - walkStart.x) * t, y: walkStart.y + (walkEnd.y - walkStart.y) * t)
    }

    /// The rect that holds the standing figure: its width and height above the feet.
    public var figureRect: CGRect {
        CGRect(x: figureGround.x - figureWidth / 2, y: figureGround.y - figureHeight, width: figureWidth, height: figureHeight)
    }

    /// Where the figure's head is: the middle of the top of its rect.
    public var figureHead: CGPoint { CGPoint(x: figureGround.x, y: figureGround.y - figureHeight) }

    /// The rects that hold every frame of the figure in its posture (`FigureReach.zones`): the head's, then the body's.
    public var figureZones: [CGRect] { figureReach.zones(ground: figureGround, height: figureHeight) }

    /// The rect that holds all of `figureZones`.
    public var figureBounds: CGRect { figureZones.reduce(CGRect.null) { $0.union($1) } }

    /// `WatercolorArt.Daylight.sunDrop`, in weather sizes (a Mac-only art file; a unit test holds the two together).
    static let sunDrop: CGFloat = 0.35
}
