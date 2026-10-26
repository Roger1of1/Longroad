import SwiftUI

/// Home's "Notes" toggle (D-UI-14, mocks A2 and D): a pen-blue "Notes ›" under the summary line that unfolds the readout entries
/// in place, its chevron turning to "⌄" while they are open. One tap deeper than the public Home, the notebook layer.
///
/// - A button at least 44 × 44 pt (`HomeNotesToggleStyle`), pressed on pen wash like the notebook's links. The word and the chevron
///   sit in `LabelStampLayout`, so the chevron goes under the word rather than squeezing it when the line is too narrow (never a
///   `ViewThatFits` or a bare `HStack`, see `RowOrColumnLayout`).
/// - VoiceOver: "Notes, Collapsed, Button", and a hint for what the tap does; the chevron is not read. Identifier
///   `scene.notesToggle`.
struct HomeNotesToggle: View {
    let isExpanded: Bool
    let action: () -> Void

    @ScaledMetric(relativeTo: .callout) private var chevronSize: CGFloat = NotebookMetrics.linkChevron

    var body: some View {
        Button(action: action) {
            LabelStampLayout(alignment: .center, gap: 6) {
                Text("scene.notes.toggle")
                    .notebookText(.homeToggle)
                    .fixedSize(horizontal: false, vertical: true)
                MarkImage(.chevron)
                    .frame(width: chevronSize, height: chevronSize)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .foregroundStyle(NotebookColor.pen.color)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(HomeNotesToggleStyle())
        .accessibilityValue(Text(valueKey))
        .accessibilityHint(Text(hintKey))
        .accessibilityIdentifier(AccessibilityID.Scene.notesToggle)
    }

    private var valueKey: LocalizedStringKey {
        isExpanded ? "scene.notes.expanded" : "scene.notes.collapsed"
    }

    private var hintKey: LocalizedStringKey {
        isExpanded ? "scene.notes.hint.hide" : "scene.notes.hint.show"
    }
}

/// The toggle's look: no frame, at least 44 × 44 pt with the word at the leading edge, pen wash while pressed (as
/// `NotebookLinkButtonStyle`, which draws its chevron in an `HStack` and so is not used here).
private struct HomeNotesToggleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 6)
            .frame(minWidth: NotebookMetrics.minimumHitTarget, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(configuration.isPressed ? NotebookColor.penWash.color : Color.clear)
            }
            .contentShape(.rect)
    }
}

#if DEBUG
/// Preview: closed and open; light and dark.
private struct HomeNotesTogglePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeNotesToggle(isExpanded: false, action: {})
            HomeNotesToggle(isExpanded: true, action: {})
        }
        .padding(.leading, NotebookMetrics.textLeading - 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Notes toggle, light") {
    HomeNotesTogglePreview()
}

#Preview("Notes toggle, dark") {
    HomeNotesTogglePreview()
        .preferredColorScheme(.dark)
}
#endif
