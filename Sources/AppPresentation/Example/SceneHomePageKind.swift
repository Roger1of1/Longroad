import Foundation

/// Which page stands on the scene Home (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2): the person's own, the sample day in
/// its place, or the locked page. Pure; `SceneScreenContent` draws what it says.
///
/// The sample takes the place of the blank page: it stands until the person's own first settled picture. The one exception is a focus
/// session, which belongs to the person and needs its own entry and its own "End focus".
public enum SceneHomePageKind: Sendable, Equatable {
    case own
    case sample
    case locked

    /// - `isLookingAround`: "Look around first" (`HealthChoice.deferred`). Then the sample stands at once, before the store has been read,
    ///   and also while the entitlement is locked or not yet known: looking costs nothing, and there is nothing of one's own to lock.
    /// - `hasReadPicture`: the store has been asked for the picture once. Before that nobody knows whether there is one, so the own page
    ///   stands, which shows nothing yet: a person with pictures never sees the sample flash by.
    /// - `hasPicture`: a settled picture of the person's own exists.
    public static func resolve(
        isLookingAround: Bool, isLocked: Bool, hasReadPicture: Bool, hasPicture: Bool, isInSession: Bool
    ) -> SceneHomePageKind {
        if hasPicture || isInSession { return isLocked ? .locked : .own }
        if isLookingAround { return .sample }
        if isLocked { return .locked }
        return hasReadPicture ? .sample : .own
    }
}
