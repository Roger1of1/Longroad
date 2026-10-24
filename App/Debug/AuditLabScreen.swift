#if DEBUG
import SwiftUI

/// DEBUG only (`-DVScreen auditLab`): a lab for the accessibility audit's "Text clipped" check ("may be clipped at larger Dynamic
/// Type sizes"). `UITests/AuditLabTests` runs only that check on this screen, in English, and prints which probes were flagged, so
/// each Mac round answers questions with data instead of theories.
///
/// Round 1 (Mac close-out of 23 October 2026; `docs/ui-screenshots/audit_lab.txt`) drew "Weather Weather" in ten layouts and
/// fonts, three times each at the sub-point vertical phases of a 3x screen. Flagged: the caption beside a time stamp in an
/// `HStack` (3 of 3; the stamp itself 0 of 3) and the caption as a pen-link button's label, alone or in a `LabelStampLayout`
/// (3 of 3 each). Not flagged (0 of 3 each): the caption alone, with a flexible frame, with `fixedSize`, in a `VStack`, in the
/// system caption font, and beside the stamp in `LabelStampLayout` with a hugging or a flexible label. So the layout around a
/// text decides, not its own frame, the width it is offered, its sub-point position or the font; the reading that fits is that
/// the audit steps the text size up and flags a text the larger size squeezes (in the `HStack` the label narrows beside the
/// stamp; `LabelStampLayout` moves the stamp under it). The app's rows were moved to layouts on that basis.
///
/// Round 2 (Mac close-out of 23 October 2026) drew each probe twice (0 and 1/3 pt below a whole point). Flagged: a caption
/// beside a short stamp in a `ViewThatFits` whose side-by-side `HStack` fits (R, 2 of 2) and "Today Today" in the 41 pt margin
/// column (U, 2 of 2). Not flagged: round 1's positive control H (0 of 2 with the labels one point larger since the UI
/// refresh), the pen link M (0 of 2, round 1: 3 of 3), the stacked `ViewThatFits`, a view switched or rearranged by text
/// size, a wrapped question, "Now Now" in the margin, and a caption off the pixel grid. A one-point font change turned
/// round 1's flags off, so the layout pattern alone does not predict the check.
///
/// Round 3 asks whether the letter spacing is the cause. The same round's AX5 screenshot of the Apple Health settings page
/// (`audit_testSettingsAppleHealth_en_ax5.png`) shows "What Longroad reads" wrapped with its first line 13 pt past the column,
/// and every app finding with an element was a small-caps label with positive tracking that wraps at some larger size. The
/// K variants draw two wrapping captions (`wrapCaptions`) in a fixed column (`wrapWidth`), in the label font and colour, with
/// the letter spacing applied five ways; `AuditLabTests` reports the audit's flags at the default size and measures, at
/// XXXL and AX5, how far each probe's ink reaches past its own frame:
///
/// - K1 `viewTracking`: `View.tracking(_:)`, as `NotebookTextModifier` applied it until 24 October 2026.
/// - K2 `textTracking`: `Text.tracking(_:)` on the text itself.
/// - K3 `viewKerning`: `View.kerning(_:)`, as `NotebookTextModifier` applies it now.
/// - K4 `textKerning`: `Text.kerning(_:)` on the text itself.
/// - K5 `noSpacing`: no letter spacing (the control).
/// - K6 `style`: `.notebookText(.sectionCaption)`, whatever the app's style does today (K3 at the time of writing).
///
/// A (the caption alone), R and U stay as controls from round 2. Every probe has its own identifier, `lab.<variant>.<n>`
/// (`AccessibilityID.AuditLab.probe`, n counting from 1). Captions are verbatim (not catalog keys). Everything fits on one
/// iPhone screen at the default text size: the audit is only known to check what is on screen, and the test reports any
/// probe that is not.
struct AuditLabScreen: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AuditLabVariant.groupGap) {
                ForEach(AuditLabVariant.allCases, id: \.self) { variant in
                    AuditLabGroup(variant: variant)
                }
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.trailingGutter)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .notebookPage()
        // A container element with the identifier, as on the app's pages (`IndexPage`, `MethodsPage`): the probes inside keep
        // their own identifiers (without `.contain` SwiftUI may hand the screen's identifier down to them).
        .modifier(NotebookContainerIdentifier(identifier: AccessibilityID.AuditLab.screen))
    }
}

/// The variants, in the order they are drawn (see `AuditLabScreen`). The raw value is the `<variant>` of the probe identifiers.
private enum AuditLabVariant: String, CaseIterable {
    case hug = "A-hug"
    case fitsFirst = "R-fitsFirst"
    case marginToday = "U-marginToday"
    case viewTracking = "K1-viewTracking"
    case textTracking = "K2-textTracking"
    case viewKerning = "K3-viewKerning"
    case textKerning = "K4-textKerning"
    case noSpacing = "K5-noSpacing"
    case style = "K6-style"

    /// The caption the controls draw: the pseudo-language "Weather" the audit flagged on Home in round 1.
    static let caption: String = "Weather Weather"
    /// An eyebrow's time stamp (the session end sheet's "10:02 – 11:47 AM" without the period).
    static let stamp: String = "10:02 – 11:47"
    /// The sentence beside a margin label.
    static let sentence: String = "Getting your history"
    /// The K variants' captions, one per probe: each fits on one line of `wrapWidth` at the default size and wraps at XXXL and
    /// AX5 (the first is the app's flagged "What Longroad reads"; the second has short words, so its lines run close to full).
    static let wrapCaptions: [String] = ["What Longroad reads", "Sleep and heart rate"]
    /// The K variants' column: the probe's frame is at most this wide, and the rest of the line is empty, so ink past the frame
    /// shows on paper.
    static let wrapWidth: CGFloat = 180
    /// Probes per variant: two for the controls (0 and 1/3 pt below a whole point, as in round 2), one per caption for K.
    var probes: Int {
        isLetterSpacing ? Self.wrapCaptions.count : 2
    }
    /// Space between two variants (whole points, so every row starts on a whole point).
    static let groupGap: CGFloat = 6

    /// The K variants (letter spacing applied one way or another).
    var isLetterSpacing: Bool {
        switch self {
        case .hug, .fitsFirst, .marginToday: false
        default: true
        }
    }

    /// The minimum height of one probe's row, in whole points: above the probe's own height plus its phase padding (a caption is
    /// about 17 pt high at the default text size, a margin label's two lines beside a sentence about 31).
    var rowHeight: CGFloat {
        switch self {
        case .marginToday: 34
        default: 18
        }
    }

    /// How far a probe sits below its row's whole-point top: 0 and 1/3 pt (whole pixels of a 3x screen) for the controls; the K
    /// probes sit on whole points.
    func offset(phase: Int) -> CGFloat {
        isLetterSpacing ? 0 : CGFloat(phase) / 3
    }
}

/// One variant: its probes one under the other, one row per phase.
private struct AuditLabGroup: View {
    let variant: AuditLabVariant

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Zero height, full width: the group is as wide as the column, as the app's columns are (a rule or a flexible sibling
            // spans them), so a plain child is offered the whole column whichever width the stack passes on.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: 0)
            ForEach(0..<variant.probes, id: \.self) { phase in
                AuditLabRow(variant: variant, phase: phase)
            }
        }
    }
}

/// One probe in its row, `AuditLabVariant.offset(phase:)` below the row's top, which is a whole point.
private struct AuditLabRow: View {
    let variant: AuditLabVariant
    let phase: Int

    var body: some View {
        let offset: CGFloat = variant.offset(phase: phase)
        AuditLabProbe(variant: variant, index: phase + 1)
            .padding(.top, offset)
            .frame(minHeight: variant.rowHeight, alignment: .topLeading)
    }
}

/// One probe: the caption in the variant's layout, with its identifier.
private struct AuditLabProbe: View {
    let variant: AuditLabVariant
    let index: Int

    /// The section caption's letter spacing (`NotebookTextStyle.sectionCaption.tracking`), scaled as `NotebookTextModifier`
    /// scales it.
    @ScaledMetric(relativeTo: .caption) private var letterSpacing: CGFloat = NotebookTextStyle.sectionCaption.tracking

    var body: some View {
        switch variant {
        case .hug: hugProbe
        case .fitsFirst: fitsProbe(stamp: AuditLabVariant.stamp)
        case .marginToday: marginProbe(Text(verbatim: "Today Today"))
        case .viewTracking: wrapProbe(LabLetterSpacing(kind: .tracking, amount: letterSpacing, text: plainWrapText))
        case .textTracking: wrapProbe(labelFace(wrapText.tracking(letterSpacing)))
        case .viewKerning: wrapProbe(LabLetterSpacing(kind: .kerning, amount: letterSpacing, text: plainWrapText))
        case .textKerning: wrapProbe(labelFace(wrapText.kerning(letterSpacing)))
        case .noSpacing: wrapProbe(plainWrapText)
        case .style: wrapProbe(wrapText.notebookText(.sectionCaption))
        }
    }

    private var identifier: String { AccessibilityID.AuditLab.probe(variant.rawValue, index) }

    /// The caption as the app sets a section caption or entry label, without an identifier.
    private var captionText: some View {
        Text(verbatim: AuditLabVariant.caption)
            .notebookText(.sectionCaption)
    }

    /// The caption with the probe's identifier.
    private var caption: some View {
        captionText
            .accessibilityIdentifier(identifier)
    }

    private func stamp(_ text: String) -> some View {
        Text(verbatim: text)
            .notebookText(.stamp)
            .accessibilityIdentifier(AccessibilityID.AuditLab.probe(variant.rawValue + "Stamp", index))
    }

    private var hugProbe: some View {
        HStack(spacing: 0) {
            caption
        }
    }

    /// `DetailSection`'s heading before `LabelStampLayout`: side by side when both fit, else the stamp under the caption.
    private func fitsProbe(stamp text: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                caption
                stamp(text)
            }
            VStack(alignment: .leading, spacing: 2) {
                caption
                stamp(text)
            }
        }
    }

    /// A margin label in the 50 pt margin column (right-aligned, 9 pt from the margin rule) beside a sentence 13 pt after the
    /// rule, as `TodayLine` draws it below the accessibility sizes (the sentence in a smaller face, so two label lines fit the
    /// row). The probe reaches back into the margin (the lab's column starts at the text column).
    private func marginProbe(_ label: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            label
                .notebookText(.marginLabel)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: NotebookMetrics.marginRuleX - 9, alignment: .trailing)
                .padding(.trailing, 9)
                .accessibilityIdentifier(identifier)
            Text(verbatim: AuditLabVariant.sentence)
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, -NotebookMetrics.textLeading)
    }

    /// This K probe's caption.
    private var wrapText: Text {
        Text(verbatim: AuditLabVariant.wrapCaptions[min(index, AuditLabVariant.wrapCaptions.count) - 1])
    }

    /// The caption in the label face without letter spacing.
    private var plainWrapText: Text {
        labelFace(wrapText)
    }

    /// The section caption's font and ink on a text.
    private func labelFace(_ text: Text) -> Text {
        text
            .font(NotebookFont.entryLabel)
            .foregroundStyle(NotebookColor.ink2.color)
    }

    /// A K probe: the caption wrapping in a column `wrapWidth` wide, the rest of the line empty.
    private func wrapProbe(_ text: some View) -> some View {
        text
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(identifier)
            .frame(width: AuditLabVariant.wrapWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Letter spacing through the view modifiers (`View.tracking`, `View.kerning`) rather than the `Text` methods: the probe's text
/// is handed over as an opaque view, as `NotebookTextModifier` receives its content.
private struct LabLetterSpacing: View {
    enum Kind {
        case tracking
        case kerning
    }

    let kind: Kind
    let amount: CGFloat
    let text: Text

    var body: some View {
        let view: AnyView = AnyView(text)
        switch kind {
        case .tracking: view.tracking(amount)
        case .kerning: view.kerning(amount)
        }
    }
}

#Preview("Audit lab") {
    AuditLabScreen()
}
#endif
