import Foundation
import SwiftUI

// The paper pieces of the yellow pad (D-UI-15, 27 October 2026; mock-ups in docs/specs/ui-mocks/yellow-pad/, revised twice the
// same day): the information on Home and the detail pages sits on a few off-white pieces laid on the pad, soft, generously
// rounded cards that line up and keep equal gaps, separated from the pad by a soft warm two-layer shadow.
//
// Every value of the look is in one place, to be retuned when the designer's mock-ups land: the colours in
// tools/notebook-icons/tokens.json (`patch`, `patch-fringe`, `patch-shadow`, `patch-ambient`), the shape and the shadow in
// `NotebookScrapStyle.standard`, the placement in the `NotebookMetrics` extension below. (Home's picture is not a piece: it is
// sunk into the pad by two static overlays, `wash-recess-shadow` and `wash-recess-lip`, see `HomePicture`.)
//
// - A piece is a shape, not an image: its size changes with the screen, the language and Dynamic Type. `TornPaper` walks the
//   piece's rounded rectangle one point at a time and pushes each point in or out along the edge's normal by a seeded profile
//   table (`TornPaperProfiles`, the first mock's tables), scaled by the style's irregularity, so any deckle keeps its grain at
//   every size. At the standard's irregularity the edge is barely off a clean rounded rectangle.
// - Seeds are fixed per place (a constant at each call site), so a piece never changes between launches and never animates.
// - Nothing runs per frame: `path(in:)` runs when the size changes and the shadows are static.

/// One edge profile, decoded once from `TornPaperProfiles`.
struct TornPaperProfile: Sendable {
    /// Where on its tables the perimeter starts.
    let phase: Int
    /// The edge's offset from the box per point of perimeter, in steps of `TornPaperProfiles.quantum` (outward positive).
    let edge: [Int8]
    /// The fibre fringe's width beyond the edge, in the same steps.
    let fringe: [Int8]

    /// Every profile, one per seed (`seed` modulo their count picks one).
    static let all: [TornPaperProfile] = TornPaperProfiles.phases.indices.map { index in
        TornPaperProfile(
            phase: TornPaperProfiles.phases[index],
            edge: steps(TornPaperProfiles.edges[index]),
            fringe: steps(TornPaperProfiles.fringes[index])
        )
    }

    /// The profile for a seed; any integer works (negative seeds and seeds past the last profile wrap).
    static func seeded(_ seed: Int) -> TornPaperProfile? {
        guard !all.isEmpty else { return nil }
        let count: Int = all.count
        return all[((seed % count) + count) % count]
    }

    /// The offset at a position on the perimeter, in points: the edge times `irregularity`, plus the fringe times `fringe`. The
    /// tables are periodic, so any position works. An undecodable table reads as zero (a plain rounded box).
    func offset(at position: Int, irregularity: CGFloat, fringe fringeScale: CGFloat) -> CGFloat {
        guard !edge.isEmpty else { return 0 }
        let index: Int = ((position % edge.count) + edge.count) % edge.count
        var points = CGFloat(edge[index]) * irregularity
        if fringeScale > 0, index < fringe.count {
            points += CGFloat(fringe[index]) * fringeScale
        }
        return points * CGFloat(TornPaperProfiles.quantum)
    }

    private static func steps(_ base64: String) -> [Int8] {
        guard let data = Data(base64Encoded: base64) else { return [] }
        return data.map { byte in Int8(bitPattern: byte) }
    }
}

/// The outline of a piece: pure geometry, the walk of the first mock's script (`perimeter` and `outline`), so at irregularity 1
/// and the mock's corner radii the app and that mock drew the same edges.
enum TornPaperOutline {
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
    static func points(in rect: CGRect, profile: TornPaperProfile, cornerRadius: CGFloat, irregularity: CGFloat,
                       fringe: CGFloat) -> [CGPoint] {
        guard rect.width > 0, rect.height > 0 else { return [] }
        let samples: [Sample] = perimeter(width: rect.width, height: rect.height, cornerRadius: cornerRadius)
        let count: Int = samples.count
        let blend: Int = min(seamBlend, count / 4)
        var points: [CGPoint] = []
        points.reserveCapacity(count)
        for (index, sample) in samples.enumerated() {
            var offset: CGFloat = profile.offset(at: profile.phase + index, irregularity: irregularity, fringe: fringe)
            if blend > 0, index >= count - blend {
                let progress = CGFloat(index - (count - blend) + 1) / CGFloat(blend)
                let weight: CGFloat = progress * progress * (3 - 2 * progress)
                let start: CGFloat = profile.offset(at: profile.phase + index - count, irregularity: irregularity, fringe: fringe)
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

/// A piece's outline in its rect: the edge (`.edge`) or the edge plus the fibre fringe beyond it (`.fringe`). A rounded
/// rectangle with `cornerRadius`, its edge pushed in and out by up to 2.85 pt times `irregularity` (90% within 1.75 pt times
/// it); the fringe reaches up to 1.9 pt times `fringe` further out. So the shape can draw a little outside its rect.
struct TornPaper: Shape {
    enum Outline: Sendable {
        case edge
        case fringe
    }

    let seed: Int
    let outline: Outline
    let cornerRadius: CGFloat
    /// 0: a clean rounded rectangle; 1: the first mock's torn edge.
    let irregularity: CGFloat
    /// The fringe's width as a share of the tables' (the `.fringe` outline only).
    let fringe: CGFloat

    init(seed: Int, outline: Outline = .edge, style: NotebookScrapStyle = .standard) {
        self.seed = seed
        self.outline = outline
        self.cornerRadius = style.cornerRadius
        self.irregularity = style.irregularity
        self.fringe = style.fringe
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let profile = TornPaperProfile.seeded(seed) else {
            path.addRoundedRect(in: rect, cornerSize: CGSize(width: cornerRadius, height: cornerRadius))
            return path
        }
        let fringeScale: CGFloat = outline == .fringe ? fringe : 0
        let points: [CGPoint] = TornPaperOutline.points(
            in: rect, profile: profile, cornerRadius: cornerRadius, irregularity: irregularity, fringe: fringeScale
        )
        guard !points.isEmpty else { return path }
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// How the pieces look, in one place (the colours are the `patch*` tokens). Retune `standard` when the designer's mock-ups land.
struct NotebookScrapStyle: Sendable {
    /// One layer of the drop shadow (`radius` is SwiftUI's shadow radius; the offset in points).
    struct Shadow: Sendable {
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }

    /// Every corner's radius.
    let cornerRadius: CGFloat
    /// How far the edge departs from a clean rounded rectangle: 0 none, 1 the first mock's torn edge (up to 2.85 pt).
    let irregularity: CGFloat
    /// The fibre fringe beyond the edge, as a share of the tables' width (0: none; 1: the first mock's 0.55-1.9 pt band).
    let fringe: CGFloat
    /// The near layer: tight, close under the piece (`patch-shadow`).
    let contactShadow: Shadow
    /// The far layer: soft and wide (`patch-ambient`).
    let ambientShadow: Shadow

    /// Roger's feedback of 27 October 2026 (not boxy, neat and tidy): a soft, generously rounded card with a barely visible
    /// deckle and no fringe, on a soft warm two-layer shadow. Placeholder values.
    static let standard = NotebookScrapStyle(
        cornerRadius: 14,
        irregularity: 0.08,
        fringe: 0,
        contactShadow: Shadow(radius: 0.8, x: 0, y: 0.6),
        ambientShadow: Shadow(radius: 6, x: 0, y: 2.5)
    )
}

/// The piece itself: the shadow's two layers (optional), the fringe (when the style has one) and the paper, with the pressed
/// wash on top when its row is pressed. Decoration: hidden from VoiceOver and never hit-tested (the content or the button over
/// it takes the taps). Reduce Transparency draws the fringe opaque.
struct NotebookScrap: View {
    let seed: Int
    var style: NotebookScrapStyle = .standard
    var showsShadow: Bool = true
    var isPressed: Bool = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var paper: TornPaper {
        TornPaper(seed: seed, outline: .edge, style: style)
    }

    var body: some View {
        ZStack {
            if showsShadow {
                paper
                    .fill(NotebookColor.patch.color)
                    .shadow(color: NotebookColor.patchAmbient.color, radius: style.ambientShadow.radius, x: style.ambientShadow.x,
                            y: style.ambientShadow.y)
                paper
                    .fill(NotebookColor.patch.color)
                    .shadow(color: NotebookColor.patchShadow.color, radius: style.contactShadow.radius, x: style.contactShadow.x,
                            y: style.contactShadow.y)
            }
            if style.fringe > 0 {
                TornPaper(seed: seed, outline: .fringe, style: style)
                    .fill(reduceTransparency ? NotebookColor.patch.color : NotebookColor.patchFringe.color)
            }
            paper
                .fill(NotebookColor.patch.color)
            if isPressed {
                paper
                    .fill(NotebookColor.penWashStrong.color)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Lays this view on a paper piece (D-UI-15): the piece is the view's bounds grown by `outset` on each side (negative
    /// values shrink it), in `NotebookScrapStyle.standard`. `seed` is a constant at each call site. The piece grows with the
    /// content, so it is Dynamic Type safe. `shadow: false` lays it flat on the pad; `isPressed` lays the pressed wash over it.
    func notebookScrap(seed: Int, outset: EdgeInsets = EdgeInsets(), shadow: Bool = true, isPressed: Bool = false) -> some View {
        background {
            NotebookScrap(seed: seed, showsShadow: shadow, isPressed: isPressed)
                .padding(EdgeInsets(top: -outset.top, leading: -outset.leading, bottom: -outset.bottom, trailing: -outset.trailing))
        }
    }
}

/// A row that is one button on its own piece (Home's Notes entries): pressed, the piece takes the stronger pen wash inside its
/// rounded edge. The whole row stays the tap target.
struct NotebookScrapRowButtonStyle: ButtonStyle {
    let seed: Int
    let outset: EdgeInsets

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .notebookScrap(seed: seed, outset: outset, isPressed: configuration.isPressed)
            .contentShape(.rect)
    }
}

extension NotebookMetrics {
    // Where the pieces sit (D-UI-15), all in one place. Seeds by place: Home's verdict piece 1, its actions strip 4, the Notes
    // entries 7-10 (slope, weather, today's road, body age); the slope detail page's pieces 3, 6 and 8.

    /// Every Home piece (the verdict, each Notes entry, the actions strip) runs from this far inside the screen's leading edge
    /// to this far inside its trailing edge, so they line up; so does every detail piece's trailing edge.
    static let pieceInset: CGFloat = 6
    /// Pad between pieces, the same everywhere.
    static let pieceSpacing: CGFloat = 12
    /// Home's text ends this far from the screen's edge: 16 pt inside its piece.
    static let pieceTextTrailing: CGFloat = 22
    /// A Home piece around a view that spans the screen.
    static let homePieceOutset = EdgeInsets(top: 0, leading: -pieceInset, bottom: 0, trailing: -pieceInset)
    /// Home's actions strip around the footer's buttons (16 pt from either edge): out to `pieceInset`, 8 pt above and below.
    static let actionStripOutset = EdgeInsets(
        top: 8, leading: trailingGutter - pieceInset, bottom: 8, trailing: trailingGutter - pieceInset
    )
    /// A detail page's piece around its text column (72 pt to 22 pt from the sheet's edge): from 56 pt, just covering the margin
    /// rule, to `pieceInset` from the edge.
    static let detailPieceOutset = EdgeInsets(top: 0, leading: textLeading - 56, bottom: 0, trailing: 22 - pieceInset)
}

#if DEBUG
/// Preview: the twelve seeds at three sizes on the pad, each with its box outlined in pen (so the edge can be checked against
/// the box); light and dark.
private struct TornPaperPreview: View {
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
                        .notebookScrap(seed: seed)
                        .overlay {
                            Rectangle()
                                .stroke(NotebookColor.pen.color.opacity(0.35), lineWidth: 0.5)
                        }
                }
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.vertical, 24)
        }
        .notebookPage()
    }
}

#Preview("Paper pieces, light") {
    TornPaperPreview()
}

#Preview("Paper pieces, dark") {
    TornPaperPreview()
        .preferredColorScheme(.dark)
}
#endif
