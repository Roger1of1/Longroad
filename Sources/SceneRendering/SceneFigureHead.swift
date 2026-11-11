import FigureRig
import SceneEngine
import SwiftUI

/// A small head of a figure body (the daily age's phase 2, 11 November 2026: the "Today's age" page's week strip, one head per
/// day): the body's settled standing still (the widgets' still, `FigurePoseRequest.time` nil) with only its head drawn (the face,
/// its features and highlight, the hair), scaled to fit the view and centred. `figureBody` nil draws the reference figure's head.
/// The illustrator's paint, never a redrawing (D-UI-2); a body whose images are not all found draws the reference's head, as the
/// picture does. Decorative: the strip's cells carry their own labels.
public struct SceneFigureHead: View {
    let figureBody: SceneFigureBody?

    @Environment(\.colorScheme) private var colorScheme

    public init(figureBody: SceneFigureBody?) {
        self.figureBody = figureBody
    }

    /// The parts the head is made of.
    static let headParts: Set<FigurePart> = [.face, .features, .eyeHighlight, .hair]

    /// The parameters of the still: standing on level ground, in colour, at the steady spirit (no day's data reaches the head).
    static let stillParameters: SceneParameters = SceneSamples.parameters(
        slope: SlopeTier.flat, position: Double(0), projectedPosition: nil, weather: Weather.clear, posture: Posture.standing
    )

    public var body: some View {
        let whole: SceneFigureBody? = figureBody.flatMap { $0.isComplete ? $0 : nil }
        let head: FigurePose = Self.headPose(of: whole)
        let bounds: CGRect = Self.bounds(of: head)
        let theme: SceneTheme = SceneTheme.resolve(colorScheme)
        GeometryReader { proxy in
            Self.figure(head: head, bounds: bounds, size: proxy.size, theme: theme, body: whole)
        }
        .accessibilityHidden(true)
    }

    /// The body's still standing pose, its head parts only.
    static func headPose(of body: SceneFigureBody?) -> FigurePose {
        let source: any FigurePoseSource = body.map { FigurePoseSources.source(for: $0.body) } ?? FigurePoseSources.current
        let request = FigurePoseRequest(parameters: stillParameters, slopeDegrees: 0, time: nil)
        let pose: FigurePose = source.pose(for: request)
        let parts: [PartPose] = pose.parts.filter { headParts.contains($0.part) }
        return FigurePose(parts: parts)
    }

    /// Where the head's strips lie in figure space (art units).
    static func bounds(of head: FigurePose) -> CGRect {
        let unit = FigurePlacement(origin: .zero, pointsPerUnit: 1)
        let strips: [StripPose] = head.parts.flatMap { $0.strips }
        return FigurePlacement.bounds(of: strips, under: unit, reachPoints: 0) ?? .zero
    }

    /// The head fitted into `size` and centred.
    static func figure(head: FigurePose, bounds: CGRect, size: CGSize, theme: SceneTheme, body: SceneFigureBody?) -> WatercolorFigure {
        let width: Double = Double(bounds.width)
        let height: Double = Double(bounds.height)
        let scale: Double = width > 0 && height > 0 ? min(Double(size.width) / width, Double(size.height) / height) : 0
        let x: Double = (Double(size.width) - width * scale) / 2 - Double(bounds.minX) * scale
        let y: Double = (Double(size.height) - height * scale) / 2 - Double(bounds.minY) * scale
        let placement = FigurePlacement(origin: CGPoint(x: x, y: y), pointsPerUnit: scale)
        return WatercolorFigure(
            pose: head, style: WatercolorFigureStyle(parameters: stillParameters), placement: placement, size: size, theme: theme,
            silhouette: nil, figureBody: body
        )
    }
}
