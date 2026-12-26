import Foundation

/// A part of the picture that stands for one reading, and whose page a touch on it opens (D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.4; D-UI-29): the sky is energy, the hill is recovery, the person is
/// how today compares with the person's own usual. In the order VoiceOver offers their pages.
///
/// Here rather than in SceneRendering, because Home's words, the touches on its picture and a widget's link all name a part. Nothing
/// stores the raw values; a link and the accessibility identifiers carry them.
public enum ScenePart: String, Sendable, Hashable, CaseIterable {
    case sky
    case hill
    case you
}
