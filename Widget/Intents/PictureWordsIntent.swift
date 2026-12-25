#if LONGROAD_FREE
import AppIntents
import Foundation
import Storage
import WidgetCore

/// A touch on him or on the line of the Home Screen widget: for ten seconds words name the whole picture (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13).
///
/// A plain `AppIntent`, run in the widget's own process like `ShowAgeLineIntent`: it writes one App Group value (`WidgetTap.touch`), wakes no
/// app and opens no store. WidgetKit asks for the timeline again after a control's intent, outside the reload budget, and the provider
/// reads the value (`SceneWidgetTimeline.withWords`). The words themselves come with the touch, before that: the control draws them
/// (`DrawnFigureWords`). While they stand a touch that still reaches it changes nothing (`WidgetTap.touched`).
struct PictureWordsIntent: AppIntent {
    static let title: LocalizedStringResource = "What the Picture Says"
    static let isDiscoverable = false

    /// "small" or "medium" (`DrawnFigureWarmUp.size(_:)`).
    @Parameter(title: "Size")
    var size: String

    init() {}

    init(size: String) {
        self.size = size
    }

    func perform() async throws -> some IntentResult {
        if let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) {
            WidgetTap.touch(size: size, at: Date(), in: defaults)
        }
        return .result()
    }
}
#endif
