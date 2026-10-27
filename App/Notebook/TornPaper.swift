import Foundation
import SwiftUI

// The paper pieces of the yellow pad (D-UI-15, 27 October 2026; first mock-ups and rules in docs/specs/ui-mocks/yellow-pad/,
// revised the same day): the information on Home and the detail pages sits on a few off-white pieces of paper laid on the pad,
// separated from it by a soft warm two-layer shadow, with gently irregular (deckled) edges. The picture is recessed into the pad.
//
// Every value of the look is in one place, to be retuned when the revised mock-ups land: the colours in
// tools/notebook-icons/tokens.json (`patch`, `patch-fringe`, `patch-shadow`, `patch-ambient`, `well-shadow`, `well-light`),
// the edge and the shadows in `NotebookScrapStyle.standard`, the well in `NotebookWellStyle.standard`, the placement in the
// `NotebookMetrics` extension below.
//
// - A piece is a shape, not an image: its size changes with the screen, the language and Dynamic Type, and one stretched image
//   would stretch the edge with it. `TornPaper` walks the piece's rounded rectangle one point at a time and pushes each point
//   in or out along the edge's normal by a seeded profile table (`TornPaperProfiles`, the mock's tables), scaled by the style's
//   irregularity, so the edge keeps its grain at every size.
// - Seeds are fixed per place (a constant at each call site), so a piece never changes between launches and never animates.
// - Nothing runs per frame: `path(in:)` runs when the size changes; the shadows and the well are static.

/// One edge profile, decoded once from `TornPaperProfiles`.
struct TornPaperProfile: Sendable {
    /// Where on its tables the perimeter starts.
    let phase: Int
    /// Corner radii in points: top leading, top trailing, bottom trailing, bottom leading.
    let corners: [CGFloat]
    /// The edge's offset from the box per point of perimeter, in steps of `TornPaperProfiles.quantum` (outward positive).
    let edge: [Int8]
    /// The fibre fringe's width beyond the edge, in the same steps.
    let fringe: [Int8]

    /// Every profile, one per seed (`seed` modulo their count picks one).
    static let all: [TornPaperProfile] = TornPaperProfiles.phases.indices.map { index in
        TornPaperProfile(
            phase: TornPaperProfiles.phases[index],
            corners: TornPaperProfiles.corners[index].map { CGFloat($0) },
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

/// The outline of a piece: pure geometry, the same walk as the mock's script (`perimeter` and `outline` in
/// docs/specs/ui-mocks/yellow-pad/index.html), so at irregularity 1 the app and the mock draw the same edges.
enum TornPaperOutline {
    /// A point on the box's perimeter and the box's outward normal there.
    struct Sample: Equatable {
        let x: CGFloat
        let y: CGFloat
        let normalX: CGFloat
        let normalY: CGFloat
    }

    /// The last points of the walk blend into the samples just before its start, so the outline closes without a step where
    /// the walk began (the mock's outline can jump there; the tables are periodic only over their full length).
    static let seamBlend: Int = 24

    /// The outline's points in `rect`, clockwise from the end of the top leading corner, about one per point of perimeter.
    /// Deterministic: the same rect, profile and amounts give the same points. Empty for an empty rect.
    static func points(in rect: CGRect, profile: TornPaperProfile, irregularity: CGFloat, fringe: CGFloat) -> [CGPoint] {
        guard rect.width > 0, rect.height > 0 else { return [] }
        let samples: [Sample] = perimeter(width: rect.width, height: rect.height, corners: profile.corners)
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
    /// side at least one, each corner at least two): the mock's `perimeter(w, h, r)`. Corner radii are capped at half a side.
    static func perimeter(width: CGFloat, height: CGFloat, corners: [CGFloat]) -> [Sample] {
        let cap: CGFloat = min(width, height) / 2
        let radius: [CGFloat] = (0..<4).map { index in index < corners.count ? max(0, min(corners[index], cap)) : 0 }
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
        func corner(centerX: CGFloat, centerY: CGFloat, radius: CGFloat, from startAngle: Double, to endAngle: Double) {
            let steps: Int = max(2, Int((Double(radius) * abs(endAngle - startAngle)).rounded()))
            for step in 0..<steps {
                let angle: Double = startAngle + (endAngle - startAngle) * Double(step) / Double(steps)
                let normalX = CGFloat(cos(angle))
                let normalY = CGFloat(sin(angle))
                samples.append(Sample(x: centerX + radius * normalX, y: centerY + radius * normalY, normalX: normalX, normalY: normalY))
            }
        }
        side(from: CGPoint(x: radius[0], y: 0), to: CGPoint(x: width - radius[1], y: 0), normalX: 0, normalY: -1)
        corner(centerX: width - radius[1], centerY: radius[1], radius: radius[1], from: -quarter, to: 0)
        side(from: CGPoint(x: width, y: radius[1]), to: CGPoint(x: width, y: height - radius[2]), normalX: 1, normalY: 0)
        corner(centerX: width - radius[2], centerY: height - radius[2], radius: radius[2], from: 0, to: quarter)
        side(from: CGPoint(x: width - radius[2], y: height), to: CGPoint(x: radius[3], y: height), normalX: 0, normalY: 1)
        corner(centerX: radius[3], centerY: height - radius[3], radius: radius[3], from: quarter, to: 2 * quarter)
        side(from: CGPoint(x: 0, y: height - radius[3]), to: CGPoint(x: 0, y: radius[0]), normalX: -1, normalY: 0)
        corner(centerX: radius[0], centerY: radius[0], radius: radius[0], from: 2 * quarter, to: 3 * quarter)
        return samples
    }
}

/// A piece's outline in its rect: the edge (`.edge`) or the edge plus the fibre fringe beyond it (`.fringe`). The edge's grain
/// is the same at every size: the rect sets the box and the profile pushes its edge in and out by up to 2.85 pt times
/// `irregularity` (90% within 1.75 pt times it); the fringe reaches up to 1.9 pt times `fringe` further out. So the shape draws
/// a little outside its rect.
struct TornPaper: Shape {
    enum Outline: Sendable {
        case edge
        case fringe
    }

    let seed: Int
    let outline: Outline
    /// 0: a clean rounded box; 1: the mock's torn edge.
    let irregularity: CGFloat
    /// The fringe's width as a share of the tables' (the `.fringe` outline only).
    let fringe: CGFloat

    init(seed: Int, outline: Outline = .edge, irregularity: CGFloat = 1, fringe: CGFloat = 1) {
        self.seed = seed
        self.outline = outline
        self.irregularity = irregularity
        self.fringe = fringe
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let profile = TornPaperProfile.seeded(seed) else {
            path.addRect(rect)
            return path
        }
        let fringeScale: CGFloat = outline == .fringe ? fringe : 0
        let points: [CGPoint] = TornPaperOutline.points(in: rect, profile: profile, irregularity: irregularity, fringe: fringeScale)
        guard !points.isEmpty else { return path }
        path.addLines(points)
        path.closeSubpath()
        return path
    }
}

/// How the pieces look: the edge and the shadow, in one place (the colours are the `patch*` tokens). Retune `standard` when
/// the revised mock-ups land.
struct NotebookScrapStyle: Sendable {
    /// One layer of the drop shadow (`radius` is SwiftUI's shadow radius; the offset in points).
    struct Shadow: Sendable {
        let radius: CGFloat
        let x: CGFloat
        let y: CGFloat
    }

    /// How far the edge departs from a clean rounded box: 0 none, 1 the first mock's torn edge (up to 2.85 pt).
    let irregularity: CGFloat
    /// The fibre fringe beyond the edge, as a share of the tables' width (0: none; 1: the first mock's 0.55-1.9 pt band).
    let fringe: CGFloat
    /// The near layer: tight, close under the piece (`patch-shadow`).
    let contactShadow: Shadow
    /// The far layer: soft and wide (`patch-ambient`).
    let ambientShadow: Shadow

    /// Roger's revision of 27 October 2026: gentle deckled edges, no fringe, a soft warm two-layer shadow. Placeholder values.
    static let standard = NotebookScrapStyle(
        irregularity: 0.35,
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
        TornPaper(seed: seed, outline: .edge, irregularity: style.irregularity, fringe: style.fringe)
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
                TornPaper(seed: seed, outline: .fringe, irregularity: style.irregularity, fringe: style.fringe)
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
    /// values shrink it), its edge within a few points of that box (`NotebookScrapStyle.standard`). `seed` is a constant at each
    /// call site. The piece grows with the content, so it is Dynamic Type safe. `shadow: false` lays it flat on the pad;
    /// `isPressed` lays the pressed wash over it.
    func notebookScrap(seed: Int, outset: EdgeInsets = EdgeInsets(), shadow: Bool = true, isPressed: Bool = false) -> some View {
        background {
            NotebookScrap(seed: seed, showsShadow: shadow, isPressed: isPressed)
                .padding(EdgeInsets(top: -outset.top, leading: -outset.leading, bottom: -outset.bottom, trailing: -outset.trailing))
        }
    }
}

/// How the recessed well looks, in one place (the colours are `well-shadow` and `well-light`): a shallow well pressed into the
/// pad, lit from the top leading corner, so its top and leading walls are in shadow and its bottom and trailing walls catch the
/// light. Retune `standard` when the revised mock-ups land.
struct NotebookWellStyle: Sendable {
    /// The well's corner radius.
    let cornerRadius: CGFloat
    /// The inner shadow: a band this wide along the walls, blurred, moved this far down and right (into the well).
    let shadowWidth: CGFloat
    let shadowBlur: CGFloat
    let shadowOffset: CGSize
    /// The lit walls: the same, moved up and left.
    let lightWidth: CGFloat
    let lightBlur: CGFloat
    let lightOffset: CGSize

    /// Roger's revision of 27 October 2026: a shallow well, top-left light. Placeholder values.
    static let standard = NotebookWellStyle(
        cornerRadius: 10,
        shadowWidth: 6, shadowBlur: 3, shadowOffset: CGSize(width: 1.5, height: 2),
        lightWidth: 2, lightBlur: 1, lightOffset: CGSize(width: -1, height: -1)
    )
}

/// The well's walls, drawn over what sits in it: static (it does not depend on the picture under it, so it is not redrawn as
/// the figure walks), hidden from VoiceOver and never hit-tested.
struct NotebookWell: View {
    var style: NotebookWellStyle = .standard

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
        ZStack {
            shape
                .stroke(NotebookColor.wellShadow.color, lineWidth: style.shadowWidth)
                .blur(radius: style.shadowBlur)
                .offset(style.shadowOffset)
            shape
                .stroke(NotebookColor.wellLight.color, lineWidth: style.lightWidth)
                .blur(radius: style.lightBlur)
                .offset(style.lightOffset)
        }
        .mask { shape }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Sets this view into a shallow well pressed into the pad (D-UI-15 as revised: Home's picture): the well is the view's
    /// bounds, its walls drawn over it (`NotebookWellStyle.standard`).
    func notebookWell() -> some View {
        overlay {
            NotebookWell()
        }
    }
}

extension NotebookMetrics {
    // Where the pieces sit (D-UI-15). Seeds by place: Home's verdict piece 1, its actions strip 4, its Notes piece 7; the slope
    // detail page's pieces 3, 6 and 8.

    /// A piece's leading edge on Home and the detail pages: just covering the double margin rule (59-63).
    static let scrapLeading: CGFloat = 56
    /// A Home piece's trailing edge from the screen's.
    static let scrapTrailing: CGFloat = 6
    /// Pad between pieces.
    static let scrapSpacing: CGFloat = 12
    /// From the right edge of Home's text to the screen's: the text sits 16 pt inside its piece (at least 14).
    static let scrapTextTrailing: CGFloat = 22
    /// How far Home's actions strip reaches beyond its buttons.
    static let actionStripOutset: CGFloat = 8
}

#if DEBUG
/// Preview: the twelve seeds at three sizes on the pad, each with its box outlined in pen (so the edge can be checked against
/// the box), and a well; light and dark.
private struct TornPaperPreview: View {
    private static let sizes: [CGSize] = [CGSize(width: 320, height: 66), CGSize(width: 150, height: 66), CGSize(width: 340, height: 180)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NotebookMetrics.scrapSpacing) {
                Color.clear
                    .frame(width: 320, height: 120)
                    .notebookWell()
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
            .padding(.leading, NotebookMetrics.scrapLeading)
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
