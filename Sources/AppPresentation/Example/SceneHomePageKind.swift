import Foundation

/// Which page stands on the scene Home (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2): the person's own, the sample day in
/// its place, or the locked page. Pure; `SceneScreenContent` draws what it says.
///
/// The sample takes the place of the blank page: it stands until the person's own first settled picture (one of a day long over is not that
/// yet, `AppCore.FirstDayPicture`), and for whoever is looking around also beside one. The one exception is a focus session, which belongs
/// to the person and needs its own entry and its own "End focus".
public enum SceneHomePageKind: Sendable, Equatable {
    case own
    case sample
    case locked

    /// - `isLookingAround`: "Look around first" (`HealthChoice.deferred`). Then the sample stands at once, before the store has been read,
    ///   and also while the entitlement is locked or not yet known: looking costs nothing, and there is nothing of one's own to lock. A
    ///   picture may exist already, from a first run that ended between "Use my data" and Home: whoever says "Look around first" at the
    ///   next one gets the sample they asked for.
    /// - `isKnown`: the store has been asked for the picture once, and the entitlement is known. Before that nobody can say whether there
    ///   is one to show, so the own page stands, which shows nothing yet: a person with pictures never sees the sample flash by.
    /// - `comesFromSample`: the sample has been on screen in this run. A first run that has just ended with "Use my data" cannot have a
    ///   picture, so the sample goes on where it was, without an empty page between Apple's sheet and Home.
    /// - `hasPicture`: a settled picture of the person's own exists.
    public static func resolve(
        isLookingAround: Bool, isLocked: Bool, isKnown: Bool, comesFromSample: Bool, hasPicture: Bool, isInSession: Bool
    ) -> SceneHomePageKind {
        if isInSession { return isLocked ? .locked : .own }
        if isLookingAround { return .sample }
        if isLocked { return .locked }
        if hasPicture { return .own }
        return isKnown || comesFromSample ? .sample : .own
    }

    /// How one page gives way to another (`NotebookMotion.Sample`).
    public enum Change: Sendable, Equatable {
        /// The person's own first picture comes out of the sample: the one change that is there to be seen.
        case reveal
        /// The sample comes or goes otherwise (a focus session; the store's first answer at a launch): a quick fade.
        case fade
        /// Between the own page and the locked one: at once, as ever.
        case cut
    }

    /// How this page, on screen now, gives way to `next`; nil: not now. The person's own first picture waits for an open sheet to close
    /// (`isCovered`): it is not to be missed behind one, and a sheet over the sample stands on the sample's page.
    public func change(to next: SceneHomePageKind, hasPicture: Bool, isCovered: Bool) -> Change? {
        guard next != self else { return nil }
        guard self == .sample || next == .sample else { return .cut }
        guard self == .sample, hasPicture else { return .fade }
        return isCovered ? nil : .reveal
    }
}
