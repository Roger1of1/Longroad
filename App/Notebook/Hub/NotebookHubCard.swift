import SwiftUI

/// One reading's card in the Notebook hub (Today tab), the same anatomy for every reading (product v3, "the place where a
/// person's data lives"): a header row (the reading's mark, its plain name in small caps, the picture's word in the caption
/// style, a chevron), the state as the headline, one sub line, then the drawing. The whole card is one button that opens the
/// reading's detail page; its VoiceOver label reads name, state and number in one sentence (`spoken`).
///
/// The card lies on the notebook's pad like Home's Notes entries (`NotebookPieceRowButtonStyle`), 16 pt inside the sheet's
/// edges. Nothing here is a fixed height: the headline wraps, the value goes under it at large text sizes
/// (`RowOrColumnLayout`), and the drawing is offered the card's width.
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
    /// The picture's word ("The slope"), drawn in the caption style, lowercase in English; nil for a reading with none.
    let word: Text?
    let headline: Text
    let sub: Text?
    let value: ReadoutValue?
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
                if let word = face.word {
                    word
                        .notebookText(.secondary)
                        .textCase(.lowercase)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            MarkImage(.chevron)
                .frame(width: chevronSize, height: chevronSize)
                .foregroundStyle(NotebookColor.ink3.color)
        }
        .frame(minHeight: NotebookMetrics.smallIcon)
    }

    private var headlineRow: some View {
        RowOrColumnLayout(rowSpacing: 12, columnSpacing: 2, rowAlignment: .firstTextBaseline, distribution: .spread) {
            face.headline
                .notebookText(.cardHeadline, color: face.isPending ? NotebookColor.ink2 : NotebookColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let value = face.value {
                value
            }
        }
    }
}

/// A veiled reading (body age, until it is revealed): the card's face opens the reading's page, and the veil's own button under
/// it reveals the number. A button cannot hold a button, so the card's piece lies under both instead of the whole card being one
/// button, as Home's veiled entry does with its overlaid layer (`ReadoutEntry.measureIsInteractive`).
struct NotebookHubVeiledCard: View {
    let face: NotebookHubCardFace
    let spoken: Text
    let identifier: String
    let seed: Int
    let revealIdentifier: String
    let onReveal: () -> Void
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: action) {
                NotebookHubCardHead(face: face)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(NotebookRowButtonStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityIdentifier(identifier)
            HatchedVeilRevealButton(
                title: Text("home.bodyAge.reveal"), spokenLabel: Text("home.bodyAge.reveal.a11y"), action: onReveal
            )
            .accessibilityIdentifier(revealIdentifier)
        }
        .padding(.horizontal, NotebookMetrics.pieceTextInset)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .notebookPiece(seed: seed)
    }
}
