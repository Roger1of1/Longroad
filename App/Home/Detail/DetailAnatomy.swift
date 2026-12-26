import AppCore
import AppPresentation
import SwiftUI

// What the fold at the foot of a page holds, and the row that opens it (`NumbersFold`, PageBlocks.swift): facts as ruled rows, a name at
// the left and its value at the right. Until 25 December 2026 this file held the whole page (the state, a hero card with its number,
// "What it means today", the method and the source folded apart: product v3, D-UI-25); the answer first took their place (D-UI-28).

/// One row of facts: a name at the left, its value at the right.
struct DetailRowItem {
    let label: Text
    /// The value in words, or a number when `isNumeric`; nil is drawn as a dash.
    var value: Text?
    /// The value as VoiceOver says it, where it is not read as it is written (a length of time: "5 hours, 50 minutes").
    var spokenValue: Text?
    /// The value is a measured number, set in the value face.
    var isNumeric: Bool = false
    var unit: Text?
    /// A small line under the value.
    var note: Text?
}

/// Facts as rows (label left, value right, a printed rule over each). When a row's value does not fit beside its name it goes under it
/// (`RowOrColumnLayout`), so nothing is squeezed at the large text sizes.
struct DetailRows: View {
    let rows: [DetailRowItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                DetailRowView(item: rows[index])
            }
        }
    }
}

private struct DetailRowView: View {
    let item: DetailRowItem

    var body: some View {
        // Side by side while the label and the value fit on one line (the value at the line's end); else the value goes under
        // the label and both take the whole line, so nothing is squeezed, clipped or cut at the largest text sizes
        // (`RowOrColumnLayout`: one set of views, the audits' "Text clipped" findings on the earlier `ViewThatFits` pages).
        RowOrColumnLayout(rowSpacing: 16, columnSpacing: 3, rowAlignment: .firstTextBaseline, distribution: .spread) {
            item.label
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
            valueBlock
        }
        .padding(.vertical, 9)
        .overlay(alignment: .top) { DetailRuleLine() }
        .accessibilityElement(children: .combine)
    }

    private var valueBlock: some View {
        VStack(alignment: .trailing, spacing: 1) {
            valueLine
            if let note = item.note {
                note
                    .notebookText(.fine)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var valueLine: some View {
        if let value = item.value {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                value
                    .notebookText(item.isNumeric ? .settingValue : .body, color: item.isNumeric ? NotebookColor.ink : NotebookColor.ink2)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(item.spokenValue ?? value)
                if let unit = item.unit {
                    unit
                        .notebookText(.unit)
                }
            }
        } else {
            Text(verbatim: "\u{2014}")
                .notebookText(.settingValue, color: NotebookColor.ink3)
                .accessibilityHidden(true)
        }
    }
}

/// A part that is folded until it is opened, and folded again whenever the page opens: a card whose row is its title with a chevron that
/// turns. The whole card is the button while it is closed. VoiceOver hears whether it is expanded. The unfold follows the notebook's motion
/// mode (`NotebookMotionMode.movement`): none in the still mode, a plain fade with Reduce Motion.
struct DetailDisclosure<Content: View>: View {
    let title: Text
    /// What the UI tests find its row by.
    let identifier: String
    let content: Content

    @State private var isOpen: Bool = false
    @Environment(\.notebookMotion) private var motion
    @ScaledMetric(relativeTo: .subheadline) private var chevronSize: CGFloat = NotebookMetrics.chevron

    init(_ title: Text, identifier: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.identifier = identifier
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) { row }
                .buttonStyle(.plain)
                .accessibilityValue(Text(stateKey))
                .accessibilityIdentifier(identifier)
            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .transition(.opacity)
            }
        }
    }

    /// From edge to edge of the card: the row takes back what `DetailPiece` keeps round its content.
    private var row: some View {
        LabelStampLayout(alignment: .center, gap: 12, placement: .lineEnd) {
            title
                .notebookText(.body)
                .fixedSize(horizontal: false, vertical: true)
            MarkImage(.chevron)
                .frame(width: chevronSize, height: chevronSize)
                .foregroundStyle(NotebookColor.ink2.color)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, NotebookMetrics.pieceTextInset)
        .frame(maxWidth: .infinity, minHeight: Self.closedHeight, alignment: .leading)
        .contentShape(.rect)
        .padding(.horizontal, -NotebookMetrics.pieceTextInset)
        .padding(.top, -DetailPieceInset.top)
        .padding(.bottom, isOpen ? 0 : -DetailPieceInset.bottom)
    }

    /// The card while it is closed, at the default text size.
    private static var closedHeight: CGFloat { 50 }

    /// What VoiceOver hears after the title.
    private var stateKey: LocalizedStringKey {
        isOpen ? "detail.disclosure.open" : "detail.disclosure.closed"
    }

    private func toggle() {
        withAnimation(motion.movement(NotebookMotion.Paper.fold.animation)) {
            isOpen.toggle()
        }
    }
}
