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
    /// The frame-pacing log (DEBUG only, `SceneFrameLog`): each draw of a moving frame is recorded with `frameTime`, the
    /// clock's date the pose was made for (s since the reference date). Nil: nothing is recorded.
    var frameLog: SceneFrameLog? = nil
    var frameTime: Double? = nil
    /// Another body drawn in its own slots (the environment's `sceneFigureBody`), whose images its parts name
    /// (`PartPose.image`); nil, the reference figure.
    var figureBody: SceneFigureBody? = nil
    /// A drawn frame drawn instead of the pose's parts (D-UI-21's prototype, `sceneFigureFrames`), or nil: the parts.
    var drawnFrame: DrawnFigureFrame? = nil
    /// The ground's slope under the figure (degrees, rising to the right): a drawn frame is turned to it about its anchor.
    var slopeDegrees: Double = 0

    var body: some View {
        let bookScale: CGFloat = figureBody.map { CGFloat(FigureBodyFit.fit(of: $0.body).height) } ?? 1
        let book: FigureDrawing.Book? = style.holdsBook ? FigureDrawing.Book(theme: theme, scale: bookScale) : nil
        let bodyImages: FigureBodyImageSet? = figureBody.map { FigureBodyImages.images(for: $0) }
        let drawing = FigureDrawing(
            pose: pose, images: Self.partImages, attachments: Self.attachmentImages, placement: placement, book: book,
            bodyImages: bodyImages
        )
        let log: SceneFrameLog? = frameLog
        let time: Double? = frameTime
        let drawn: DrawnFigureFrame? = drawnFrame
        let placed: FigurePlacement = self.placement
        let slope: Double = slopeDegrees
        let canvas = Canvas { context, _ in
            FigureSignposts.draw {
                if let drawn {
                    Self.draw(drawn, placement: placed, slopeDegrees: slope, in: &context)
                } else {
                    drawing.draw(in: &context)
                }
            }
            if let log, let time {
                log.recordDraw(date: time)
            }
        }
        let figure = Group {
            if let silhouette {
                Rectangle()
                    .fill(silhouette.color)
                    .mask { canvas }
            } else if style.isSketch {
                canvas
                    .saturation(0)
            } else {
                canvas
            }
        }
        .frame(width: size.width, height: size.height)
        if style.isSketch || style.layerOpacity < 1 {
            // The sketch's fade, and the opacity over the figure as a whole: the mask draws it offscreen first, so its parts
            // do not show through each other.
            figure
                .mask { sketchMask }
                .opacity(style.layerOpacity)
        } else {
            // Opaque and in colour (Home's walking figure, every frame): the same picture without an offscreen pass. The
            // figure stays inside its canvas (`WatercolorArt.figureCanvas`), so nothing needs the mask's clip either.
            figure
        }
    }

    /// The part images, as `Image`s drawn with high-quality interpolation and smooth edges, made once: a frame neither looks
    /// them up nor decodes them. These hold the 20 part images (about 0.5 MB decoded) for the process's life, which
    /// `WatercolorArt`'s cache would let go under memory pressure. A part whose image is missing is left out; the registry
    /// draws the placeholder when any is.
    @MainActor
    static let partImages: [FigurePart: Image] = {
        var images: [FigurePart: Image] = [:]
        for part in FigurePart.allCases {
            if let cgImage = WatercolorArt.image(part) {
                images[part] = Image(decorative: cgImage, scale: 1)
                    .interpolation(.high)
                    .antialiased(true)
            }
        }
        return images
    }()

    /// The attachments' images (a clip's part swap or a blink: `FigurePartArt.attachmentKeys`), as the parts', made once too
    /// (three stand-ins today, about 3 KB). An attachment whose image is missing draws its part's own image.
    @MainActor
    static let attachmentImages: [String: Image] = {
        var images: [String: Image] = [:]
        for key in FigurePartArt.attachmentKeys {
            if let cgImage = WatercolorArt.image(attachment: key) {
                images[key] = Image(decorative: cgImage, scale: 1)
                    .interpolation(.high)
                    .antialiased(true)
            }
        }
        return images
    }()

    /// A drawn frame (D-UI-21): its anchor, figure space's origin, on the placement's origin (the ground point the rig's pose is
    /// placed from), at the figure's scale (the placement's points per unit over the frame's pixels per unit), turned about the
    /// anchor to the ground's slope, as the ground shadow's sprite is turned; drawn with high-quality interpolation.
    static func draw(_ frame: DrawnFigureFrame, placement: FigurePlacement, slopeDegrees: Double, in context: inout GraphicsContext) {
        let scale: Double = frame.pixelsPerUnit > 0 ? placement.pointsPerUnit / frame.pixelsPerUnit : 0
        guard scale.isFinite, scale > 0 else { return }
        let slope: Double = slopeDegrees.isFinite ? slopeDegrees : 0
        let image: Image = Image(decorative: frame.image, scale: 1).interpolation(.high).antialiased(true)
        var drawn: GraphicsContext = context
        drawn.translateBy(x: placement.origin.x, y: placement.origin.y)
        drawn.rotate(by: .degrees(-slope))
        drawn.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        drawn.draw(image, in: frame.rect)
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
/// Attachments (the action player's part swaps and blinks, 31 October 2026): a hidden part (`PartPose.isHidden`) is not drawn;
/// a part showing a named attachment draws that attachment's image, where `FigurePartArt.imageRect(_:attachment:)` puts it in
/// the part's space, when the bundle has it, and its own image otherwise (clips/FORMAT.md, "Part swaps"). A one-strip part's
/// clip then also holds the attachment's image, which may have a box of its own.
///
/// Seams: every slice reaches `seamOverlap` points past its edges (`FigurePlacement.reach`), so neighbouring strips overlap on
/// screen by more than a device pixel and no background shows through between them. A part cut into several strips is drawn
/// in a transparency layer of its own, each strip replacing what lies under its clip (`.copy`, the clip aliased so that each
/// pixel is one strip's or the next's): drawn over each other instead, the overlaps would lay the outline's translucent edge
/// pixels down twice and bead the silhouette at every seam (up to +48 % alpha on a few hundred @3x pixels a frame, measured
/// with tools/watercolor-art/figure_parts.py). Inside the paint, neighbours carry the same pixels, so which one wins does not
/// show. Across a fold of the deformation they do not (the shoe's crease at walk C's −60° push-off): the shoe's heel and toe
/// overlap on screen there, and in one layer the toe's transparent pixels would erase the heel's paint, a slot through the
/// shoe of up to 26 device pixels on about 4 of 33 frames per shoe. So a part with a strip squeezed under `creaseArea` of its
/// area (`StripPose.areaScale`: in a fold, or next to one as it opens) is two layers, split at the first such strip (the
/// strips run along the bone), composited normally: the outline is laid down twice only where the two meet it, under one
/// pixel a frame on average (tools/watercolor-art/check_figure_seams.py). A part in one strip is drawn straight, its clip
/// antialiased.
///
/// A creasing shoe (FigureRig's `PartPose.creases`: at push-off its instep folds over) is drawn without the seam's reach: its
/// strips are cut to meet on their own there, and reaching past them across the fold (in part space the 0.5 pt grows as
/// 1/√areaScale, so a squeezed strip reached furthest) carried the instep's paint off the shoe, 7–15 stray pixels a walk at each
/// push-off (4 November 2026, docs/research/2026-11-04-shoe-specks.md).
struct FigureDrawing {

    /// The book's colours: ochre boards, paper pages, a pencil outline (the five-piece figure's).
    struct Book {
        let boards: Color
        let pages: Color
        let outline: Color
        /// The body's height over the reference's: the book is a reader's book, drawn in proportion.
        let scale: CGFloat

        init(theme: SceneTheme, scale: CGFloat = 1) {
            self.scale = scale
            boards = theme.ochre.color
            pages = SceneTheme.light.paper.color
            outline = WatercolorArt.pencil(dark: false).color
        }
    }

    let pose: FigurePose
    let images: [FigurePart: Image]
    /// By attachment key (`PartPose.attachmentKey`).
    var attachments: [String: Image] = [:]
    let placement: FigurePlacement
    let book: Book?
    /// Another body's images (`SceneFigureBody`): a part that names its image (`PartPose.image`) draws it, in its rect.
    var bodyImages: FigureBodyImageSet? = nil

    /// How far each slice reaches past its edges on screen (points): 1.5 device pixels at @3x, 1 at @2x.
    static let seamOverlap: Double = 0.5
    /// A strip squeezed under this share of its area splits its part's layer (`joinedLayers`). Over settled cycles of six walks
    /// (young to old bodies, 0–18°) every pose whose single layer left a hole had a strip under 0.12; the fold itself is under
    /// 0.1 (`StripLayout.foldArea`). Higher, the split comes on more frames and further from the fold (0.5: about 2 doubled
    /// pixels a pose, 0.7: about 8).
    static let creaseArea: Double = StripPose.creaseArea

    func draw(in context: inout GraphicsContext) {
        var bookDrawn = false
        let available: Set<String> = Set(attachments.keys)
        // The book is drawn right after the torso, or after the cane when the pose carries one (14 November 2026: a body whose
        // stick leans on its shoulder reads with the book in front of the stick; the stick passed over the book's corner).
        let torsoIndex: Int = pose.parts.firstIndex { $0.part == .torso } ?? 0
        let caneIndex: Int = pose.parts.lastIndex { $0.image == FigureSlot.cane.rawValue && !$0.isHidden } ?? -1
        let bookIndex: Int = max(torsoIndex, caneIndex)
        for (index, part) in pose.parts.enumerated() {
            if let named = part.image {
                // Another body's slot: its own image, in the image's own space.
                if !part.isHidden, let set = bodyImages, let image = set.images[named], let rect = set.rects[named] {
                    drawBody(part, image: context.resolve(image), in: CGRect(rect), context: context)
                }
                if index == bookIndex, !bookDrawn, let book {
                    drawBook(book, context: context)
                    bookDrawn = true
                }
                continue
            }
            let key: String? = FigurePartArt.drawnAttachment(part, available: available)
            if !part.isHidden, let image = key.flatMap({ attachments[$0] }) ?? images[part.part] {
                let resolved: GraphicsContext.ResolvedImage = context.resolve(image)
                let imageRect = CGRect(FigurePartArt.imageRect(part.part, attachment: key))
                if part.strips.count > 1 {
                    // A creasing shoe's strips meet without reach (FigureRig's `PartPose.creases`).
                    let overlap: Double = part.creases ? 0 : Self.seamOverlap
                    Self.drawJoined(
                        part.strips, of: resolved, in: imageRect, placement: placement, context: context, overlap: overlap
                    )
                } else if let strip = part.strips.first {
                    let clip: RigRect? = key == nil ? nil : FigurePartArt.union(strip.source, FigurePartArt.imageRect(part.part, attachment: key))
                    Self.draw(strip, of: resolved, in: imageRect, placement: placement, context: context, clip: clip)
                }
            }
            // The book is held in front of the coat, as the five-piece figure held it (and in front of a cane on the shoulder).
            if index == bookIndex, !bookDrawn, let book {
                drawBook(book, context: context)
                bookDrawn = true
            }
        }
        if !bookDrawn, let book {
            drawBook(book, context: context)
        }
    }

    /// Another body's slot image: its strips as a part's (several joined in a layer, a creasing shoe without reach; one drawn
    /// straight, clipped to its slice).
    private func drawBody(_ part: PartPose, image: GraphicsContext.ResolvedImage, in imageRect: CGRect, context: GraphicsContext) {
        if part.strips.count > 1 {
            let overlap: Double = part.creases ? 0 : Self.seamOverlap
            Self.drawJoined(part.strips, of: image, in: imageRect, placement: placement, context: context, overlap: overlap)
        } else if let strip = part.strips.first {
            Self.draw(strip, of: image, in: imageRect, placement: placement, context: context)
        }
    }

    /// One strip: the context mapped into the part's space, clipped to the slice (grown by the seam's reach), the image drawn
    /// where it lies in that space. `joined`: inside a part's layer, replacing what is under the clip (aliased).
    /// `clip`: the part-space rect to clip to instead of the strip's slice (a one-strip part's attachment with a box of its own).
    /// `overlap`: the seam's reach (points); 0 for a creasing shoe.
    static func draw(
        _ strip: StripPose, of image: GraphicsContext.ResolvedImage, in imageRect: CGRect, placement: FigurePlacement,
        context: GraphicsContext, joined: Bool = false, clip: RigRect? = nil, overlap: Double = seamOverlap
    ) {
        let map: RigAffine = placement.map(strip)
        guard map.isDrawable else { return }
        let reach: Double = FigurePlacement.reach(points: overlap, under: map)
        var stripContext = context
        stripContext.concatenate(CGAffineTransform(map))
        let slice: RigRect = clip ?? strip.source
        stripContext.clip(to: Path(CGRect(slice.expanded(by: reach))), style: FillStyle(antialiased: !joined))
        if joined {
            stripContext.blendMode = .copy
        }
        stripContext.draw(image, in: imageRect)
    }

    /// A part in several strips: a transparency layer bounded by the strips' clips, each strip replacing what lies under it; a
    /// part that folds, two such layers (`joinedLayers`), composited normally.
    static func drawJoined(
        _ strips: [StripPose], of image: GraphicsContext.ResolvedImage, in imageRect: CGRect, placement: FigurePlacement,
        context: GraphicsContext, overlap: Double = seamOverlap
    ) {
        for layer in joinedLayers(strips) {
            drawLayer(layer, of: image, in: imageRect, placement: placement, context: context, overlap: overlap)
        }
    }

    /// The layers a part's strips are joined in: all of them, or, where the deformation folds over, the strips before the
    /// first one squeezed under `creaseArea` and the rest.
    static func joinedLayers(_ strips: [StripPose]) -> [[StripPose]] {
        guard let crease = strips.firstIndex(where: { $0.areaScale < creaseArea }), crease > 0 else { return [strips] }
        return [Array(strips[..<crease]), Array(strips[crease...])]
    }

    /// One layer of a part: bounded by its strips' clips, each strip replacing what lies under it.
    private static func drawLayer(
        _ strips: [StripPose], of image: GraphicsContext.ResolvedImage, in imageRect: CGRect, placement: FigurePlacement,
        context: GraphicsContext, overlap: Double
    ) {
        guard let bounds = FigurePlacement.bounds(of: strips, under: placement, reachPoints: overlap) else { return }
        var partContext = context
        partContext.clip(to: Path(bounds.insetBy(dx: -1, dy: -1)))
        partContext.drawLayer { layer in
            for strip in strips {
                Self.draw(strip, of: image, in: imageRect, placement: placement, context: layer, joined: true, overlap: overlap)
            }
        }
    }

    /// The book in the far hand: the back of the near cover as a quadrilateral, the page block a light sliver along its upper and
    /// far edges, ochre boards and a pencil outline, at `WatercolorArt.bookHand`, following the hand's strip that holds that
    /// point (`bookCorners`).
    private func drawBook(_ book: Book, context: GraphicsContext) {
        guard let hand = pose.parts.first(where: { $0.part == .handFar }), !hand.strips.isEmpty else { return }
        // The grip, in shares of the hand's drawn box (a body's hand is another size, the reference's is 101 x 109)
        let box: CGSize = Self.boxOf(hand)
        let grip = CGPoint(x: box.width * WatercolorArt.bookGrip.x, y: box.height * WatercolorArt.bookGrip.y)
        let holding: StripPose? = hand.strips.first { $0.source.contains(x: grip.x, y: grip.y) }
        guard let strip = holding ?? hand.strips.first else { return }
        let map: RigAffine = placement.map(strip)
        guard map.isDrawable else { return }
        let outline: CGFloat = max(WatercolorArt.bookOutline, WatercolorArt.bookOutlineMinimum / CGFloat(map.linearScale))
        let turn: Double = Self.bookTurn(map: map, grip: grip, scale: book.scale)
        let corners: [CGPoint] = Self.bookCorners(grip: grip, scale: book.scale, inset: 0, turn: turn)
        let cover: Path = Self.bookPath(corners)
        var bookContext = context
        bookContext.concatenate(CGAffineTransform(map))
        bookContext.fill(cover, with: .color(book.boards))
        bookContext.fill(Self.bookPagesPath(grip: grip, scale: book.scale, turn: turn), with: .color(book.pages))
        bookContext.opacity = WatercolorArt.bookOutlineOpacity
        bookContext.stroke(cover, with: .color(book.outline), lineWidth: outline)
    }

    /// The far hand's drawn box: the union of its strips' source rectangles, from the part's origin.
    static func boxOf(_ hand: PartPose) -> CGSize {
        CGSize(width: hand.strips.map { $0.source.x + $0.source.width }.max() ?? 0, height: hand.strips.map { $0.source.y + $0.source.height }.max() ?? 0)
    }

    /// Degrees to turn the cover about the grip in the hand's part space so that its lower edge lies at `WatercolorArt.bookTilt`
    /// on the page (the strip's map is a turn and a scale, so a turn in part space is the same turn on the page; the Python
    /// mirror's `book_turn`).
    static func bookTurn(map: RigAffine, grip: CGPoint, scale: CGFloat) -> Double {
        let flat: [CGPoint] = bookCorners(grip: grip, scale: scale, inset: 0, turn: 0)
        let a: (x: Double, y: Double) = map.apply(x: Double(flat[0].x), y: Double(flat[0].y))
        let b: (x: Double, y: Double) = map.apply(x: Double(flat[1].x), y: Double(flat[1].y))
        let angle: Double = atan2(b.y - a.y, b.x - a.x) * 180 / Double.pi
        return WatercolorArt.bookTilt - angle
    }

    /// The cover's corners in the far hand's part space (lower left, lower right, upper right, upper left), `inset` PSD pixels
    /// inside the cover's edges, turned by `turn` degrees about the grip (the Python mirror's `book_quad`).
    static func bookCorners(grip: CGPoint, scale: CGFloat, inset: CGFloat, turn: Double) -> [CGPoint] {
        let size = CGSize(width: WatercolorArt.bookSize.width * scale, height: WatercolorArt.bookSize.height * scale)
        let reach: CGPoint = WatercolorArt.bookReach
        let left: CGFloat = grip.x - size.width * reach.x
        let right: CGFloat = grip.x + size.width * (1 - reach.x)
        let bottom: CGFloat = grip.y + size.height * reach.y
        let top: CGFloat = bottom - size.height
        let corners: [CGPoint] = [CGPoint(x: left + inset, y: bottom - inset), CGPoint(x: right - inset, y: bottom - inset),
                                  CGPoint(x: right - inset, y: top + inset), CGPoint(x: left + inset, y: top + inset)]
        let angle: Double = turn * Double.pi / 180
        let c = CGFloat(cos(angle)), s = CGFloat(sin(angle))
        return corners.map { corner in
            let dx: CGFloat = corner.x - grip.x, dy: CGFloat = corner.y - grip.y
            return CGPoint(x: grip.x + dx * c - dy * s, y: grip.y + dx * s + dy * c)
        }
    }

    /// A closed polygon through `points`.
    static func bookPath(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() { path.addLine(to: point) }
        path.closeSubpath()
        return path
    }

    /// The page block: a light sliver between the cover and an inner quadrilateral, along the upper and the far (right) edges
    /// (the cover's upper left, upper right and lower right corners, then back along the inner ones).
    static func bookPagesPath(grip: CGPoint, scale: CGFloat, turn: Double) -> Path {
        let outer: [CGPoint] = bookCorners(grip: grip, scale: scale, inset: 0, turn: turn)
        let inner: [CGPoint] = bookCorners(grip: grip, scale: scale, inset: WatercolorArt.bookPages, turn: turn)
        return bookPath([outer[3], outer[2], outer[1], inner[1], inner[2], inner[3]])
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
