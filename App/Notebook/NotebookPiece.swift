import Foundation
import SwiftUI

// The cards of the aged pad (D-UI-15 v3, 27 October 2026; mock-ups and rules in docs/specs/ui-mocks/yellow-pad/README.md):
// the information on Home and the detail pages sits on round-cornered, warm white cards with a smooth hand-cut edge, laid on
// the pad. They line up on shared edges with equal gaps, and depth separates them from the paper, not colour.
//
// Every value is in one place, to be retuned when the mock-ups change: the colours in tools/notebook-icons/tokens.json
// (`piece`, `piece-fringe`, `piece-contact-1`, `-2`, `piece-ambient`, `piece-lip`), the shape and the shadow in
// `NotebookPieceStyle.standard`, the ambient shadow's image in tools/watercolor-art/build_paper_art.py, the placement in the
// `NotebookMetrics` extension below.
//
// - A card is a shape, not an image: its size changes with the screen, the language and Dynamic Type. `CardPaper` walks the
//   card's rounded rectangle one point at a time and pushes each point in or out along the edge's normal by a seeded profile
//   table (`CardEdgeProfiles`, the mock's tables), so its edge keeps its grain at every size (within ±0.4 pt of the box).
// - Seeds are fixed per place (a constant at each call site), so a card never changes between launches and never animates.
// - Static layers only, as in the mock: the ambient shadow is a pre-blurred 9-slice image, the contact shadow two copies of
//   the outline; nothing blurs or runs per frame (`path(in:)` runs when the size changes).

/// One edge profile, decoded once from `CardEdgeProfiles`.
struct CardEdgeProfile: Sendable {
    /// Where on its tables the perimeter starts.
    let phase: Int
    /// The edge's offset from the box per point of perimeter, in steps of `CardEdgeProfiles.quantum` (outward positive).
    let edge: [Int8]
    /// The soft fringe's width beyond the edge, in the same steps.
    let fringe: [Int8]

    /// Every profile, one per seed (`seed` modulo their count picks one).
    static let all: [CardEdgeProfile] = CardEdgeProfiles.phases.indices.map { index in
        CardEdgeProfile(
            phase: CardEdgeProfiles.phases[index],
            edge: steps(CardEdgeProfiles.edges[index]),
            fringe: steps(CardEdgeProfiles.fringes[index])
        )
    }

    /// The profile for a seed; any integer works (negative seeds and seeds past the last profile wrap).
    static func seeded(_ seed: Int) -> CardEdgeProfile? {
        guard !all.isEmpty else { return nil }
        let count: Int = all.count
        return all[((seed % count) + count) % count]
    }

    /// The offset at a position on the perimeter, in points: the edge times `irregularity`, plus the fringe for the fringe's
    /// outline. The tables are periodic, so any position works. An undecodable table reads as zero (a plain rounded box).
    func offset(at position: Int, irregularity: CGFloat, includesFringe: Bool) -> CGFloat {
        guard !edge.isEmpty else { return 0 }
        let index: Int = ((position % edge.count) + edge.count) % edge.count
        var points = CGFloat(edge[index]) * irregularity
        if includesFringe, index < fringe.count {
            points += CGFloat(fringe[index])
        }
        return points * CGFloat(CardEdgeProfiles.quantum)
    }

    private static func steps(_ base64: String) -> [Int8] {
        guard let data = Data(base64Encoded: base64) else { return [] }
        return data.map { byte in Int8(bitPattern: byte) }
    }
}

/// The outline of a card: pure geometry, the walk of the mock's script (`perimeter` and `outline` in index.html), so the app
/// and the mock draw the same edges from the same tables.
enum CardEdgeOutline {
    /// A point on the box's perimeter and the box's outward normal there.
    struct Sample: Equatable {
        let x: CGFloat
        let y: CGFloat
        let normalX: CGFloat
        let normalY: CGFloat
    }

    /// The last points of the walk blend into the samples just before its start, so the outline closes without a step where
    /// the walk began (the tables are periodic only over their full length).
    static let seamBlend: Int = 24

    /// The outline's points in `rect`, clockwise from the end of the top leading corner, about one per point of perimeter.
    /// Deterministic: the same rect, profile and amounts give the same points. Empty for an empty rect.
    static func points(in rect: CGRect, profile: CardEdgeProfile, cornerRadius: CGFloat, irregularity: CGFloat,
                       includesFringe: Bool) -> [CGPoint] {
        guard rect.width > 0, rect.height > 0 else { return [] }
        let samples: [Sample] = perimeter(width: rect.width, height: rect.height, cornerRadius: cornerRadius)
        let count: Int = samples.count
        let blend: Int = min(seamBlend, count / 4)
        var points: [CGPoint] = []
        points.reserveCapacity(count)
        for (index, sample) in samples.enumerated() {
            var offset: CGFloat = profile.offset(at: profile.phase + index, irregularity: irregularity, includesFringe: includesFringe)
            if blend > 0, index >= count - blend {
                let progress = CGFloat(index - (count - blend) + 1) / CGFloat(blend)
                let weight: CGFloat = progress * progress * (3 - 2 * progress)
                let start: CGFloat = profile.offset(at: profile.phase + index - count, irregularity: irregularity,
                                                    includesFringe: includesFringe)
                offset += (start - offset) * weight
            }
            points.append(CGPoint(x: rect.minX + sample.x + sample.normalX * offset, y: rect.minY + sample.y + sample.normalY * offset))
        }
        return points
    }

    /// The box's rounded-rectangle perimeter, clockwise from the end of the top leading corner, one sample per point (each
    /// side at least one, each corner at least two). The radius is capped at half the shorter side.
    static func perimeter(width: CGFloat, height: CGFloat, cornerRadius: CGFloat) -> [Sample] {
        let radius: CGFloat = max(0, min(cornerRadius, min(width, height) / 2))
        let quarter: Double = .pi / 2
        var samples: [Sample] = []
        func side(from start: CGPoint, to end: CGPoint, normalX: CGFloat, normalY: CGFloat) {
            let dx = Double(end.x - start.x)
            let dy = Double(end.y - start.y)
            let steps: Int = max(1, Int((dx * dx + dy * dy).squareRoot().rounded()))
            for step in 0..<steps {
                let t = CGFloat(step) / CGFloat(steps)
                samples.append(Sample(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t, normalX: normalX,
                                      normalY: normalY))
            }
        }
        func corner(centerX: CGFloat, centerY: CGFloat, from startAngle: Double, to endAngle: Double) {
            let steps: Int = max(2, Int((Double(radius) * abs(endAngle - startAngle)).rounded()))
            for step in 0..<steps {
                let angle: Double = startAngle + (endAngle - startAngle) * Double(step) / Double(steps)
                let normalX = CGFloat(cos(angle))
                let normalY = CGFloat(sin(angle))
                samples.append(Sample(x: centerX + radius * normalX, y: centerY + radius * normalY, normalX: normalX, normalY: normalY))
            }
        }
        side(from: CGPoint(x: radius, y: 0), to: CGPoint(x: width - radius, y: 0), normalX: 0, normalY: -1)
        corner(centerX: width - radius, centerY: radius, from: -quarter, to: 0)
        side(from: CGPoint(x: width, y: radius), to: CGPoint(x: width, y: height - radius), normalX: 1, normalY: 0)
        corner(centerX: width - radius, centerY: height - radius, from: 0, to: quarter)
        side(from: CGPoint(x: width - radius, y: height), to: CGPoint(x: radius, y: height), normalX: 0, normalY: 1)
        corner(centerX: radius, centerY: height - radius, from: quarter, to: 2 * quarter)
        side(from: CGPoint(x: 0, y: height - radius), to: CGPoint(x: 0, y: radius), normalX: -1, normalY: 0)
        corner(centerX: radius, centerY: radius, from: 2 * quarter, to: 3 * quarter)
        return samples
    }
}

/// A card's outline in its rect: the cut edge (`.edge`) or the edge plus the soft fringe beyond it (`.fringe`). A rounded
/// rectangle with the style's corner radius, its edge within ±0.4 pt of the box at irregularity 1 (90% within ±0.25 pt); the
/// fringe reaches 0.15-0.35 pt further out. So the shape draws a little outside its rect.
struct CardPaper: Shape {
    enum Outline: Sendable {
        case edge
        case fringe
    }

    let seed: Int
    let outline: Outline
    let cornerRadius: CGFloat
    let irregularity: CGFloat

    init(seed: Int, outline: Outline = .edge, style: NotebookPieceStyle = .standard) {
        self.seed = seed
        self.outline = outline
        self.cornerRadius = style.cornerRadius
        self.irregularity = style.irregularity
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let profile = CardEdgeProfile.seeded(seed) else {
            path.addRoundedRect(in: rect, cornerSize: CGSize(width: cornerRadius, height: cornerRadius))
            return path
        }
        let points: [CGPoint] = CardEdgeOutline.points(
            in: rect, profile: profile, cornerRadius: cornerRadius, irregularity: irregularity, includesFringe: outline == .fringe
        )
        guard !points.isEmpty else { return path }
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// How the cards look, in one place (the colours are the `piece*` tokens). The values are the yellow-pad README v3's.
struct NotebookPieceStyle: Sendable {
    /// The wide ambient shadow: the 9-slice image `piece-ambient` (made by build_paper_art.py; its `margin` and `cap` must match
    /// the image's), placed over the card shrunk by `spread`, grown by `margin`, and moved `drop` points down.
    struct Ambient: Sendable {
        let margin: CGFloat
        let cap: CGFloat
        let drop: CGFloat
        let spread: CGFloat
    }

    /// Every corner's radius.
    let cornerRadius: CGFloat
    /// How far the edge departs from a clean rounded rectangle, as a share of the tables' (1: within ±0.4 pt).
    let irregularity: CGFloat
    /// The contact shadow: the outline drawn this far down, twice (`piece-contact-1`, then `piece-contact-2`), with no blur.
    let contactDrops: (near: CGFloat, far: CGFloat)
    /// The night's lighter top edge: the outline drawn this far up, under the card (`piece-lip`, clear in light).
    let lipRise: CGFloat
    let lightAmbient: Ambient
    let darkAmbient: Ambient

    /// README v3 "The cards": one 16-pt radius, a smooth hand-cut edge, a two-layer shadow (light σ 7 pt and 4 pt down, dark
    /// σ 10 pt and 6 pt down, spread −2).
    static let standard = NotebookPieceStyle(
        cornerRadius: 16,
        irregularity: 1,
        contactDrops: (near: 0.6, far: 1.4),
        lipRise: 0.6,
        lightAmbient: Ambient(margin: 21, cap: 45, drop: 4, spread: 2),
        darkAmbient: Ambient(margin: 30, cap: 54, drop: 6, spread: 2)
    )

    func ambient(_ scheme: ColorScheme) -> Ambient {
        scheme == .dark ? darkAmbient : lightAmbient
    }
}

/// The card itself, bottom to top as in the mock: the ambient shadow, the contact shadow's two copies and (at night) the lip,
/// the fringe, the card, and the pressed wash when its row is pressed. Decoration: hidden from VoiceOver and never hit-tested
/// (the content or the button over it takes the taps). Reduce Transparency draws the fringe opaque.
struct NotebookPiece: View {
    let seed: Int
    var style: NotebookPieceStyle = .standard
    var showsShadow: Bool = true
    var isPressed: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if showsShadow {
                ambientShadow
                outline(.fringe)
                    .fill(NotebookColor.pieceContact2.color)
                    .offset(x: 0, y: style.contactDrops.far)
                outline(.fringe)
                    .fill(NotebookColor.pieceContact1.color)
                    .offset(x: 0, y: style.contactDrops.near)
                outline(.fringe)
                    .fill(NotebookColor.pieceLip.color)
                    .offset(x: 0, y: -style.lipRise)
            }
            outline(.fringe)
                .fill(reduceTransparency ? NotebookColor.piece.color : NotebookColor.pieceFringe.color)
            outline(.edge)
                .fill(NotebookColor.piece.color)
            if isPressed {
                outline(.edge)
                    .fill(NotebookColor.penWashStrong.color)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func outline(_ outline: CardPaper.Outline) -> CardPaper {
        CardPaper(seed: seed, outline: outline, style: style)
    }

    /// The 9-slice, tinted: its frame is the card's shrunk by the spread and grown by the blur's margin, moved down.
    private var ambientShadow: some View {
        let ambient: NotebookPieceStyle.Ambient = style.ambient(colorScheme)
        let inset: CGFloat = ambient.spread - ambient.margin
        return Image(decorative: "piece-ambient")
            .renderingMode(.template)
            .resizable(capInsets: EdgeInsets(top: ambient.cap, leading: ambient.cap, bottom: ambient.cap, trailing: ambient.cap),
                       resizingMode: .stretch)
            .foregroundStyle(NotebookColor.pieceAmbient.color)
            .padding(EdgeInsets(top: inset + ambient.drop, leading: inset, bottom: inset - ambient.drop, trailing: inset))
    }
}

extension View {
    /// Lays this view on a card (D-UI-15 v3): the card is the view's bounds grown by `outset` on each side (negative values
    /// shrink it), in `NotebookPieceStyle.standard`. `seed` is a constant at each call site. The card grows with the content,
    /// so it is Dynamic Type safe. `shadow: false` lays it flat on the pad; `isPressed` lays the pressed wash over it.
    func notebookPiece(seed: Int, outset: EdgeInsets = EdgeInsets(), shadow: Bool = true, isPressed: Bool = false) -> some View {
        background {
            NotebookPiece(seed: seed, showsShadow: shadow, isPressed: isPressed)
                .padding(EdgeInsets(top: -outset.top, leading: -outset.leading, bottom: -outset.bottom, trailing: -outset.trailing))
        }
    }
}

/// A row that is one button on its own card (Home's Notes entries): pressed, the card takes the stronger pen wash inside its
/// edge. The whole row stays the tap target.
struct NotebookPieceRowButtonStyle: ButtonStyle {
    let seed: Int
    let outset: EdgeInsets

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .notebookPiece(seed: seed, outset: outset, isPressed: configuration.isPressed)
            .contentShape(.rect)
            // Motion: the press only (docs/specs/notebook-motion.md, "Stamps press").
            .stampPress(configuration.isPressed, as: .row)
    }
}

extension NotebookMetrics {
    // Where the cards sit (D-UI-15 v3, README "The cards"), all in one place. Seeds by place: Home's verdict card 1, its
    // actions strip 4, the Notes entries 7-10 (slope, weather, today's road, body age); the slope page's cards 3, 6 and 8.

    /// Every Home card (the verdict, each Notes entry, the actions strip) runs from this far inside the screen's leading edge
    /// to this far inside its trailing edge (16-386 pt on a 402-pt screen); so does every detail card's trailing edge.
    static let pieceInset: CGFloat = 16
    /// Pad between cards, the same everywhere.
    static let pieceSpacing: CGFloat = 12
    /// Text keeps this much card to its right (and a detail card this much to its left).
    static let pieceTextInset: CGFloat = 16
    /// Home's text ends this far from the screen's edge (370 pt on a 402-pt screen).
    static let pieceTextTrailing: CGFloat = pieceInset + pieceTextInset
    /// A Home card's left column (16-60 pt): "Today" and the entries' icons sit in it, centred at 38 pt.
    static let pieceColumnWidth: CGFloat = marginColumn - pieceInset
    /// A Home card around a view that spans the screen.
    static let homePieceOutset = EdgeInsets(top: 0, leading: -pieceInset, bottom: 0, trailing: -pieceInset)
    /// How far Home's actions strip reaches beyond its buttons on every side (66 pt tall around the 50-pt buttons).
    static let actionStripPadding: CGFloat = 8
    /// The strip's buttons start and end this far from the screen's edges.
    static let actionStripContentInset: CGFloat = pieceInset + actionStripPadding
    /// Start focus's outline on the strip, concentric with the strip's corners (16 − 8 = 8 pt).
    static let actionStripButtonCornerRadius: CGFloat = NotebookPieceStyle.standard.cornerRadius - actionStripPadding
    /// A detail sheet's text column ends this far from the sheet's trailing edge (`DetailSheetFrame`).
    static let sheetTextTrailing: CGFloat = 22
    /// A detail card's leading edge, just covering the margin rule (56-386 pt on a 402-pt screen).
    static let detailPieceLeading: CGFloat = 56
    /// A detail card around the sheet's text column, and the extra trailing padding that keeps its text 16 pt inside it.
    static let detailPieceOutset = EdgeInsets(
        top: 0, leading: textLeading - detailPieceLeading, bottom: 0, trailing: sheetTextTrailing - pieceInset
    )
    static let detailPieceTextTrailing: CGFloat = pieceTextInset - (sheetTextTrailing - pieceInset)
}

#if DEBUG
/// Preview: the twelve seeds at three sizes on the pad, each with its box outlined in pen (so the edge can be checked against
/// the box); light and dark.
private struct NotebookPiecePreview: View {
    private static let sizes: [CGSize] = [CGSize(width: 320, height: 66), CGSize(width: 150, height: 66), CGSize(width: 340, height: 180)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
                ForEach(0..<12, id: \.self) { seed in
                    let size: CGSize = Self.sizes[seed % Self.sizes.count]
                    Text(verbatim: "Seed \(seed), \(Int(size.width)) × \(Int(size.height))")
                        .notebookText(.body)
                        .padding(14)
                        .frame(width: size.width, height: size.height, alignment: .topLeading)
                        .notebookPiece(seed: seed)
                        .overlay {
                            Rectangle()
                                .stroke(NotebookColor.pen.color.opacity(0.35), lineWidth: 0.5)
                        }
                }
            }
            .padding(.leading, NotebookMetrics.pieceInset)
            .padding(.vertical, 24)
        }
        .notebookPage()
    }
}

#Preview("Notebook cards, light") {
    NotebookPiecePreview()
}

#Preview("Notebook cards, dark") {
    NotebookPiecePreview()
        .preferredColorScheme(.dark)
}
#endif
