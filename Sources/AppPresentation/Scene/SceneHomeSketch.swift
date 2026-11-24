import Foundation

/// What the scene Home draws in each of its states (UI plan lane 3, part 2, U-1 step 1; 24 November 2026; the design is the
/// prototype's `?state=`, `docs/specs/ui-mocks/product-v3/index.html`). Since this change the scene Home draws the first run, a
/// morning without a sleep record and the entitlement's pending seconds itself, where until now the classic Home did.
///
/// - **The page before the paint** (`onPaper`): when the picture paints nothing (a full sketch, `SceneParameters.paintsWash`
///   false), the scene Home is the notebook's paper in the appearance's colours (never the time of day's: D-UI-17's light is a
///   rule for painted pictures), with the pencil's road and the figure, the words in the notebook's inks.
/// - **The first run** is what the product means by it: no settled picture yet (`SceneScreenModel.hasSettledSnapshot` false),
///   whatever the verdict's line says. A notice, a setup prompt or the trial's last-day line outrank `.firstRun` on that line
///   (`SceneChrome.resolve`) and are likeliest exactly then (a person who chose "Not now" on Health meets a setup prompt); the
///   page is still the first run's. (`.firstRun` on the line always means no settled picture: `SceneChrome.firstRun` returns nil
///   once there is one.) It has the verdict ("Getting your history" with the backfill's rule, or when the first picture
///   arrives) and two quiet links, "See an example" and "What comes when"; no notes and no handle (the Notebook has nothing to show
///   yet; the header's button stays).
/// - **A settled morning**: the words, the notes and the handle as usual; on paper (no sleep record) only the notes that have
///   something to say (`SceneHomeWords.withReadingsOnly`), no placeholder for a reading that does not exist.
/// - **The entitlement pending** (at most a few seconds, and never in the purchase-free builds, which start unlocked): the picture
///   and the header only. With the last scene (`drawsLastScene`) its painting; without it (predicted locked) the paper. No words,
///   no notes, no handle, no strip: nothing that a decision a second later would take away.
///
/// Pure; tested on Linux too.
public enum SceneHomeSketch {

    public enum Notes: Sendable, Equatable {
        case none
        /// Only the notes whose value is a reading (not `.pending`).
        case withReadingsOnly
        case all
    }

    public struct Plan: Sendable, Equatable {
        /// The page is the notebook's paper (the picture paints nothing): the notebook's inks, the paper behind the picture.
        public let onPaper: Bool
        /// The verdict and the why line.
        public let showsWords: Bool
        public let notes: Notes
        public let showsHandle: Bool
        /// The foot's strip (Start focus, How do you feel?) and a session's card over it.
        public let showsStrip: Bool
        /// "What comes when", beside "See an example": the first run's way in to its page.
        public let showsWhenLink: Bool

        public init(onPaper: Bool, showsWords: Bool, notes: Notes, showsHandle: Bool, showsStrip: Bool, showsWhenLink: Bool) {
            self.onPaper = onPaper
            self.showsWords = showsWords
            self.notes = notes
            self.showsHandle = showsHandle
            self.showsStrip = showsStrip
            self.showsWhenLink = showsWhenLink
        }
    }

    /// The plan under `chrome` (only whether the entitlement is pending and draws the last scene is read from it; the pending
    /// branch comes first), `hasSettledSnapshot` (false: the first run) and `paintsWash` (the picture at this moment paints).
    public static func plan(chrome: SceneChromeState, hasSettledSnapshot: Bool, paintsWash: Bool) -> Plan {
        plan(
            isPendingEntitlement: chrome.isPendingEntitlement, drawsLastScene: chrome.drawsLastScene,
            hasSettledSnapshot: hasSettledSnapshot, paintsWash: paintsWash
        )
    }

    /// `isPendingEntitlement`, `drawsLastScene`: the chrome's; `hasSettledSnapshot`: false on the first run; `paintsWash`: the
    /// picture at this moment paints something.
    public static func plan(isPendingEntitlement: Bool, drawsLastScene: Bool, hasSettledSnapshot: Bool, paintsWash: Bool) -> Plan {
        if isPendingEntitlement {
            return Plan(
                onPaper: !(drawsLastScene && paintsWash), showsWords: false, notes: .none, showsHandle: false, showsStrip: false,
                showsWhenLink: false
            )
        }
        if !hasSettledSnapshot {
            return Plan(onPaper: !paintsWash, showsWords: true, notes: .none, showsHandle: false, showsStrip: true, showsWhenLink: true)
        }
        return Plan(
            onPaper: !paintsWash, showsWords: true, notes: paintsWash ? .all : .withReadingsOnly, showsHandle: true, showsStrip: true,
            showsWhenLink: false
        )
    }
}
