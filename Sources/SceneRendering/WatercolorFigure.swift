import SwiftUI

/// The illustrator's figure (`WatercolorArt.Piece`), `height` points tall: the legs, then everything above them bent at the
/// hip, the head turned about the neck, the scarf's end swung about its knot (`WatercolorFigureStyle`), a cane or a book when
/// the style asks. `silhouette` draws it in one ink (Lock Screen and tinted widgets: the shape alone has to read). A sketch is
/// colourless with its lower half faded, as the placeholder's.
struct WatercolorFigure: View {
    let style: WatercolorFigureStyle
    let height: CGFloat
    let theme: SceneTheme
    let silhouette: SceneColor?

    var body: some View {
        let size: CGSize = Self.size(height: height)
        Group {
            if let silhouette {
                Rectangle()
                    .fill(silhouette.color)
                    .mask { pieces(size: size) }
            } else {
                pieces(size: size)
                    .saturation(style.isSketch ? 0 : 1)
            }
        }
        .frame(width: size.width, height: size.height)
        .mask { sketchMask }
        .opacity(style.layerOpacity)
    }

    /// The figure's size for a height (the pieces' aspect).
    static func size(height: CGFloat) -> CGSize {
        let pixels: CGSize = WatercolorArt.figurePixels
        return CGSize(width: height * pixels.width / pixels.height, height: height)
    }

    private func pieces(size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            piece(.legs, size: size)
            if style.showsCane {
                cane(size: size)
            }
            upperBody(size: size)
                .rotationEffect(.degrees(style.spineDegrees), anchor: Self.anchor(WatercolorArt.hip))
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func upperBody(size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            piece(.torso, size: size)
            if style.holdsBook {
                book(size: size)
            }
            piece(.head, size: size)
                .rotationEffect(.degrees(style.headDegrees), anchor: Self.anchor(WatercolorArt.neck))
            piece(.scarfTail, size: size)
                .rotationEffect(.degrees(style.scarfDegrees), anchor: Self.anchor(WatercolorArt.scarfKnot))
            piece(.scarfCollar, size: size)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func piece(_ piece: WatercolorArt.Piece, size: CGSize) -> some View {
        if let image = WatercolorArt.image(piece.artName) {
            Image(decorative: image, scale: 1)
                .resizable()
                .frame(width: size.width, height: size.height)
        }
    }

    /// From the forward hand, where the bent upper body carries it, to the ground ahead of it.
    private func cane(size: CGSize) -> some View {
        let scale: CGFloat = size.height / WatercolorArt.figurePixels.height
        let hand: CGPoint = Self.rotated(WatercolorArt.forwardHand, about: WatercolorArt.hip, degrees: style.spineDegrees)
        let foot = CGPoint(x: hand.x + WatercolorArt.caneReach, y: WatercolorArt.ground)
        return Path { path in
            path.move(to: CGPoint(x: hand.x * scale, y: hand.y * scale))
            path.addLine(to: CGPoint(x: foot.x * scale, y: foot.y * scale))
        }
        .stroke(WatercolorArt.caneColor.color, style: StrokeStyle(lineWidth: max(1, size.height * 0.012), lineCap: .round))
    }

    /// An open book at the forward hand: two pages on ochre boards, pencil-outlined.
    private func book(size: CGSize) -> some View {
        let scale: CGFloat = size.height / WatercolorArt.figurePixels.height
        let book: CGSize = WatercolorArt.bookSize
        let hand: CGPoint = WatercolorArt.forwardHand
        let rect = CGRect(x: (hand.x - book.width * 0.7) * scale, y: (hand.y - book.height * 0.9) * scale,
                          width: book.width * scale, height: book.height * scale)
        return ZStack(alignment: .topLeading) {
            BookShape(inset: 0)
                .fill(theme.ochre.color)
            BookShape(inset: rect.height * 0.12)
                .fill(SceneTheme.light.paper.color)
            BookShape(inset: 0)
                .stroke(WatercolorArt.pencil(dark: false).color, lineWidth: max(0.6, scale * 2))
        }
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
    }

    /// The sketch's fade: drawn down to half its height, then fading to a faint lower half (feet still on the line).
    @ViewBuilder
    private var sketchMask: some View {
        if style.isSketch {
            let reveal = SceneTheme.Placeholder.sketchRevealFraction
            let lower = Color.black.opacity(SceneTheme.Placeholder.sketchLowerOpacity)
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: reveal),
                    .init(color: lower, location: reveal + SceneTheme.Placeholder.sketchFadeFraction),
                    .init(color: lower, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            Rectangle()
        }
    }

    /// A point of the figure's pixels as a unit point of its frame.
    static func anchor(_ point: CGPoint) -> UnitPoint {
        let pixels: CGSize = WatercolorArt.figurePixels
        return UnitPoint(x: point.x / pixels.width, y: point.y / pixels.height)
    }

    /// `point` turned `degrees` (clockwise on screen) about `pivot`.
    static func rotated(_ point: CGPoint, about pivot: CGPoint, degrees: Double) -> CGPoint {
        let radians: Double = degrees * .pi / 180
        let dx: Double = point.x - pivot.x
        let dy: Double = point.y - pivot.y
        return CGPoint(x: pivot.x + dx * cos(radians) - dy * sin(radians), y: pivot.y + dx * sin(radians) + dy * cos(radians))
    }
}

/// An open book seen from the side, a shallow V: the two pages meet at the spine (bottom middle).
private struct BookShape: Shape {
    let inset: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        let r: CGRect = rect.insetBy(dx: inset, dy: inset)
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.15))
        path.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.15))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.midX, y: r.minY + r.height * 0.7))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY))
        path.closeSubpath()
        return path
    }
}
