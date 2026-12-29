import AppPresentation
import SceneRendering
import SwiftUI
import VitalsCore

/// "How rested your body is", the Recovery page's card (`RecoveryScale`): one road that gets steeper, today's person standing where today
/// stands on it, and under it the four words in four equal columns, today's in the page's pen. No tiles and no ring: four small roads read
/// as four nights that look alike to the first people who saw them (25 December 2026).
struct RecoveryRoadCard: View {
    let tier: StatusTier
    /// Who stands in the picture today (`HomeReadouts.drawnPerson`); nil: the child, as there.
    let person: FigureAgeLevel?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        PageCard(Text("detail.slope.scale")) {
            VStack(alignment: .leading, spacing: 9) {
                RecoveryRoadPicture(tier: tier, person: person)
                    .aspectRatio(CGFloat(RecoveryScale.width / RecoveryScale.height), contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 12))
                words
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        }
    }

    /// Each word under its own quarter of the road; at the accessibility sizes, where a quarter does not hold one, two by two.
    @ViewBuilder
    private var words: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow {
                    word(.go)
                    word(.steady)
                }
                GridRow {
                    word(.care)
                    word(.recover)
                }
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                ForEach(RecoveryScale.tiers, id: \.self) { tier in
                    word(tier)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func word(_ shown: StatusTier) -> some View {
        Text(ReadoutText.recoveryWord(shown))
            .notebookText(shown == tier ? .link : .secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// "Low today. The road gets steeper from Good to Very low."
    private var spoken: Text {
        let first: Text = Text(ReadoutText.recoveryWord(StatusTier.go))
        let last: Text = Text(ReadoutText.recoveryWord(StatusTier.recover))
        return Text("detail.slope.scale.a11y \(Text(ReadoutText.recoveryWord(tier))) \(first) \(last)")
    }
}

/// The road itself, drawn to the width it is given: the whole of it on the page, a window around the person in Details
/// (`RecoveryRoadMark`). It is the coast's own path and grass (D-UI-27, `SceneCoastRoad`), light or dark as the page is. Today's person is one
/// drawing of his walk. Where the one or the other cannot be read: a plain road, and a dot in the page's pen for him.
struct RecoveryRoadPicture: View {
    let tier: StatusTier
    let person: FigureAgeLevel?

    @Environment(\.colorScheme) private var colorScheme

    /// The dot's width where no person is drawn.
    private static let dot: CGFloat = 9

    var body: some View {
        GeometryReader { proxy in
            let scale: CGFloat = proxy.size.width / CGFloat(RecoveryScale.width)
            let stand: (x: Double, y: Double) = RecoveryScale.stand(tier)
            ZStack(alignment: .topLeading) {
                road
                standing(scale: scale)
                    .position(x: CGFloat(stand.x) * scale, y: CGFloat(stand.y) * scale)
            }
        }
    }

    /// The coast's road; nil where the coast cannot be read.
    static func coast(_ colorScheme: ColorScheme) -> SceneCoastRoad? {
        SceneCoastRoad(HomeCoast.coast, isDark: colorScheme == .dark)
    }

    @ViewBuilder
    private var road: some View {
        if let coast = Self.coast(colorScheme) {
            coast
        } else {
            RecoveryRoadPaint()
        }
    }

    /// He, with his feet at the middle of a view of no height; or the dot, on the road.
    @ViewBuilder
    private func standing(scale: CGFloat) -> some View {
        let level: FigureAgeLevel = person ?? .child
        let height: CGFloat = CGFloat(RecoveryScale.personHeight(level)) * scale
        if let still = SceneFigureStill(level.frameAge, frames: DrawnHome.frames, height: height) {
            still
                .frame(width: height, height: 0, alignment: .bottom)
        } else {
            Circle()
                .fill(NotebookColor.pen.color)
                .frame(width: Self.dot * scale, height: Self.dot * scale)
        }
    }
}

/// The road where the coast cannot be read: air, and the ground with its line in ink, along `RecoveryScale.ground`.
private struct RecoveryRoadPaint: View {
    var body: some View {
        ZStack {
            NotebookColor.washBand.color
            RecoveryRoadShape(isClosed: true)
                .fill(NotebookColor.markBand.color)
            RecoveryRoadShape(isClosed: false)
                .stroke(NotebookColor.ink2.color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
    }
}

/// The road's line, or the ground under it.
private struct RecoveryRoadShape: Shape {
    let isClosed: Bool

    nonisolated func path(in rect: CGRect) -> Path {
        let scale: CGFloat = rect.width / CGFloat(RecoveryScale.width)
        let points: [CGPoint] = stride(from: 0.0, through: RecoveryScale.width, by: 2).map { x in
            CGPoint(x: rect.minX + CGFloat(x) * scale, y: rect.minY + CGFloat(RecoveryScale.ground(at: x)) * scale)
        }
        var path = Path()
        path.addLines(points)
        if isClosed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

/// The Recovery card's tile in Details: the same road through a small window, around where today's person stands (`RecoveryScale.Mark`).
struct RecoveryRoadMark: View {
    let tier: StatusTier
    let person: FigureAgeLevel?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let scale = CGFloat(RecoveryScale.Mark.scale)
        let side = CGFloat(RecoveryScale.Mark.side)
        let stand: (x: Double, y: Double) = RecoveryScale.stand(tier)
        let x: CGFloat = CGFloat(RecoveryScale.Mark.stand.x) - CGFloat(stand.x) * scale
        let y: CGFloat = CGFloat(RecoveryScale.Mark.stand.y) - CGFloat(stand.y) * scale
        RecoveryRoadPicture(tier: tier, person: person)
            .frame(width: CGFloat(RecoveryScale.width) * scale, height: CGFloat(RecoveryScale.height) * scale)
            .offset(x: x, y: y)
            .frame(width: side, height: side, alignment: .topLeading)
            // Where he stands high the picture's own air ends under the window's top edge.
            .background(RecoveryRoadPicture.coast(colorScheme)?.air ?? NotebookColor.washBand.color)
            .clipShape(.rect(cornerRadius: NotebookHubMark.cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

extension FigureAgeLevel {
    /// The drawings of a person who looks as this level says.
    var frameAge: SceneFrameAge {
        switch self {
        case .child: .child
        case .middle: .middle
        case .old: .old
        }
    }
}
