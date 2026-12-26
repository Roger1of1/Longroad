import Foundation
import SceneEngine

/// A touch on the scene Home's picture (D-UI-29, 25 December 2026; `docs/plans/2026-12-25-coast-and-pages.md`, section 8): one touch on the
/// road, the sky's piece or the person opens the page that explains it (`ScenePart.page`), and nothing on Home changes. Where a finger lands
/// is `SceneTouchMap`'s to say (SceneRendering).
///
/// For a part of that day the first touch was answered in the headline's place and the second opened the page (D-UI-25).
public enum SceneTouch {

    /// What the day's sentence leads to (`SceneDayAdvice.opening`).
    public enum Opening: Sendable, Equatable {
        case page(HomeLayout.Entry)
        /// Every reading at once, for a sentence with no page of its own behind it.
        case details
    }

    /// Whether a finger that went `farthest` points from where it came down still touched what it came down on: up to the distance
    /// from which the Notebook's pull has it (`NotebookMotion.Pull.startDistance`).
    public static func stayed(farthest: Double) -> Bool {
        farthest < NotebookMotion.Pull.startDistance
    }
}

extension ScenePart {
    /// The page a touch on the part opens: Energy, Recovery, You today.
    public var page: HomeLayout.Entry {
        switch self {
        case .sky: .weather
        case .hill: .slope
        case .you: .figureAge
        }
    }

    /// The page's name: what VoiceOver calls the action on the picture that opens it.
    public var pageName: CatalogLine {
        switch self {
        case .sky: CatalogLine("home.notebook.name.energy")
        case .hill: CatalogLine("home.notebook.name.slope")
        case .you: CatalogLine("home.entry.figureAge.label")
        }
    }
}
