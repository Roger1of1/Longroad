import SceneEngine
import SwiftUI

/// The sky's own painted piece at the size of a mark (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`,
/// section 3.10 (a)): what stands beside the word for the energy in Home's key row, so that the row's reading and the sky over the
/// hill are seen to be one thing. It shows the sun or the moon as the picture does at the hour (`SceneDaylight`); its paint follows
/// the appearance, because it lies on the card and not in the picture's sky. Without a weather, the outline of a cloud, dashed as
/// everything undrawn is.
///
/// Decorative: it fills the largest square of its frame and is hidden from accessibility; the reading beside it says it.
public struct SceneSkyMark: View {
    let weather: Weather?
    let daylight: SceneDaylight

    @Environment(\.colorScheme) private var colorScheme

    public init(weather: Weather?, daylight: SceneDaylight = .day) {
        self.weather = weather
        self.daylight = daylight
    }

    public var body: some View {
        GeometryReader { proxy in
            let side: CGFloat = min(proxy.size.width, proxy.size.height)
            Group {
                if let weather {
                    painted(SceneMarkGeometry.skyPieces(weather, daylight: daylight, side: side))
                } else {
                    SceneCloudOutline()
                        .stroke(SceneMarkPencil.color(drawn: false, colorScheme), style: SceneMarkPencil.style(side: side, drawn: false))
                }
            }
            .frame(width: side, height: side, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
    }

    private func painted(_ pieces: [SkyPiece]) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(pieces.indices, id: \.self) { index in
                let piece: SkyPiece = pieces[index]
                if let image = WatercolorArt.image(piece.art.rawValue, dark: colorScheme == .dark) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .frame(width: piece.rect.width, height: piece.rect.height)
                        .position(x: piece.rect.midX, y: piece.rect.midY)
                }
            }
        }
    }
}

/// The road of the picture at the size of a mark (the same plan's section 3.10 (a)): the pencil line at the day's slope with the
/// hill's wash under it. Without a tier the road is dashed and nothing is painted under it, as in the picture.
///
/// Decorative, like `SceneSkyMark`.
public struct SceneRoadMark: View {
    let tier: SlopeTier?

    @Environment(\.colorScheme) private var colorScheme

    public init(tier: SlopeTier?) {
        self.tier = tier
    }

    public var body: some View {
        GeometryReader { proxy in
            let side: CGFloat = min(proxy.size.width, proxy.size.height)
            let road = SceneMarkGeometry.road(tier, side: side)
            ZStack(alignment: .topLeading) {
                if tier != nil {
                    Path { path in
                        path.move(to: road.start)
                        path.addLine(to: road.end)
                        path.addLine(to: CGPoint(x: road.end.x, y: road.foot))
                        path.addLine(to: CGPoint(x: road.start.x, y: road.foot))
                        path.closeSubpath()
                    }
                    .fill(WatercolorArt.markHill(dark: colorScheme == .dark).color)
                }
                Path { path in
                    path.move(to: road.start)
                    path.addLine(to: road.end)
                }
                .stroke(SceneMarkPencil.color(drawn: tier != nil, colorScheme), style: SceneMarkPencil.style(side: side, drawn: tier != nil))
            }
            .frame(width: side, height: side, alignment: .topLeading)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
    }
}

/// A cloud's outline in its frame: three bows on a flat foot.
private struct SceneCloudOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let at: (_ x: CGFloat, _ y: CGFloat) -> CGPoint = {
            CGPoint(x: rect.minX + $0 * rect.width, y: rect.minY + $1 * rect.height)
        }
        var path = Path()
        path.move(to: at(0.22, 0.74))
        path.addCurve(to: at(0.26, 0.46), control1: at(0.02, 0.74), control2: at(0.04, 0.45))
        path.addCurve(to: at(0.66, 0.42), control1: at(0.30, 0.20), control2: at(0.60, 0.18))
        path.addCurve(to: at(0.78, 0.74), control1: at(0.98, 0.38), control2: at(1.00, 0.74))
        path.closeSubpath()
        return path
    }
}

/// The marks' pencil: the picture's, dashed and fainter for what is not drawn yet, as the dashed ground is.
private enum SceneMarkPencil {
    @MainActor
    static func color(drawn: Bool, _ colorScheme: ColorScheme) -> Color {
        let opacity: Double = drawn ? WatercolorArt.pencilOpacity : SceneTheme.Placeholder.dashedGroundOpacity
        return WatercolorArt.pencil(dark: colorScheme == .dark).color.opacity(opacity)
    }

    static func style(side: CGFloat, drawn: Bool) -> StrokeStyle {
        let unit: CGFloat = side / SceneMarkGeometry.box
        return StrokeStyle(
            lineWidth: SceneMarkGeometry.lineWidth * unit, lineCap: .round, lineJoin: .round,
            dash: drawn ? [] : SceneMarkGeometry.dash.map { $0 * unit }
        )
    }
}
