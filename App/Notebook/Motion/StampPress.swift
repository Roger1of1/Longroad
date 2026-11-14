import AppPresentation
import SwiftUI

// Stamps press (docs/specs/notebook-motion.md, rule 4): the pen-outlined buttons and the tappable rows press like a rubber
// stamp. On touch down they go to their pressed scale within 80 ms, and a button's ink is a shade deeper; on release they
// settle back with no bounce. A style adds one line, `.stampPress(configuration.isPressed)`, after everything it draws: the
// press never changes a style's own colours, sizes or layout. With Reduce Motion and in the UI tests' still mode a press is
// the wash it always was: nothing is scaled, nothing is shaded, and the style's views are the ones they were.

/// What is pressed, which decides how far it goes down.
enum StampKind: Sendable {
    /// A pen-outlined button (the primary button, the pill): `Stamp.pressedScale`, and its ink a shade deeper.
    case button
    /// A tappable row or a row that is a card of its own: `Stamp.rowPressedScale` (it is as wide as its card, so it moves
    /// about as far at its edges as a button does), and no shade: a row holds paper and words, and takes its pen wash.
    case row

    var pressedScale: Double {
        switch self {
        case .button: NotebookMotion.Stamp.pressedScale
        case .row: NotebookMotion.Stamp.rowPressedScale
        }
    }

    var deepensInk: Bool { self == .button }
}

extension View {
    /// Pressed like a stamp while `isPressed`: scaled down on `Stamp.press`, back to rest on `Stamp.release`. Whatever else
    /// changes with the press inside this view (the wash under a label) moves on the same timing.
    func stampPress(_ isPressed: Bool, as kind: StampKind = .button) -> some View {
        modifier(StampPress(isPressed: isPressed, kind: kind))
    }
}

private struct StampPress: ViewModifier {
    let isPressed: Bool
    let kind: StampKind

    @Environment(\.notebookMotion) private var motion
    @Environment(\.colorScheme) private var colorScheme

    /// A shade deeper: darker ink on the day's paper, lighter on the night's (ink is the light colour there), so a press
    /// always raises the contrast with the paper and reads well on both.
    private var shade: Double {
        guard isPressed, kind.deepensInk else { return 0 }
        return colorScheme == .dark ? NotebookMotion.Stamp.pressedShade : -NotebookMotion.Stamp.pressedShade
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            content
                .brightness(shade)
                .scaleEffect(isPressed ? CGFloat(kind.pressedScale) : 1)
                .animation(isPressed ? NotebookMotion.Stamp.press.animation : NotebookMotion.Stamp.release.animation, value: isPressed)
        } else {
            content
        }
    }
}

#if DEBUG
/// Preview: the stamps to press, on the page and on a card, light and dark. Press and hold a button: it goes to 0.97 with its
/// ink a shade deeper; a row goes less far and takes its wash.
private struct StampPressPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Button {} label: { Text(verbatim: "Start focus") }
                    .buttonStyle(.notebookPrimary)
                Button {} label: { Text(verbatim: "Useful") }
                    .buttonStyle(NotebookPillButtonStyle(minWidth: 96))
                Button {} label: { Text(verbatim: "Delete") }
                    .buttonStyle(NotebookPrimaryButtonStyle(tone: .rust))
            }
            Button {} label: {
                Text(verbatim: "A row that is one button")
                    .notebookFont(NotebookFont.body)
                    .foregroundStyle(NotebookColor.ink.color)
                    .frame(maxWidth: .infinity, minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
            }
            .buttonStyle(NotebookRowButtonStyle())
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage()
    }
}

#Preview("Stamps press, light") {
    StampPressPreview()
}

#Preview("Stamps press, dark") {
    StampPressPreview()
        .preferredColorScheme(.dark)
}
#endif
