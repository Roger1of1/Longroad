#if LONGROAD_FREE && LONGROAD_MOTION_TEST
import Foundation
import SceneEngine
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The words test (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13): "Longroad — words test (MVP)",
/// small and medium, in the Internal build only, as the motion test is (`MotionTestWidget`).
///
/// It is the drawn widget itself (`DrawnFigureEntryView`, `DrawnFigureTimelineProvider`) over a made-up morning, always the same one. A
/// simulator, or a phone before its first night, has no day to speak of: its Hillside Walker says "Open Longroad" and there is nothing to
/// touch. Here the words stand from the start, so that the touch can be tried: tools/widget-sim-check.sh does
/// (`WidgetSimCheckTests.testTouchTheWords`), and a finger can on Roger's phone. It asks no store, and the day is no one's.
///
/// The touch is the real one, kept where the real one is (`WidgetTap`), so an answer here counts toward the three after which the hint
/// goes.
struct WordsTestWidget: Widget {
    nonisolated static let kind = "com.longroad.app.widget.words-test"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: DrawnFigureTimelineProvider(kind: Self.kind, day: WordsTestDay.timeline)) { entry in
            WordsTestView(entry: entry)
                .unredacted()
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL(answering: entry.scene.content.line?.about))
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName(WordsTestCopy.name.text(WidgetLanguage.current))
        .description(WordsTestCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// The drawn widget's view, the small one with its own control and the medium one with the other, so that one build tries both on a phone:
/// the toggle, whose words come with the finger, and the button, whose words come with the next timeline (`DrawnFigureWords.Control`).
private struct WordsTestView: View {
    let entry: DrawnFigureEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        DrawnFigureEntryView(entry: entry, kind: WordsTestWidget.kind, control: family == .systemMedium ? .button : .toggle)
    }
}

/// Its name and sentence in the widget gallery, in the Internal build alone; tools/check-release-harness.sh fails a Beta or a Release build
/// that holds the name's "(MVP)".
enum WordsTestCopy {
    static let name = LocalizedCopy(en: "Longroad — words test (MVP)", zhHans: "Longroad 文字测试（MVP）")
    static let description = LocalizedCopy(
        en: "A test: a made-up morning, to try the touch. Small has the toggle, medium the button.",
        zhHans: "测试：一个编出来的早晨，用来试点击。小号用开关，中号用按钮。"
    )
}

/// The made-up morning: a short night, so an old man, on a low hill with half the energy. Of the morning's lines the one with the most to
/// answer: the hours, the word by the clouds and the word in the hill are all there.
enum WordsTestDay {
    /// One picture from now on, a morning at any hour.
    @Sendable static func timeline() async -> SceneWidgetTimeline {
        let now = Date()
        let morning = SceneWidgetEntry(
            date: now, parameters: parameters, showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
        )
        return SceneWidgetTimeline(entries: [morning], policy: .never, morningEnds: now.addingTimeInterval(2 * 86_400))
    }

    private static let parameters = SceneParameters(
        slopeTier: .care, position: 0.08, projectedPosition: nil, weather: .cloudy, body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1,
        subtitle: "", ageLine: "", sceneVersion: SceneEngine.version, figureAge: .old, figureAgeCause: .sleepLength,
        readout: DayReadout(night: NightHours(asleepHours: 5 + 50.0 / 60, usualHours: 7.6))
    )
}
#endif
