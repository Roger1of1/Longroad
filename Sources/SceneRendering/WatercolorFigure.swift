import FigureRig
import SwiftUI

/// The illustrator's figure in one pose (D-UI-13, the parts lab), drawn in a `Canvas` of `size` points: every part of the pose,
/// back to front, as its strips (`FigureDrawing`), a book in the far hand when the style asks. `placement` puts figure space
/// into this view's points. `silhouette` draws it in one ink (Lock Screen and tinted widgets: the shape alone has to read). A
/// sketch is colourless with its lower half faded, as the placeholder's.
///
/// The painting blends normally in both appearances, as the five-piece figure did: the same pixels on the light and the dark
/// sky, with the wash's rim multiplied over the whole picture by the page that holds it (`WashFrame` on Home).
struct WatercolorFigure: View {
    let pose: FigurePose
    let style: WatercolorFigureStyle
    let placement: FigurePlacement
    let size: CGSize
    let theme: SceneTheme
    let silhouette: SceneColor?

    var body: some View {
        let book: FigureDrawing.Book? = style.holdsBook ? FigureDrawing.Book(theme: theme) : nil
        let drawing = FigureDrawing(pose: pose, images: Self.partImages(), placement: placement, book: book)
        let canvas = Canvas { context, _ in
            drawing.draw(in: &context)
        }
        Group {
            if let silhouette {
                Rectangle()
                    .fill(silhouette.color)
                    .mask { canvas }
            } else {
                canvas
                    .saturation(style.isSketch ? 0 : 1)
            }
        }
        .frame(width: size.width, height: size.height)
        .mask { sketchMask }
        .opacity(style.layerOpacity)
    }

    /// The part images, as `Image`s drawn with high-quality interpolation and smooth edges (cached `CGImage`s: nothing is decoded
    /// per frame). A part whose image is missing is left out; the registry draws the placeholder when any is.
    @MainActor
    static func partImages() -> [FigurePart: Image] {
        var images: [FigurePart: Image] = [:]
        for part in FigurePart.allCases {
            if let cgImage = WatercolorArt.image(part) {
                images[part] = Image(decorative: cgImage, scale: 1)
                    .interpolation(.high)
                    .antialiased(true)
            }
        }
        return images
    }

    /// The sketch's fade: drawn down to half the figure's height, then fading to a faint lower half (feet still on the line).
    @ViewBuilder
    private var sketchMask: some View {
        if style.isSketch {
            let reveal = SceneTheme.Placeholder.sketchRevealFraction
            let lower = Color.black.opacity(SceneTheme.Placeholder.sketchLowerOpacity)
            let top: CGPoint = placement.point(x: 0, y: FigurePartArt.restBounds.y)
            let height: CGFloat = max(size.height, 1)
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: reveal),
                    .init(color: lower, location: reveal + SceneTheme.Placeholder.sketchFadeFraction),
                    .init(color: lower, location: 1),
                ],
                startPoint: UnitPoint(x: 0.5, y: top.y / height),
                endPoint: UnitPoint(x: 0.5, y: placement.origin.y / height)
            )
        } else {
            Rectangle()
        }
    }
}

/// Draws a `FigurePose` into a graphics context: for each part, back to front, and each of its strips, the strip's slice of the
/// part image is clipped out and drawn through the strip's map into figure space and the placement into points.
///
/// Seams: every slice reaches `seamOverlap` points past its edges (`FigurePlacement.reach`), so neighbouring strips overlap on
/// screen by more than a device pixel and no background shows through between them. A part cut into several strips is drawn
/// in a transparency layer of its own, each strip replacing what lies under its clip (`.copy`, the clip aliased so that each
/// pixel is one strip's or the next's): drawn over each other instead, the overlaps would lay the outline's translucent edge
/// pixels down twice and bead the silhouette at every seam (up to +48 % alpha on a few hundred @3x pixels a frame, measured
/// with tools/watercolor-art/figure_parts.py). Inside the paint, neighbours carry the same pixels, so which one wins does not
/// show. A part in one strip is drawn straight, its clip antialiased.
struct FigureDrawing {

    /// The book's colours: ochre boards, paper pages, a pencil outline (the five-piece figure's).
    struct Book {
        let boards: Color
        let pages: Color
        let outline: Color

        init(theme: SceneTheme) {
            boards = theme.ochre.color
            pages = SceneTheme.light.paper.color
            outline = WatercolorArt.pencil(dark: false).color
        }
    }

    let pose: FigurePose
    let images: [FigurePart: Image]
    let placement: FigurePlacement
    let book: Book?

    /// How far each slice reaches past its edges on screen (points): 1.5 device pixels at @3x, 1 at @2x.
    static let seamOverlap: Double = 0.5

    func draw(in context: inout GraphicsContext) {
        var bookDrawn = false
        for part in pose.parts {
            if let image = images[part.part] {
                let resolved: GraphicsContext.ResolvedImage = context.resolve(image)
                let imageRect = CGRect(FigurePartArt.imageRect(part.part))
                if part.strips.count > 1 {
                    Self.drawJoined(part.strips, of: resolved, in: imageRect, placement: placement, context: context)
                } else if let strip = part.strips.first {
                    Self.draw(strip, of: resolved, in: imageRect, placement: placement, context: context)
                }
            }
            // The book is held in front of the coat, as the five-piece figure held it.
            if part.part == .torso, let book {
                drawBook(book, context: context)
                bookDrawn = true
            }
        }
        if !bookDrawn, let book {
            drawBook(book, context: context)
        }
    }

    /// One strip: the context mapped into the part's space, clipped to the slice (grown by the seam's reach), the image drawn
    /// where it lies in that space. `joined`: inside a part's layer, replacing what is under the clip (aliased).
    static func draw(
        _ strip: StripPose, of image: GraphicsContext.ResolvedImage, in imageRect: CGRect, placement: FigurePlacement,
        context: GraphicsContext, joined: Bool = false
    ) {
        let map: RigAffine = placement.map(strip)
        guard map.isDrawable else { return }
        let reach: Double = FigurePlacement.reach(points: seamOverlap, under: map)
        var stripContext = context
        stripContext.concatenate(CGAffineTransform(map))
        stripContext.clip(to: Path(CGRect(strip.source.expanded(by: reach))), style: FillStyle(antialiased: !joined))
        if joined {
            stripContext.blendMode = .copy
        }
        stripContext.draw(image, in: imageRect)
    }

    /// A part in several strips: a transparency layer bounded by the strips' clips, each strip replacing what lies under it.
    static func drawJoined(
        _ strips: [StripPose], of image: GraphicsContext.ResolvedImage, in imageRect: CGRect, placement: FigurePlacement,
        context: GraphicsContext
    ) {
        guard let bounds = FigurePlacement.bounds(of: strips, under: placement, reachPoints: seamOverlap) else { return }
        var partContext = context
        partContext.clip(to: Path(bounds.insetBy(dx: -1, dy: -1)))
        partContext.drawLayer { layer in
            for strip in strips {
                Self.draw(strip, of: image, in: imageRect, placement: placement, context: layer, joined: true)
            }
        }
    }

    /// The book in the far hand: an open book seen from the side, its lower right at `WatercolorArt.bookHand`, following the
    /// hand's strip that holds that point.
    private func drawBook(_ book: Book, context: GraphicsContext) {
        guard let hand = pose.parts.first(where: { $0.part == .handFar }) else { return }
        let grip: CGPoint = WatercolorArt.bookHand
        let holding: StripPose? = hand.strips.first { $0.source.contains(x: grip.x, y: grip.y) }
        guard let strip = holding ?? hand.strips.first else { return }
        let map: RigAffine = placement.map(strip)
        guard map.isDrawable else { return }
        let size: CGSize = WatercolorArt.bookSize
        let rect = CGRect(x: grip.x - size.width * 0.7, y: grip.y - size.height * 0.9, width: size.width, height: size.height)
        let outline: CGFloat = max(WatercolorArt.bookOutline, WatercolorArt.bookOutlineMinimum / CGFloat(map.linearScale))
        var bookContext = context
        bookContext.concatenate(CGAffineTransform(map))
        bookContext.fill(Self.bookPath(in: rect, inset: 0), with: .color(book.boards))
        bookContext.fill(Self.bookPath(in: rect, inset: rect.height * 0.12), with: .color(book.pages))
        bookContext.stroke(Self.bookPath(in: rect, inset: 0), with: .color(book.outline), lineWidth: outline)
    }

    /// An open book seen from the side, a shallow V: the two pages meet at the spine (bottom middle).
    static func bookPath(in rect: CGRect, inset: CGFloat) -> Path {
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

extension CGRect {
    /// A rectangle of art units, as is.
    init(_ rect: RigRect) {
        self.init(x: rect.x, y: rect.y, width: rect.width, height: rect.height)
    }
}

extension CGAffineTransform {
    /// The same map (`RigAffine` follows `CGAffineTransform`'s convention).
    init(_ map: RigAffine) {
        self.init(a: map.a, b: map.b, c: map.c, d: map.d, tx: map.tx, ty: map.ty)
    }
}
