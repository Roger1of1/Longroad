import AppPresentation
import SwiftUI

/// The Steps page's card: one plain bar towards the goal (`StepsPage.Bar`), filled as far as today has come and, more lightly, as far as it is
/// heading, with 0, that number and the goal under it. The day's curve is behind "See the numbers".
///
/// The page's line over it says the same in words, so VoiceOver passes over the bar.
struct StepsWay: View {
    let bar: StepsPage.Bar
    /// About how many steps the day is heading for; nil without a mark.
    let heading: Int?
    let goal: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let height: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(NotebookColor.rule.color)
                    if let heading = bar.heading {
                        part(heading, of: proxy.size.width)
                            .fill(NotebookColor.markBand.color)
                    }
                    part(bar.steps, of: proxy.size.width)
                        .fill(NotebookColor.pen.color)
                    if bar.goal < 1 {
                        goalMark(at: CGFloat(bar.goal) * proxy.size.width)
                    }
                }
            }
            .frame(height: Self.height)
            StepsWayLabels(shares: shares) {
                // Under one another they are the two numbers and their names; the bar's start needs no line of its own there.
                if !dynamicTypeSize.isAccessibilitySize {
                    StepsWayLabel(number: Text(0, format: .number), name: nil, alignment: .leading)
                }
                // By place, not by share: a day heading for the goal exactly has both marks at the bar's end.
                ForEach(marks.indices, id: \.self) { index in
                    label(marks[index])
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func label(_ mark: Mark) -> StepsWayLabel {
        StepsWayLabel(number: Text(mark.number, format: .number), name: Text(mark.name), alignment: mark.share < 1 ? .center : .trailing)
    }

    /// A filled part of the bar, at least as wide as it is high, so that it stays round.
    private func part(_ share: Double, of width: CGFloat) -> StepsWayPart {
        StepsWayPart(length: share > 0 ? max(CGFloat(share) * width, Self.height) : 0)
    }

    /// Where the goal lies on a day that goes past it.
    private func goalMark(at x: CGFloat) -> some View {
        Rectangle()
            .fill(NotebookColor.piece.color)
            .frame(width: 2, height: Self.height)
            .offset(x: x - 1)
    }

    private struct Mark {
        let share: Double
        let number: Int
        let name: LocalizedStringKey
    }

    /// Where the day is heading, and the goal, in the order they stand on the bar.
    private var marks: [Mark] {
        let end = Mark(share: bar.goal, number: goal, name: "detail.road.bar.goal")
        guard let share = bar.heading, let heading else { return [end] }
        return [Mark(share: share, number: heading, name: "detail.road.bar.bedtime"), end].sorted { $0.share < $1.share }
    }

    private var shares: [Double] {
        dynamicTypeSize.isAccessibilitySize ? marks.map(\.share) : [0] + marks.map(\.share)
    }
}

/// A round-ended length from the bar's start.
private struct StepsWayPart: Shape {
    let length: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        guard length > 0 else { return Path() }
        let part = CGRect(x: rect.minX, y: rect.minY, width: min(length, rect.width), height: rect.height)
        return Path(roundedRect: part, cornerRadius: rect.height / 2)
    }
}

/// A number under the bar and what it is.
private struct StepsWayLabel: View {
    let number: Text
    let name: Text?
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            number
                .notebookText(.body)
            if let name {
                name
                    .notebookText(.fine)
            }
        }
        .fixedSize()
    }
}

/// The labels under their marks (`BarLabelFit`), or under one another where they do not fit on a line.
private struct StepsWayLabels: Layout {
    let shares: [Double]

    private static let gap: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes: [CGSize] = subviews.map { subview in subview.sizeThatFits(.unspecified) }
        let natural: CGFloat = sizes.map(\.width).reduce(0, +) + Self.gap * CGFloat(max(sizes.count - 1, 0))
        let width: CGFloat = proposal.width.flatMap { value in value.isFinite ? value : nil } ?? natural
        let tallest: CGFloat = sizes.map(\.height).max() ?? 0
        let stacked: CGFloat = sizes.map(\.height).reduce(0, +) + Self.gap * CGFloat(max(sizes.count - 1, 0))
        return CGSize(width: width, height: places(sizes, width: width) == nil ? stacked : tallest)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes: [CGSize] = subviews.map { subview in subview.sizeThatFits(.unspecified) }
        if let places = places(sizes, width: bounds.width) {
            for index in subviews.indices {
                subviews[index].place(at: CGPoint(x: bounds.minX + places[index], y: bounds.minY), anchor: .topLeading, proposal: .unspecified)
            }
        } else {
            var y: CGFloat = bounds.minY
            for index in subviews.indices {
                subviews[index].place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: .unspecified)
                y += sizes[index].height + Self.gap
            }
        }
    }

    private func places(_ sizes: [CGSize], width: CGFloat) -> [CGFloat]? {
        guard sizes.count == shares.count else { return nil }
        let widths: [Double] = sizes.map { size in Double(size.width) }
        return BarLabelFit.leading(shares: shares, widths: widths, width: Double(width), gap: Double(Self.gap))
            .map { places in places.map { place in CGFloat(place) } }
    }
}
