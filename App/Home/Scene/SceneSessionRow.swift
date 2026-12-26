import AppCore
import AppPresentation
import FocusSession
import SceneRendering
import SwiftUI
import VitalsCore

/// The scene Home's card while a focus session runs, and only then (D-UI-30, 26 December 2026): the session's row over "End focus", on the
/// strip the classic Home's actions stand on. Until that day the card stood there every day, with two buttons under the row.
struct SceneSessionFoot: View {
    let panel: FocusPanelState
    let now: Date
    let noted: NotedSegment?
    let onRateSegment: (SegmentRatingPrompt, SelfRating) -> Void
    let onEnd: () -> Void

    var body: some View {
        HomeActionStrip(identifier: AccessibilityID.Scene.bottomLinks) {
            SceneSessionRow(panel: panel, now: now, noted: noted, onRateSegment: onRateSegment)
        } buttons: {
            Button(action: onEnd) {
                // Alone on the strip it is offered the whole line (`RowOrColumnLayout.Distribution.spread`), and takes it.
                Label {
                    Text("focus.end")
                } icon: {
                    MarkImage(.end)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(AccessibilityID.Focus.endButton)
        }
    }
}

/// The card's row (D-UI-25, 25 December 2026; the plan's 3.10 j): what runs and since when, in two lines, and beside them the shape that
/// fills (`SessionProgressShape`). Nothing stands over the picture. How long the stretch lasts and what comes after it is the headline's to
/// say (`SceneSessionWords`).
///
/// - **On a walk** the row first asks how the stretch before it felt: the question over the five faces, 30 pt more, until one is
///   tapped or the walk ends. What was tapped then stands in the second line for the rest of the walk.
/// - **At the accessibility text sizes** the shape stands alone; the headline has the words.
struct SceneSessionRow: View {
    let panel: FocusPanelState
    /// Home's moment (`HomeReadouts.now`).
    let now: Date
    /// The rating given on this walk already (`NotedSegment`); nil: none.
    let noted: NotedSegment?
    let onRateSegment: (SegmentRatingPrompt, SelfRating) -> Void

    @Environment(\.copyLanguage) private var language
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The shape's height, and the width the page has at that height (`ReadingPage`); the road and the trail share the width.
    private static let shapeHeight: CGFloat = 40
    private static let shapeWidth: CGFloat = shapeHeight * CGFloat(ReadingPage.width / ReadingPage.height)
    /// Inside the card, on either side of the row.
    private static let inset: CGFloat = 6
    /// Between the words and the shape.
    private static let gap: CGFloat = 12
    /// How far the words may shrink before they would be cut off.
    private static let smallestWords: CGFloat = 0.7

    var body: some View {
        row
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Focus.panel)
    }

    @ViewBuilder
    private var row: some View {
        if let prompt = panel.segmentRating {
            SceneFootRow(prompt: LocalizedStringKey("focus.segmentRating.prompt")) {
                SegmentRatingStrip(prompt: prompt, style: .compact, onRate: onRateSegment)
            }
            // The question keeps to the row's place: at the largest sizes it would take the picture's.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        } else {
            SceneFootRow { progress }
        }
    }

    private var progress: some View {
        HStack(spacing: Self.gap) {
            if !dynamicTypeSize.isAccessibilitySize {
                words
                    .layoutPriority(1)
                Spacer(minLength: 0)
            }
            SessionProgressShape(progress: panel.progress, now: now, showsNote: false)
                .frame(maxWidth: Self.shapeWidth, maxHeight: Self.shapeHeight)
        }
        .padding(.horizontal, Self.inset)
    }

    /// "Focusing" and "Since 9:40 AM".
    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: panel.progress.title(language))
                .notebookFont(NotebookFont.caption)
                .foregroundStyle(NotebookColor.ink2.color)
            secondLine
                .notebookFont(NotebookFont.emphasis)
                .foregroundStyle(NotebookColor.ink.color)
        }
        .lineLimit(1)
        .minimumScaleFactor(Self.smallestWords)
        .accessibilityElement(children: .combine)
    }

    private var secondLine: Text {
        if let noted, noted.walk == panel.progress.interval {
            let word: String = SceneVocabulary.selfRatingWord(noted.rating.rawValue, language: language)
            return Text("focus.endSheet.noted \(word)")
        }
        return Text("focus.session.since \(panel.progress.interval.lowerBound, format: .dateTime.hour().minute())")
    }
}

#if DEBUG
/// Preview: the card in a focused stretch, on a walk that asks, on the walk once answered, and in a workout.
private struct SceneSessionRowPreview: View {
    private static let start = Date(timeIntervalSinceReferenceDate: 812_000_000)

    private static func panel(_ stage: SessionProgress.Stage, minutes: Double, asks: Bool = false) -> FocusPanelState {
        FocusPanelState(
            progress: SessionProgress(stage: stage, interval: start...start.addingTimeInterval(minutes * 60), countsDown: stage == .reading),
            bucket: .midway, segmentRating: asks ? SegmentRatingPrompt(sessionID: UUID(), readingIndex: 0) : nil,
            nextWalkMinutes: stage == .reading ? 5 : nil, returnsToFocus: stage == .walking
        )
    }

    private func card(_ panel: FocusPanelState, noted: NotedSegment? = nil) -> some View {
        SceneSessionFoot(panel: panel, now: Self.start.addingTimeInterval(120), noted: noted, onRateSegment: { _, _ in }, onEnd: {})
    }

    var body: some View {
        VStack(spacing: 16) {
            card(Self.panel(.reading, minutes: 4))
            card(Self.panel(.walking, minutes: 5, asks: true))
            card(
                Self.panel(.walking, minutes: 5),
                noted: SelfRating(rawValue: 4).map { NotedSegment(walk: Self.start...Self.start.addingTimeInterval(300), rating: $0) }
            )
            card(Self.panel(.exercising, minutes: 180))
        }
        .frame(maxHeight: .infinity)
        .notebookPage()
    }
}

#Preview("Scene session row, light") {
    SceneSessionRowPreview()
}

#Preview("Scene session row, dark") {
    SceneSessionRowPreview()
        .preferredColorScheme(.dark)
}
#endif
