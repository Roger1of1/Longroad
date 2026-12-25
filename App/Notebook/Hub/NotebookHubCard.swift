import SwiftUI

/// One reading's card in Details (Today tab), the same anatomy for every reading (product v3, "the place where a person's data
/// lives"): a header row (the reading's mark, its plain name in small caps and the time it covers, a chevron), the state as the
/// headline, one sub line, then the drawing. The whole card is one button that opens the reading's detail page; its VoiceOver label
/// reads name, time, state and sub line in one go (`spoken`). The time stands in the header since 25 December 2026 (D-UI-25: "Recovery
/// · last 7 nights"); it was a label between the cards. The picture's word after the name ("the slope", "the sky") is gone since
/// 28 November 2026 (Roger, the UI text audit's L6).
///
/// The card lies on the notebook's pad like Home's Notes entries (`NotebookPieceRowButtonStyle`), 16 pt inside the sheet's
/// edges. Nothing here is a fixed height: the headline wraps, the time goes under the name where both do not fit on one line
/// (`LabelStampLayout`), and the drawing is offered the card's width.
struct NotebookHubCard<Drawing: View>: View {
    let face: NotebookHubCardFace
    let spoken: Text
    let identifier: String
    let seed: Int
    /// False while the readouts are not admitted: the card is "Not yet" and does not open.
    var isEnabled: Bool = true
    let action: () -> Void
    @ViewBuilder let drawing: () -> Drawing

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                NotebookHubCardHead(face: face)
                drawing()
            }
            .padding(.horizontal, NotebookMetrics.pieceTextInset)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(NotebookPieceRowButtonStyle(seed: seed, outset: EdgeInsets()))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityIdentifier(identifier)
        .disabled(!isEnabled)
    }
}

/// What a card says in words: its header and its state (the drawing is the card's own).
struct NotebookHubCardFace {
    let mark: NotebookMark
    /// The plain name ("Recovery"), drawn in small caps.
    let name: Text
    /// The time the reading covers ("last 7 nights"), a stamp after the name; nil where the name says it ("Last night").
    var time: Text? = nil
    let headline: Text
    /// After a headline that is a number: its unit, small, and a word that qualifies it ("33 yrs  Early", body age).
    var unit: Text? = nil
    var qualifier: Text? = nil
    let sub: Text?
    /// "Not yet" and the like: the mark and the headline fade to the second ink.
    var isPending: Bool = false
}

/// A card's header row, headline row and sub line (the part above the drawing).
struct NotebookHubCardHead: View {
    let face: NotebookHubCardFace

    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = NotebookMetrics.marginIcon
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            headlineRow
            if let sub = face.sub {
                sub
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            MarkImage(face.mark)
                .frame(width: markSize, height: markSize)
                .foregroundStyle(face.isPending ? NotebookColor.ink3.color : NotebookColor.ink.color)
            LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
                face.name
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                if let time = face.time {
                    time
                        .notebookText(.stamp)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            MarkImage(.chevron)
                .frame(width: chevronSize, height: chevronSize)
                .foregroundStyle(NotebookColor.ink3.color)
        }
        .frame(minHeight: NotebookMetrics.smallIcon)
    }

    @ViewBuilder
    private var headlineRow: some View {
        if let unit = face.unit {
            number(unit: unit)
        } else {
            headline
        }
    }

    private var headline: some View {
        face.headline
            .notebookText(.cardHeadline, color: face.isPending ? NotebookColor.ink2 : NotebookColor.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// "33 yrs", and "Early" after it, or under it when the line is short, as on the body-age page (`DetailFigure`).
    private func number(unit: Text) -> some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 14, lineGap: 2) {
            RowOrColumnLayout(rowSpacing: 5, columnSpacing: 0, rowAlignment: .firstTextBaseline) {
                headline
                unit
                    .notebookText(.heroUnit)
            }
            if let qualifier = face.qualifier {
                qualifier
                    .notebookText(.marginLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
