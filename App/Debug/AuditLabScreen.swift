#if DEBUG
import SwiftUI

/// DEBUG only (`-DVScreen auditLab`): a lab for the accessibility audit's "Text clipped" check ("may be clipped at larger Dynamic Type
/// sizes"). On the Field Notebook screens the audit flags captions that no screenshot shows cut (Mac close-out of 22 October 2026);
/// this screen draws one of them in ten layouts and fonts, `UITests/AuditLabTests` runs only that check on it, in English, and prints
/// which probes were flagged, so the next Mac round gives hard data instead of a theory.
///
/// A paired, repeated measurement. On the real screens the same text in the same layout was flagged at one place and not at another
/// ("Weather Weather" in the same eyebrow: flagged on Home at y 584, not on the scene page at y ≈ 619), so a variant drawn once could
/// pass or fail by where it happened to land. Every variant therefore draws the same caption, "Weather Weather", three times, once at
/// each sub-point vertical phase of a 3x screen (0, 1/3 and 2/3 pt below a whole point), and the phases are the same in every variant:
/// each probe sits at the top of a row whose height is a whole number of points (`AuditLabVariant.rowHeight`; a minimum height, so the
/// row is not a container that cannot grow) with `.padding(.top, phase / 3)` above it, and the rows, the gaps between groups and the
/// screen's padding are whole points too. A layout effect shows as a difference between variants across all three phases, a position
/// effect as a difference between the phases of one variant. The test prints every probe's frame with two decimals.
///
/// Every probe has its own identifier, `lab.<variant>.<phase>` (`AccessibilityID.AuditLab.probe`, the phase counting from 1). The
/// caption is verbatim (not a catalog key). Every variant except L sits in an `HStack`, the way the app's rows place their texts (an
/// `HStack` places each child at exactly the width it measured):
///
/// - A `hug`: `.notebookText(.sectionCaption)` alone.
/// - B `flexFrame`: A + `.frame(maxWidth: .infinity, alignment: .leading)` (the text is offered the whole column).
/// - D `fixedSize`: A + `.fixedSize(horizontal: false, vertical: true)`.
/// - G `sysPlain`: the system `.caption` font alone (control).
/// - H `eyebrowHStack`: label + stamp in an `HStack`, as `DetailSheetHeader`'s eyebrow was before `LabelStampLayout`, without its
///   `.accessibilityElement(children: .combine)` so each text keeps its identifier (the audit reported the combined eyebrow's label as
///   a text of its own anyway: "Longroad Unlock" on the paywall). The stamps are probes too (`H-eyebrowHStackStamp`).
/// - K `eyebrowLayout`: H with `LabelStampLayout` instead of the `HStack`, the label hugging its text (the eyebrows of the
///   22 October build; stamps `K-eyebrowLayoutStamp`).
/// - P `eyebrowFlex`: K with a flexible frame on the label (`.frame(maxWidth: .infinity, alignment: .leading)`), the eyebrows as
///   they are now (stamps `P-eyebrowFlexStamp`). K against P tells whether the label's own frame matters; B against A the same
///   for a single text.
/// - L `vstack`: A as a plain child of the column's `VStack` (offered the whole column; control for A).
/// - M `button`: A as the label of a `Button` in the pen link style (`.notebookLink(.regular)`), the identifier on the button, as the
///   audit reports a button with its label (four of the flagged texts were button labels: "Settings", "Tap to show", "Delete
///   everything", "Use Apple Watch at night instead").
/// - N `buttonLayout`: M with the label in a `LabelStampLayout` with no trailing piece (it reports up to 8 pt more than the text
///   needs), as `RunningHead`'s page name and "Tap to show" are now. M against N tells whether that offered slack matters to a
///   button's label.
///
/// The first lab's C (trailing padding: the audit reports a text's own frame, which leaves padding out) and I and J (paragraphs) are
/// gone, and so are the font variants E (small-caps face without tracking) and F (system font with tracking), which N and P
/// replaced, to keep every probe on one screen (G against A still compares the system font with ours). Everything fits on one
/// iPhone screen at the default text size (778 pt of rows, gaps and padding: the iPhone 17 Pro's height between the status bar
/// and the home indicator, so the last probe ends 8 pt above the indicator): the audit is only known to check what is on screen,
/// and the test reports any probe that is not.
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
    case flexFrame = "B-flexFrame"
    case fixedSize = "D-fixedSize"
    case systemPlain = "G-sysPlain"
    case eyebrowStack = "H-eyebrowHStack"
    case eyebrowLayout = "K-eyebrowLayout"
    case eyebrowFlexLabel = "P-eyebrowFlex"
    case column = "L-vstack"
    case button = "M-button"
    case buttonLayout = "N-buttonLayout"

    /// The caption every probe draws: the pseudo-language "Weather" the audit flagged on Home.
    static let caption: String = "Weather Weather"
    /// An eyebrow's time stamp (the session end sheet's "10:02 – 11:47 AM" without the period).
    static let stamp: String = "10:02 – 11:47"
    /// Probes per variant: one per sub-point phase of a 3x screen.
    static let phases: Int = 3
    /// Space between two variants (whole points, so every row starts on a whole point).
    static let groupGap: CGFloat = 6

    /// The minimum height of one probe's row, in whole points: above the probe's own height plus its phase padding (a caption is
    /// about 15 pt high at the default text size, a link button at least 44).
    var rowHeight: CGFloat {
        switch self {
        case .button, .buttonLayout: 46
        default: 18
        }
    }
}

/// One variant: its probes one under the other, one row per phase.
private struct AuditLabGroup: View {
    let variant: AuditLabVariant

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Zero height, full width: the group is as wide as the column, as the app's columns are (a rule or a flexible sibling
            // spans them), so a plain child (variant L) is offered the whole column whichever width the stack passes on.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: 0)
            ForEach(0..<AuditLabVariant.phases, id: \.self) { phase in
                AuditLabRow(variant: variant, phase: phase)
            }
        }
    }
}

/// One probe in its row: `phase / phases` pt below the row's top, which is a whole point.
private struct AuditLabRow: View {
    let variant: AuditLabVariant
    let phase: Int

    var body: some View {
        let offset: CGFloat = CGFloat(phase) / CGFloat(AuditLabVariant.phases)
        AuditLabProbe(variant: variant, index: phase + 1)
            .padding(.top, offset)
            .frame(minHeight: variant.rowHeight, alignment: .topLeading)
    }
}

/// One probe: the caption in the variant's layout, with its identifier.
private struct AuditLabProbe: View {
    let variant: AuditLabVariant
    let index: Int

    var body: some View {
        switch variant {
        case .hug: hugProbe
        case .flexFrame: flexFrameProbe
        case .fixedSize: fixedSizeProbe
        case .systemPlain: systemPlainProbe
        case .eyebrowStack: eyebrowStackProbe
        case .eyebrowLayout: eyebrowLayoutProbe
        case .eyebrowFlexLabel: eyebrowFlexLabelProbe
        case .column: caption
        case .button: buttonProbe
        case .buttonLayout: buttonLayoutProbe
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

    private var stamp: some View {
        Text(verbatim: AuditLabVariant.stamp)
            .notebookText(.stamp)
            .accessibilityIdentifier(AccessibilityID.AuditLab.probe(variant.rawValue + "Stamp", index))
    }

    private var hugProbe: some View {
        HStack(spacing: 0) {
            caption
        }
    }

    private var flexFrameProbe: some View {
        HStack(spacing: 0) {
            caption
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var fixedSizeProbe: some View {
        HStack(spacing: 0) {
            caption
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var systemPlainProbe: some View {
        HStack(spacing: 0) {
            Text(verbatim: AuditLabVariant.caption)
                .font(.caption)
                .accessibilityIdentifier(identifier)
        }
    }

    /// `DetailSheetHeader`'s eyebrow before `LabelStampLayout` (without the combine, see `AuditLabScreen`).
    private var eyebrowStackProbe: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            caption
            stamp
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `DetailSheetHeader`'s eyebrow in the 22 October build (`LabelStampLayout`, the label hugging its text; without the
    /// combine, see `AuditLabScreen`).
    private var eyebrowLayoutProbe: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            caption
                .fixedSize(horizontal: false, vertical: true)
            stamp
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `DetailSheetHeader`'s eyebrow as it is now (`LabelStampLayout`, a flexible frame on the label; without the combine, see
    /// `AuditLabScreen`).
    private var eyebrowFlexLabelProbe: some View {
        LabelStampLayout(alignment: .firstTextBaseline, gap: 9) {
            caption
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            stamp
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The caption as a button's label. The identifier goes on the button: the audit reports the button, not the text inside it.
    private var buttonProbe: some View {
        HStack(spacing: 0) {
            Button {
                // A probe: nothing to do.
            } label: {
                captionText
            }
            .buttonStyle(.notebookLink(.regular))
            .accessibilityIdentifier(identifier)
        }
    }

    /// M with the label in a `LabelStampLayout` without a trailing piece, as `RunningHead`'s page name and "Tap to show" are now.
    private var buttonLayoutProbe: some View {
        HStack(spacing: 0) {
            Button {
                // A probe: nothing to do.
            } label: {
                LabelStampLayout(alignment: .center, gap: 0) {
                    captionText
                        .fixedSize(horizontal: false, vertical: true)
                }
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
