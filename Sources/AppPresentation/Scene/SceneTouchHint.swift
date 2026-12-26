import Foundation
import Insights
import SceneEngine

/// Whether the caption that says the picture can be touched still stands on the scene Home, under the grabber (D-UI-25, 25 December 2026;
/// the plan's 3.10 d and 3.12 d; it stood under the headline until D-UI-29, `docs/plans/2026-12-25-coast-and-pages.md`, 8.1): on a sample
/// day until something has been touched once; on the person's own Home too, but no longer than the first day it stood there. Then never
/// again. Whether it fits is `SceneNotebookHandle`'s to say (SceneRendering).
///
/// One number, which the app keeps for both (`rawValue`): 0 while neither has happened, then the first day on the person's own Home
/// (`LocalDay.dayNumber`), then -1 for good.
public struct SceneTouchHint: RawRepresentable, Sendable, Equatable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// Nothing touched yet, and the person's own Home has not shown the caption.
    public static let new = SceneTouchHint(rawValue: 0)
    /// Something has been touched.
    public static let learned = SceneTouchHint(rawValue: -1)

    public func stands(on today: LocalDay, isSample: Bool) -> Bool {
        if self == .learned { return false }
        return isSample || self == .new || rawValue == today.dayNumber
    }

    /// The person's own Home shows the caption on `today`: from now on it stands for that day alone.
    public func shown(on today: LocalDay) -> SceneTouchHint {
        self == .new ? SceneTouchHint(rawValue: today.dayNumber) : self
    }

    /// The caption's words on a page whose picture opens the pages of `parts`; nil where it does not stand. Without the person where the
    /// picture's person opens none (body age turned off). None with VoiceOver on (`voiceOver`): it does not tap the picture, it hears the
    /// same pages as the picture's actions.
    public func caption(parts: [ScenePart], on today: LocalDay, isSample: Bool, voiceOver: Bool) -> CatalogLine? {
        guard !parts.isEmpty, !voiceOver, stands(on: today, isSample: isSample) else { return nil }
        return CatalogLine(parts.contains(.you) ? "scene.answer.hint" : "scene.answer.hint.noPerson")
    }
}
