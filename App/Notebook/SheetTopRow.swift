import SceneRendering
import SwiftUI

/// The row that names a page behind Home's picture and closes it (D-UI-28 and D-UI-30, 25 and 26 December 2026): the name, what is said after it
/// in the same face (the week a number is from), and the close button. It stands on the picture a page opens on (`PageFrame`) and, on the sheets
/// with even margins, on paper too (`DetailSheetFrame`), so that a page is named and closed at one place whichever one it is. Over sample data the
/// stamp says so at the line's end instead ("Sample day", `SampleMark`).
///
/// Details has the day itself for a name, and Settings beside its close button (`DetailsTopRow`).
struct SheetTopRow: View {
    let name: Text
    /// What stands after the name; nil: nothing.
    var note: Text? = nil
    /// The name with its note is the sheet's heading for VoiceOver: a sheet that has no headline of its own.
    var isHeading = false
    /// The ink and the veil of the picture the row stands on; nil: it stands on paper.
    var words: SceneInk.Words? = nil
    /// Nil: the sheet has no close button (a session's end).
    let close: NotebookCloseAction?

    /// The row's own margin, on every sheet and in both Homes: it stands on a picture as wide as the sheet.
    static let leading: CGFloat = 22
    static let trailing: CGFloat = 8
    static let top: CGFloat = 12

    @Environment(\.sampleMark) private var sampleMark
    @Environment(\.notebookMargins) private var margins
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    var body: some View {
        let ink: Color = words?.primary ?? NotebookColor.ink.color
        HStack(alignment: .center, spacing: 4) {
            title(ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let close {
                closeButton(close, ink: ink)
            }
        }
        .padding(.leading, Self.leading)
        .padding(.trailing, Self.trailing)
        .padding(.top, Self.top)
        .frame(minHeight: Self.top + NotebookMetrics.minimumHitTarget)
    }

    private func title(_ ink: Color) -> some View {
        LabelStampLayout(
            alignment: sampleMark == nil ? .firstTextBaseline : .center, gap: sampleMark == nil ? 10 : 12,
            placement: sampleMark == nil ? .afterText : .lineEnd
        ) {
            name
                .notebookText(.homeToggle, ink: ink)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(SheetTopVeil(words: words))
            if let sampleMark {
                SampleStamp(words: Text(sampleMark.key), style: .sectionCaption, ink: ink)
                    .modifier(SheetTopVeil(words: words))
            } else if let note {
                note
                    .notebookText(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .modifier(SheetTopHeading(isOn: isHeading))
    }

    private func closeButton(_ close: NotebookCloseAction, ink: Color) -> some View {
        let side: CGFloat = margins.closeMark * textScale
        return Button(action: close.action) {
            MarkImage(.close)
                .frame(width: side, height: side)
        }
        .buttonStyle(SceneIconButtonStyle(ink: ink))
        .modifier(SheetTopVeil(words: words))
        .accessibilityLabel(close.spokenLabel ?? Text("common.close"))
        .accessibilityIdentifier(close.identifier)
    }
}

/// The veil behind words on the picture, while the sky is neither light enough for the ink nor dark enough for chalk; nothing on paper.
private struct SheetTopVeil: ViewModifier {
    let words: SceneInk.Words?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let words {
            content.sceneVeil(words)
        } else {
            content
        }
    }
}

/// The name and its note as one heading for VoiceOver, where they are the sheet's.
private struct SheetTopHeading: ViewModifier {
    let isOn: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isOn {
            content
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
        } else {
            content
        }
    }
}
