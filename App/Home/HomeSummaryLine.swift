import AppPresentation
import SceneEngine
import SwiftUI
import VitalsCore

/// The classic Home's summary line under the day's sentence (D-UI-14, mock A2; the words of D-UI-25): "Your usual self today · Normal
/// recovery · High energy · 6,240 steps" (Chinese "今天和平常一样 · 恢复正常 · 精力充足 · 6,240 步"), in Home's upright type (`homeSummary`,
/// 17 pt, ink-2, lining figures). Which parts are there is `HomeSummary`'s decision; the rest stays one tap deeper, under "Notes".
///
/// - One text, wrapping when it is long, never truncated; VoiceOver reads it as one line with commas between the parts
///   (`scene.summary.join.spoken`), so the dots are not read out and the parts do not come as separate stops after the picture.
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
        case .person(let level): Text(ReadoutText.figureAgeTitle(level))
        case .recovery(let slope): Text(recoveryWords(slope))
        case .energy(let weather): Text(ReadoutText.energyTitle(weather))
        case .steps(let count): ReadoutText.steps(count)
        }
    }

    /// Recovery named with its word ("Normal recovery"): on the line it has no label beside it.
    static func recoveryWords(_ slope: SlopeTier) -> LocalizedStringKey {
        switch slope {
        case .go: "scene.summary.recovery.good"
        case .steady: "scene.summary.recovery.normal"
        case .care: "scene.summary.recovery.low"
        case .recover: "scene.summary.recovery.veryLow"
        }
    }
}

#if DEBUG
/// Preview: the line without and with the person, a first-run line (the steps alone) and a long line that wraps; light and dark.
private struct HomeSummaryLinePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HomeSummaryLine(summary: HomeSummary(parts: [.recovery(.steady), .energy(.clear), .steps(6_240)]))
            HomeSummaryLine(summary: HomeSummary(parts: [.person(.old), .recovery(.steady), .energy(.clear), .steps(6_240)]))
            HomeSummaryLine(summary: HomeSummary(parts: [.steps(1_200)]))
            HomeSummaryLine(summary: HomeSummary(parts: [.person(.middle), .recovery(.recover), .energy(.cloudy), .steps(12_480)]))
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
