import AppPresentation
import SceneEngine
import SwiftUI

/// One compact line on Home (23 October 2026; Roger: "Field Notebook style stays; the problem is too much text and a flat
/// hierarchy". Home now leads with the one-line verdict under the picture, and slope and weather become one line each): the
/// margin icon, the entry's sentence and its number, and the chevron. The whole line is one button that opens the same detail
/// page as the full entry did (`scene.entry.<key>`, `HomeLayout.Entry.isCompact`).
///
/// - What only the detail page shows now: the small-caps label, the record time ("Since Oct 3", "10:00 AM"), the micro mark,
///   the usual range, the hit rate and the confidence marks. The label is not printed (the margin icon stands for it, as on
///   every Field Notebook row), but VoiceOver reads it first: "Slope, Gentle slope · Steady, 46 ms".
/// - Nothing is truncated: a long sentence wraps and the number stays on its first line; at accessibility sizes the number goes
///   under the sentence, as in `ReadoutMeasure`.
/// - Pending ("Not yet", waiting for data): the icon in ink-3, the sentence in ink-2 and the number "—" (`ReadoutValue.pending`),
///   the same inks as a pending `ReadoutEntry`.
/// - A Home-only view (not in `App/Notebook/`): it borrows `ReadoutValue`, `NotebookRowButtonStyle` and the margin metrics of
///   `ReadoutEntry` without changing them.
struct CompactEntry: View {
    let mark: NotebookMark
    let label: Text
    let title: Text
    let value: ReadoutValue?
    let isPending: Bool
    let identifier: String
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.entryIcon
    @ScaledMetric(relativeTo: .footnote) private var chevronSize: CGFloat = NotebookMetrics.chevron

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 0) {
                icon
                line
                    .padding(.leading, NotebookMetrics.textGap)
                    .frame(maxWidth: .infinity, alignment: .leading)
                chevron
            }
            .padding(.vertical, 11)
            .frame(minHeight: NotebookMetrics.minimumHitTarget)
            .overlay(alignment: .bottom) {
                NotebookRule()
            }
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(NotebookRowButtonStyle())
        .accessibilityIdentifier(identifier)
    }

    /// The margin icon (26, centred in the margin column, as on a full entry). It carries the entry's label for VoiceOver.
    private var icon: some View {
        MarkImage(mark)
            .frame(width: iconSize, height: iconSize)
            .foregroundStyle(isPending ? NotebookColor.ink3.color : NotebookColor.ink.color)
            .frame(width: NotebookMetrics.marginColumn)
            .accessibilityElement()
            .accessibilityLabel(label)
    }

    /// The sentence and the number: side by side on the sentence's first baseline, stacked at accessibility sizes.
    @ViewBuilder
    private var line: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                sentence
                if let value {
                    value
                }
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                sentence
                if let value {
                    value
                }
            }
        }
    }

    /// The sentence (17.5 medium, like a full entry's): it takes the width the number leaves and wraps there, never truncated.
    private var sentence: some View {
        title
            .notebookText(.entrySentence, color: isPending ? NotebookColor.ink2 : NotebookColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var chevron: some View {
        MarkImage(.chevron)
            .frame(width: chevronSize, height: chevronSize)
            .foregroundStyle(NotebookColor.ink3.color)
            .padding(.leading, 4)
            .frame(width: NotebookMetrics.chevronColumn, alignment: .leading)
    }
}

/// Slope as one line: the slope and its tier ("Gentle slope · Steady") and the 7-night average in ms. While there is no reading,
/// what it waits for ("Waiting on sleep data") and "—"; the reason and the usual range are on the detail page.
struct CompactSlopeEntry: View {
    let state: SlopeReadout.State
    let action: () -> Void

    var body: some View {
        switch state {
        case .reading(let readout):
            CompactEntry(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), title: Text(ReadoutText.slopeTitle(readout.tier)),
                value: Self.value(readout), isPending: false, identifier: HomeLayout.Entry.slope.identifier, action: action
            )
        case .waiting(let wait):
            CompactEntry(
                mark: .slope, label: Text(HomeLayout.Entry.slope.labelKey), title: Text(ReadoutText.slopeWaitTitle(wait)),
                value: ReadoutValue.pending, isPending: true, identifier: HomeLayout.Entry.slope.identifier, action: action
            )
        }
    }

    /// 「46 ms」; no average yet: 「—」.
    static func value(_ readout: SlopeReadout) -> ReadoutValue {
        guard let milliseconds = readout.milliseconds else { return ReadoutValue.pending }
        return ReadoutValue(Text(Int(milliseconds.rounded()), format: .number), unit: Text("home.unit.ms"))
    }
}

/// Weather as one line: the icon of the weather now, 「Clear until 2:10 PM」 and how long until the next change (「4 h 10 m」; no
/// number when it stays the same for the rest of the day, the sentence says so). Before there is a forecast, what it starts
/// with and 「—」.
struct CompactWeatherEntry: View {
    let readouts: HomeReadouts
    let action: () -> Void

    var body: some View {
        switch readouts.weather {
        case .forecast(let readout):
            CompactEntry(
                mark: ReadoutText.weatherMark(readout.current), label: Text(HomeLayout.Entry.weather.labelKey),
                title: ReadoutText.weatherTitle(readout.title), value: Self.value(readout.remaining), isPending: false,
                identifier: HomeLayout.Entry.weather.identifier, action: action
            )
        case .waiting:
            CompactEntry(
                mark: .pending, label: Text(HomeLayout.Entry.weather.labelKey), title: Text(readouts.firstRun ? waitFirstTitle : waitTitle),
                value: ReadoutValue.pending, isPending: true, identifier: HomeLayout.Entry.weather.identifier, action: action
            )
        }
    }

    private var waitFirstTitle: LocalizedStringKey { "home.weather.wait.firstData" }
    private var waitTitle: LocalizedStringKey { "home.weather.wait.lastNight" }

    /// 「4 h 10 m」（不足一小时只写分，不足一分钟写「1 m」：换天气那一刻还没到）；不再换天气时没有数（标题已说「for the rest of the day」）。
    static func value(_ remaining: TimeInterval?) -> ReadoutValue? {
        guard let remaining, let parts = DurationParts.make(countdown: remaining) else { return nil }
        let minutes = ReadoutValue.Segment(number: Text(parts.minutes, format: .number), unit: Text("home.unit.minutes"))
        guard parts.hours > 0 else { return ReadoutValue(segments: [minutes]) }
        let hours = ReadoutValue.Segment(number: Text(parts.hours, format: .number), unit: Text("home.unit.hours"))
        return ReadoutValue(segments: [hours, minutes])
    }
}

/// A compact line before the readouts can be shown (entitlement not decided yet, R-P6-23, or Home's readouts not read once):
/// 「Not yet」 and 「—」, disabled like the full `NotYetEntry` (VoiceOver reads "dimmed"; the look does not change).
struct CompactNotYetEntry: View {
    let entry: HomeLayout.Entry

    var body: some View {
        CompactEntry(
            mark: entry.mark, label: Text(entry.labelKey), title: Text("home.entry.pending"), value: ReadoutValue.pending,
            isPending: true, identifier: entry.identifier, action: {}
        )
        .disabled(true)
    }
}

#if DEBUG
/// Preview: the two compact lines (a reading and a long sentence that wraps), a waiting line and a not-yet line; light and dark.
private struct CompactEntryPreview: View {
    var body: some View {
        VStack(spacing: 0) {
            NotebookRule()
            CompactEntry(
                mark: .slope, label: Text(verbatim: "Slope"), title: Text(verbatim: "Gentle slope · Steady"),
                value: ReadoutValue(Text(verbatim: "46"), unit: Text(verbatim: "ms")), isPending: false, identifier: "preview.slope",
                action: {}
            )
            CompactEntry(
                mark: .weatherCloudy, label: Text(verbatim: "Weather"), title: Text(verbatim: "Cloudy until 12:45 PM, then rain"),
                value: ReadoutValue(segments: [
                    .init(number: Text(verbatim: "4"), unit: Text(verbatim: "h")),
                    .init(number: Text(verbatim: "10"), unit: Text(verbatim: "m")),
                ]),
                isPending: false, identifier: "preview.weather", action: {}
            )
            CompactEntry(
                mark: .slope, label: Text(verbatim: "Slope"), title: Text(verbatim: "Waiting on sleep data"), value: ReadoutValue.pending,
                isPending: true, identifier: "preview.waiting", action: {}
            )
            CompactEntry(
                mark: .pending, label: Text(verbatim: "Weather"), title: Text(verbatim: "Not yet"), value: ReadoutValue.pending,
                isPending: true, identifier: "preview.notYet", action: {}
            )
            .disabled(true)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Compact entries, light") {
    CompactEntryPreview()
}

#Preview("Compact entries, dark") {
    CompactEntryPreview()
        .preferredColorScheme(.dark)
}
#endif
