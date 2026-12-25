import Foundation
import Insights

/// Whether the line that says the picture can be touched still stands under the headline (D-UI-25, 25 December 2026; the plan's
/// 3.10 d and 3.12 d): on a sample day until something has been touched once; on the person's own Home too, but no longer than the
/// first day it stood there. Then never again.
///
/// One number, which the app keeps for both (`rawValue`): 0 while neither has happened, then the first day on the person's own Home
/// (`LocalDay.dayNumber`), then -1 for good.
public struct SceneTouchHint: RawRepresentable, Sendable, Equatable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// Nothing touched yet, and the person's own Home has not shown the line.
    public static let new = SceneTouchHint(rawValue: 0)
    /// Something has been touched.
    public static let learned = SceneTouchHint(rawValue: -1)

    public func stands(on today: LocalDay, isSample: Bool) -> Bool {
        if self == .learned { return false }
        return isSample || self == .new || rawValue == today.dayNumber
    }

    /// The person's own Home shows the line on `today`: from now on it stands for that day alone.
    public func shown(on today: LocalDay) -> SceneTouchHint {
        self == .new ? SceneTouchHint(rawValue: today.dayNumber) : self
    }

    /// The line. Without the person where the picture's person does not answer (body age turned off).
    public static func line(personAnswers: Bool) -> CatalogLine {
        CatalogLine(personAnswers ? "scene.answer.hint" : "scene.answer.hint.noPerson")
    }
}
