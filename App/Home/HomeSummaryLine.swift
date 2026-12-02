import AppPresentation
import SceneEngine
import SwiftUI
import VitalsCore

/// Home's summary line under the verdict (D-UI-14, mock A2): the slope, the sky and today's road in plain words, "Flat ·
/// Clear · 62% of today's road" (Chinese "平地 · 晴 · 今天的路走了 62%"), in Home's upright type (`homeSummary`, 17 pt, ink-2,
/// lining figures). Which parts are there is `HomeSummary`'s decision; the numbers stay one tap deeper, under "Notes".
///
/// - One text, wrapping when it is long, never truncated; VoiceOver reads it as one line with commas between the parts
///   (`scene.summary.join.spoken`), so the dots are not read out and the parts do not come as separate stops after the picture,
///   whose own label already names the slope and the weather.
/// - Identifier `scene.summary` (UI tests and the audit wait for it: it is there once the readouts are read).
struct HomeSummaryLine: View {
    let summary: HomeSummary

    var body: some View {
        Self.line(summary, spoken: false)
            .notebookText(.homeSummary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.trailingGutter)
            .accessibilityLabel(Self.line(summary, spoken: true))
            .accessibilityIdentifier(AccessibilityID.Scene.summary)
    }

    /// The parts joined two at a time through the catalog (each language picks its separator): " · " printed, ", " spoken.
    static func line(_ summary: HomeSummary, spoken: Bool) -> Text {
        let parts: [Text] = summary.parts.map(part)
        guard let first = parts.first else { return Text(verbatim: "") }
        return parts.dropFirst().reduce(first) { line, next in
            spoken ? Text("scene.summary.join.spoken \(line) \(next)") : Text("scene.summary.join \(line) \(next)")
        }
    }

    static func part(_ part: HomeSummary.Part) -> Text {
        switch part {
        case .age(let level): Text(ageWord(level))
        case .slope(let slope): Text(slopeWord(slope))
        case .sky(let weather): Text(skyWord(weather))
        case .road(let percent): Text("scene.summary.road \(percent)")
        }
    }

    /// Today's age, first on the line ("A child's day"; the daily age's phase 2).
    static func ageWord(_ level: FigureAgeLevel) -> LocalizedStringKey {
        switch level {
        case .child: "scene.summary.age.child"
        case .middle: "scene.summary.age.middle"
        case .old: "scene.summary.age.old"
        }
    }

    /// The slope in the picture ("Flat"; D-UI-24's four kinds: downhill, flat, uphill, very steep; the tier's word is in Notes and on
    /// the detail page).
    static func slopeWord(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .go: "scene.summary.slope.downhill"
        case .steady: "scene.summary.slope.flat"
        case .care: "scene.summary.slope.uphill"
        case .recover: "scene.summary.slope.steep"
        }
    }

    /// The sky now ("Clear").
    static func skyWord(_ weather: Weather) -> LocalizedStringKey {
        switch weather {
        case .clear: "scene.summary.sky.clear"
        case .cloudy: "scene.summary.sky.cloudy"
        case .rain: "scene.summary.sky.rain"
        }
    }
}

#if DEBUG
/// Preview: the full line, a first-run line (the road alone) and a long line that wraps; light and dark.
private struct HomeSummaryLinePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HomeSummaryLine(summary: HomeSummary(parts: [.slope(.steady), .sky(.clear), .road(percent: 62)]))
            HomeSummaryLine(summary: HomeSummary(parts: [.age(.old), .slope(.steady), .sky(.clear), .road(percent: 62)]))
            HomeSummaryLine(summary: HomeSummary(parts: [.road(percent: 12)]))
            HomeSummaryLine(summary: HomeSummary(parts: [.slope(.recover), .sky(.cloudy), .road(percent: 100)]))
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Home summary line, light") {
    HomeSummaryLinePreview()
}

#Preview("Home summary line, dark") {
    HomeSummaryLinePreview()
        .preferredColorScheme(.dark)
}
#endif
