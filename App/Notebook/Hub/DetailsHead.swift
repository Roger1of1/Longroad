import AppPresentation
import SwiftUI

/// What the scene Home hands to Details beside the day's readings, because its own picture has no words and no buttons for it (D-UI-30, 26
/// December 2026; `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, 2.2): Settings, and the start of a focus session. Both are the
/// person's own, over a sample day's Details too. The classic Home hands over nothing: it keeps its buttons, and Details its name.
struct HomeInDetails {
    /// Home's layout at a moment: whether a session can begin now, and how long its first stretch is (`HomeLayout.Layout.primary`).
    let layout: (Date) -> HomeLayout.Layout
    /// Starts a session, as Home's button did; Details is closed first.
    let startFocus: () -> Void
    /// Settings has closed again over Details: what may have been changed there is read again.
    let settingsClosed: () -> Void
}

/// The top of Details on the scene Home: the day as Home writes it (or the sample's stamp), Settings and the close button. Its name stands
/// nowhere, for the eye; VoiceOver says it before the day.
struct DetailsTopRow: View {
    let openSettings: () -> Void
    let close: NotebookCloseAction

    @Environment(\.sampleMark) private var sampleMark
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            day
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: openSettings) {
                MarkImage(.settings)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(.notebookIcon)
            .accessibilityLabel(Text("common.settings"))
            .accessibilityIdentifier(AccessibilityID.Notebook.settings)
            NotebookCloseButton(close: close)
        }
        // Where the pages have theirs, so that the close button stays at its place when one opens over Details.
        .padding(.leading, SheetTopRow.leading)
        .padding(.trailing, SheetTopRow.trailing)
        .padding(.top, SheetTopRow.top)
        .modifier(NotebookSheetGrabber())
    }

    @ViewBuilder
    private var day: some View {
        let ink: Color = NotebookColor.ink2.color
        if let sampleMark {
            SampleStamp(words: Text(sampleMark.key), style: .headerLabel, ink: ink)
                .accessibilityLabel(Text("home.notebook.join \(Text("home.notebook.title")) \(Text(sampleMark.key))"))
                .accessibilityIdentifier(AccessibilityID.Sample.detailsStamp)
        } else {
            SceneDateLabel(ink: ink, heads: Text("home.notebook.title"))
        }
    }
}

/// "Focus timer", the last thing on Today: a quiet row without a card, its mark in the middle under the cards' and its words under theirs. A
/// touch starts a session at once, with the day's own minutes, as Home's button did; Home says them, and has "End focus".
struct FocusTimerRow: View {
    /// The first stretch, for VoiceOver, which cannot see Home take over; nil until it has been read.
    let minutes: Int?
    let action: () -> Void

    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: NotebookHubMark.gap) {
                MarkImage(.timer)
                    .frame(width: iconSize, height: iconSize)
                    .frame(minWidth: NotebookHubMark.side)
                Text("focus.timer")
                    .notebookText(.lead, color: .ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                MarkImage(.chevron)
                    .frame(width: chevronSize, height: chevronSize)
                    .foregroundStyle(NotebookColor.ink3.color)
            }
            .foregroundStyle(NotebookColor.ink2.color)
            .padding(NotebookHubMark.cardInsets)
            .frame(minHeight: 52)
        }
        .buttonStyle(NotebookRowButtonStyle())
        // The pressed wash is a rounded patch, as on a card, and not a bar across the sheet.
        .environment(\.notebookCardEdges, NotebookCardEdges(leading: -4, trailing: -4))
        .accessibilityLabel(Text("focus.timer"))
        .accessibilityValue(spokenMinutes)
        .accessibilityIdentifier(AccessibilityID.Notebook.focusTimer)
    }

    private var spokenMinutes: Text {
        guard let minutes else { return Text(verbatim: "") }
        return Text(verbatim: DurationParts(hours: minutes / 60, minutes: minutes % 60).spoken(locale))
    }
}
