#if LONGROAD_MOTION_TEST
import Foundation
import SceneEngine
import SceneRendering
import SwiftUI
import VitalsCore
import WidgetCore
import WidgetKit

/// The touch test (26 December 2026, D-UI-31): "Longroad — touch test (MVP)", small and medium, in the Internal build only.
///
/// It is the drawn widget itself (`DrawnFilmEntryView`, `DrawnFilmTimelineProvider`) over a made-up morning, always the same one. A simulator, or a
/// phone before its first night, has no day, and there a touch on him opens the app. Here he walks from the start and at every hour, in the evening
/// and at night too (`choice`), so that a touch can be tried and the check on the Mac says the same whenever it runs: tools/widget-sim-check.sh
/// (`WidgetSimCheckTests.testTouchHim`), and a finger on Roger's phone. It asks no store, the day is no one's, and its touches are its own
/// (`WidgetTouch`).
///
/// Its kind is that of the test it took the place of (the words test, 25 December 2026), so one already on a phone stays where it is.
struct TouchTestWidget: Widget {
    nonisolated static let kind = "com.longroad.app.widget.words-test"

    var body: some WidgetConfiguration {
        let walking = DrawnFilmMood(age: .old, doing: .walk)
        let provider = DrawnFilmTimelineProvider(kind: Self.kind, day: TouchTestDay.timeline, choice: walking)
        return StaticConfiguration(kind: Self.kind, provider: provider) { entry in
            DrawnFilmEntryView(entry: entry, kind: Self.kind)
                .unredactedSample(entry.scene.isSample)
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName(TouchTestCopy.name.text(WidgetLanguage.current))
        .description(TouchTestCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// Its name and sentence in the widget gallery, in the Internal build alone; tools/check-release-harness.sh fails a Beta or a Release build
/// that holds the name's "(MVP)".
enum TouchTestCopy {
    static let name = LocalizedCopy(en: "Longroad — touch test (MVP)", zhHans: "Longroad 点击测试（MVP）")
    static let description = LocalizedCopy(
        en: "A test: a made-up morning, to try a touch on him.", zhHans: "测试：一个编出来的早晨，用来试着点他。"
    )
}

/// The made-up morning: a short night, so an old man, on a low hill with half the energy.
enum TouchTestDay {
    /// One picture from now on, a morning's at any hour; only the light is the clock's.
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
