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
/// Round 2 asks what the app's remaining findings point at. Every variant draws its probe twice (0 and 1/3 pt below a whole
/// point; Z off the pixel grid) in rows of whole-point minimum height (`AuditLabVariant.rowHeight`), so a flag shows as a
/// difference between variants:
///
/// - A `hug`: the caption alone in an `HStack` (round 1: 0 of 3; the control).
/// - H `eyebrowHStack`: caption + time stamp in an `HStack` (round 1: 3 of 3; the positive control, so a changed audit shows).
/// - Q `fitsSecond`: caption + a long stamp in `ViewThatFits { HStack VStack }`, where the `HStack` does not fit and the `VStack`
///   is drawn: the arrangement the pseudo-language left the slope page's facts and section titles and the delete-all buttons in.
/// - R `fitsFirst`: the same `ViewThatFits` with a short stamp, so the `HStack` is drawn (the English case, never flagged).
/// - X `sizeSwitch`: the caption under `if dynamicTypeSize.isAccessibilitySize { VStack } else { HStack }`, so a larger size
///   replaces the views (the session-end fact row and the rating figures did this).
/// - Y `sizeLayout`: X with `AnyLayout`, so the same views are rearranged instead (what those rows do now).
/// - S `wrapped`: a caption that wraps to two lines, alone in a `VStack` ("How did this session feel?" doubled, flagged on the
///   session-end sheet in every round).
/// - T `marginNow` and U `marginToday`: a margin label in the fixed 50 pt margin column beside a sentence, as the Home today line
///   still is below the accessibility sizes ("Now Now" was flagged on three screens, "Today Today" never).
/// - Z `halfPixel`: the caption alone, as A, but off the pixel grid (0.5 and 0.25 pt below a whole point). Round 1 only tried
///   whole pixels; some of the app's flagged frames sit off the grid ("Now" at y 419.38, "From Apple Health" at 178.83,
///   "Gentle · Steady" at 442.50), most of them on it.
/// - M `button`: the caption as a pen link's label (round 1: 3 of 3); O `buttonPlain`: the same link with "Weather Weather" in
///   the link's own font (no small capitals, no tracking), as "Skip" and "Restore purchases" are (never flagged).
///
/// Every probe has its own identifier, `lab.<variant>.<n>` (`AccessibilityID.AuditLab.probe`, n counting from 1). Captions are
/// verbatim (not catalog keys). Everything fits on one iPhone screen at the default text size (754 pt of rows, gaps and padding
/// on the iPhone 17 Pro's 778 between the status bar and the home indicator): the audit is only known to check what is on
/// screen, and the test reports any probe that is not.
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
    case eyebrowStack = "H-eyebrowHStack"
    case fitsSecond = "Q-fitsSecond"
    case fitsFirst = "R-fitsFirst"
    case sizeSwitch = "X-sizeSwitch"
    case sizeLayout = "Y-sizeLayout"
    case wrapped = "S-wrapped"
    case marginNow = "T-marginNow"
    case marginToday = "U-marginToday"
    case halfPixel = "Z-halfPixel"
    case button = "M-button"
    case buttonPlain = "O-buttonPlain"

    /// The caption most probes draw: the pseudo-language "Weather" the audit flagged on Home in round 1.
    static let caption: String = "Weather Weather"
    /// An eyebrow's time stamp (the session end sheet's "10:02 – 11:47 AM" without the period).
    static let stamp: String = "10:02 – 11:47"
    /// A stamp too long to share the line with the caption.
    static let longStamp: String = "10:02 – 11:47 · 12:02 – 13:47 · 14:02 – 15:47"
    /// A caption that wraps to two lines in the column.
    static let wrappedCaption: String = "How did this session feel? How did this session feel?"
    /// The sentence beside a margin label.
    static let sentence: String = "Getting your history"
    /// Probes per variant.
    static let phases: Int = 2
    /// Space between two variants (whole points, so every row starts on a whole point).
    static let groupGap: CGFloat = 6

    /// The minimum height of one probe's row, in whole points: above the probe's own height plus its phase padding (a caption is
    /// about 15.7 pt high at the default text size, a caption with a stamp under it about 32, two caption lines 31.3, a margin
    /// label's two lines beside a sentence about 31, a link button at least 44).
    var rowHeight: CGFloat {
        switch self {
        case .button, .buttonPlain: 46
        case .fitsSecond, .wrapped, .marginNow, .marginToday: 34
        default: 18
        }
    }

    /// How far a probe sits below its row's whole-point top: 0 and 1/3 pt (whole pixels of a 3x screen), for Z half a pixel
    /// (0.5 pt) and a quarter point.
    func offset(phase: Int) -> CGFloat {
        switch self {
        case .halfPixel: phase == 0 ? 0.5 : 0.25
        default: CGFloat(phase) / 3
        }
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
            ForEach(0..<AuditLabVariant.phases, id: \.self) { phase in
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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        switch variant {
        case .hug, .halfPixel: hugProbe
        case .eyebrowStack: eyebrowStackProbe
        case .fitsSecond: fitsProbe(stamp: AuditLabVariant.longStamp)
        case .fitsFirst: fitsProbe(stamp: AuditLabVariant.stamp)
        case .sizeSwitch: sizeSwitchProbe
        case .sizeLayout: sizeLayoutProbe
        case .wrapped: wrappedProbe
        case .marginNow: marginProbe(Text(verbatim: "Now Now"))
        case .marginToday: marginProbe(Text(verbatim: "Today Today"))
        case .button: buttonProbe(captionText)
        case .buttonPlain: buttonProbe(Text(verbatim: AuditLabVariant.caption))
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

    /// `DetailSheetHeader`'s eyebrow before `LabelStampLayout` (without its combine, so each text keeps its identifier).
    private var eyebrowStackProbe: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            caption
            stamp(AuditLabVariant.stamp)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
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

    /// Views replaced at accessibility sizes.
    @ViewBuilder
    private var sizeSwitchProbe: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                caption
            }
        } else {
            HStack(spacing: 0) {
                caption
            }
        }
    }

    /// The same views rearranged at accessibility sizes.
    private var sizeLayoutProbe: some View {
        let layout: AnyLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            caption
        }
    }

    /// The session-end question, doubled: two lines in a `VStack`.
    private var wrappedProbe: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: AuditLabVariant.wrappedCaption)
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(identifier)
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

    /// A pen link with this label. The identifier goes on the button: the audit reports the button, not the text inside it.
    private func buttonProbe(_ label: some View) -> some View {
        HStack(spacing: 0) {
            Button {
                // A probe: nothing to do.
            } label: {
                label
            }
            .buttonStyle(.notebookLink(.regular))
            .accessibilityIdentifier(identifier)
        }
    }
}

#Preview("Audit lab") {
    AuditLabScreen()
}
#endif
