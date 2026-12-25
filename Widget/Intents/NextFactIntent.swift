#if LONGROAD_FREE
import AppIntents
import Foundation
import Storage
import WidgetCore

/// A touch on him in the Home Screen widget: the line in the sky says why (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8.2 and 3.12 (a)).
///
/// A plain `AppIntent`, run in the widget's own process like `ShowAgeLineIntent`: it writes one App Group value (`WidgetTap.touch`), wakes no
/// app and opens no store. WidgetKit asks for the timeline again after a control's intent, outside the reload budget, and the provider
/// reads the value (`SceneWidgetTimeline.withWords`). The words themselves change with the touch, before that: the control draws them
/// (`DrawnFigureWords`).
///
/// It carries what the control promised, the size of the widget and the number of the answer drawn with the touch, so the timeline
/// after it says the same. While an answer stands it changes nothing (`WidgetTap.touched`).
struct NextFactIntent: AppIntent {
    static let title: LocalizedStringResource = "Say Why"
    static let isDiscoverable = false

    /// "small" or "medium" (`DrawnFigureWarmUp.size(_:)`).
    @Parameter(title: "Size")
    var size: String

    /// The number of the answer in the round, 1 for the first (`WidgetLine.Touch.turn`).
    @Parameter(title: "Answer")
    var turn: Int

    init() {}

    init(size: String, turn: Int) {
        self.size = size
        self.turn = turn
    }

    func perform() async throws -> some IntentResult {
        if let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) {
            WidgetTap.touch(turn: turn, size: size, at: Date(), calendar: .current, in: defaults)
        }
        return .result()
    }
}
#endif
