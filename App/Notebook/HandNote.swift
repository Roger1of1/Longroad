import SceneRendering
import SwiftUI
import VitalsCore

/// A hand note: the margin note of the notebook layer (D-UI-9, D-UI-14 items 3 and 4; the plan calls it `MarginNote`, a name
/// the printed margin row in `IndexRows.swift` already has), a few words in pen blue beside a chart or a drawing, the way a
/// person annotates a field notebook.
///
/// - English: Reenie Beanie, tilted a little (as `OnboardingPencilNote`).
/// - Chinese: no handwriting face (D-UI-14 item 4, Roger: "中文可以不搞"). The same words are printed upright in the notebook's
///   text face, which renders Chinese in PingFang, in pen blue; the hand-drawn feel comes from the marks and drawings around it.
/// - At most three notes on a detail page, two elsewhere (D-UI-14, "After the mock-ups"; D-UI-9). A note never carries the
///   only copy of a fact.
/// - VoiceOver: hidden. A note repeats what the page already says (it never carries the only copy of a fact), so reading it
///   would say the same thing twice.
/// - The note wraps rather than clips at large text sizes; place it in the layout's flow (or give it the width it may use),
///   not at a fixed point that the larger text would run past.
/// - A note whose Chinese words are the label beside it is not drawn in Chinese (`repeatsLabelInChinese`; decided by the lead,
///   10 November 2026, design QA finding 15). In English the hand sets a note apart from the printed label it echoes ("Your
///   usual" over "Your usual range"); printed, the Chinese words stood twice within 25 pt in two inks ("你的平常范围" on the
///   slope page, `detail-slope_zh-Hans_light_default` of the 9 November Mac round), and the note read as a second heading.
struct HandNote: View {
    let text: Text
    /// The handwriting's tilt in English (degrees; Chinese is printed upright).
    var tilt: Double = -3
    /// The note's Chinese words repeat the printed label beside it: nothing is drawn in Chinese.
    var repeatsLabelInChinese: Bool = false

    @Environment(\.copyLanguage) private var language

    var body: some View {
        note
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var note: some View {
        if language == .zhHans {
            if !repeatsLabelInChinese {
                text
                    .notebookText(.link)
            }
        } else {
            text
                .notebookText(.chartNote)
                .rotationEffect(.degrees(tilt))
        }
    }
}

/// A margin note with a curved pen arrow pointing down from its end to the chart's last point (mock E: "Within your usual" and
/// the arrow to today's dot). The note and arrow sit above the plot, at its trailing end: the arrow's tip lands `trailingInset`
/// points from the trailing edge (the chart's trailing inset, where the plot's last point is drawn). The note is offered the
/// rest of the line and wraps when a large text size makes it longer (`NoteArrowLayout`). Without `pointsToEnd` (the line does
/// not reach the last point) the note stands alone at the same place, with no arrow.
struct ChartNoteRow: View {
    let note: Text
    /// The chart's trailing inset: the plot's last point is this far from the trailing edge.
    let trailingInset: CGFloat
    var pointsToEnd: Bool = true
    /// The note's Chinese words repeat a printed label beside the chart (its legend): in Chinese the row, note and arrow, is not
    /// drawn (`HandNote.repeatsLabelInChinese`).
    var repeatsLabelInChinese: Bool = false

    @ScaledMetric(relativeTo: .title3) private var arrowWidth: CGFloat = 28
    @Environment(\.copyLanguage) private var language

    /// The arrow mark's tip, as a fraction of its grid (`arrow-curved`, 48 × 55: the tip at 44.4, 53).
    private static let tipX: CGFloat = 44.4 / 48
    private static let aspect: CGFloat = 55 / 48

    var body: some View {
        if !(repeatsLabelInChinese && language == .zhHans) {
            NoteArrowLayout(gap: 4) {
                HandNote(text: note)
                    .padding(.top, 2)
                    .inkRevealed(beat: .noteWords)
                if pointsToEnd {
                    MarkImage(.arrowCurved)
                        .frame(width: arrowWidth, height: arrowWidth * Self.aspect)
                        .foregroundStyle(NotebookColor.pen.color)
                        .inkRevealed(.diagonal, beat: .noteArrow)
                        .accessibilityHidden(true)
                }
            }
            .padding(.trailing, max(trailingInset - arrowWidth * (1 - Self.tipX), 0))
        }
    }
}

/// The note, then the arrow at the line's trailing end, both top-aligned: the note ends `gap` before the arrow and is offered the
/// line less the arrow, so a longer note wraps instead of running past the edge. Without an arrow the note ends at the trailing
/// edge.
private struct NoteArrowLayout: Layout {
    let gap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let pieces: NoteArrowPieces = measure(subviews, width: proposal.width)
        let width: CGFloat = proposal.width.flatMap { value in value.isFinite ? value : nil } ?? pieces.naturalWidth
        return CGSize(width: width, height: max(pieces.note.height, pieces.arrow.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let note = subviews.first else { return }
        let pieces: NoteArrowPieces = measure(subviews, width: bounds.width)
        if subviews.count > 1 {
            subviews[1].place(at: CGPoint(x: bounds.maxX - pieces.arrow.width, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(pieces.arrow))
        }
        let noteX: CGFloat = bounds.maxX - pieces.arrowSpace - pieces.note.width
        note.place(at: CGPoint(x: max(noteX, bounds.minX), y: bounds.minY), anchor: .topLeading, proposal: pieces.noteOffer)
    }

    private func measure(_ subviews: Subviews, width: CGFloat?) -> NoteArrowPieces {
        let arrow: CGSize = subviews.count > 1 ? subviews[1].sizeThatFits(.unspecified) : .zero
        let arrowSpace: CGFloat = subviews.count > 1 ? arrow.width + gap : 0
        let finite: CGFloat? = width.flatMap { value in value.isFinite ? value : nil }
        let noteOffer = ProposedViewSize(width: finite.map { value in max(value - arrowSpace, 0) }, height: nil)
        let note: CGSize = subviews.first?.sizeThatFits(noteOffer) ?? .zero
        return NoteArrowPieces(note: note, noteOffer: noteOffer, arrow: arrow, arrowSpace: arrowSpace)
    }
}

/// `NoteArrowLayout`'s pieces measured for one width.
private struct NoteArrowPieces {
    let note: CGSize
    let noteOffer: ProposedViewSize
    let arrow: CGSize
    let arrowSpace: CGFloat

    var naturalWidth: CGFloat { note.width + arrowSpace }
}

#if DEBUG
/// Preview: a note in the English hand and the same words in the printed Chinese style (the catalog key gives the Chinese words
/// in a Chinese run), and a note with its arrow over a chart's trailing end; light and dark.
private struct HandNotePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HandNote(text: Text("detail.legend.usualRange"))
            HandNote(text: Text("detail.legend.usualRange"))
                .environment(\.copyLanguage, .zhHans)
            ChartNoteRow(note: Text("detail.slope.note.within"), trailingInset: 34)
            Rectangle()
                .fill(NotebookColor.washBand.color)
                .frame(height: 60)
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(.sheet)
    }
}

#Preview("Hand notes, light") {
    HandNotePreview()
}

#Preview("Hand notes, dark") {
    HandNotePreview()
        .preferredColorScheme(.dark)
}
#endif
