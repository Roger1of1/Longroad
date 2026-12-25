import Foundation

/// What the scene Home draws in each of its states (UI plan lane 3, part 2, U-1 step 1; 23 November 2026; the design is the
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
///   arrives) and two quiet links, "See an example" and "What comes when" (the links and the backfill's rule pen blue on paper,
///   in the words' ink over a painted picture: `Plan.penTakesWordsInk`); no handle and no taps on the picture (the Notebook
///   has nothing to show yet; the header's button stays).
/// - **A settled morning**, painted or on paper (no sleep record): the words, the handle, the key row, and the picture's parts (the
///   sky's piece, the hill, the person) answering a touch and opening their pages at the second (`Plan.pictureOpensPages`,
///   `SceneTouch`; D-UI-25, 25 December 2026).
/// - **The entitlement pending** (at most a few seconds, and never in the purchase-free builds, which start unlocked): the picture
///   and the header only. With the last scene (`drawsLastScene`) its painting; without it (predicted locked) the paper. No words,
///   no handle, no taps, no strip: nothing that a decision a second later would take away.
///
/// Until 1 December 2026 a settled morning also had the four notes on the picture (on paper only those holding a reading), and
/// the plan said which (`Notes`); Roger removed them from the scene Home that day (D-UI-23). Their gate is now the picture's
/// taps' alone.
///
/// Pure; tested on Linux too.
public enum SceneHomeSketch {

    public struct Plan: Sendable, Equatable {
        /// The page is the notebook's paper (the picture paints nothing): the notebook's inks, the paper behind the picture.
        public let onPaper: Bool
        /// The verdict (and on the first run its links).
        public let showsWords: Bool
        /// The picture's parts answer a touch, and open their pages at the second (Energy, Recovery, You today), and the key row
        /// stands in the foot card: on a settled morning only, painted or on paper. The picture's own touches are hidden from
        /// VoiceOver, which has the key row's buttons.
        public let pictureOpensPages: Bool
        public let showsHandle: Bool
        /// The foot's strip (Start focus, How do you feel?) and a session's card over it.
        public let showsStrip: Bool
        /// "What comes when", beside "See an example": the first run's way in to its page.
        public let showsWhenLink: Bool

        public init(
            onPaper: Bool, showsWords: Bool, pictureOpensPages: Bool, showsHandle: Bool, showsStrip: Bool, showsWhenLink: Bool
        ) {
            self.onPaper = onPaper
            self.showsWords = showsWords
            self.pictureOpensPages = pictureOpensPages
            self.showsHandle = showsHandle
            self.showsStrip = showsStrip
            self.showsWhenLink = showsWhenLink
        }

        /// The pen's marks in the words' column take the words' ink (`SceneInk.Words.primary`) rather than the pen (UI plan lane 3,
        /// a follow-up to part 2; 24 November 2026): the first run's two links ("See an example", "What comes when") and the
        /// backfill's rule under "Getting your history" (its progress in the ink, its track that ink, faint). Words on the painting
        /// take the painting's ink, by the daylight it is lit at (D-UI-17), with the veil, checked against the washes; pen blue
        /// and the printed rule's colour follow the appearance and belong to paper. So on paper (`onPaper`) these marks keep the
        /// pen's colours, and over a painted picture they are set in the words' ink: the first run can paint while it still stands
        /// (an unsettled snapshot paints its sky once this morning's main sleep is in the store; likeliest while the first day's
        /// replay runs, exactly when the rule shows), and pen blue by the appearance would then be dark on a night sky or light on
        /// a day sky.
        ///
        /// It is the rule for any pen mark the column sets over the picture, so it reads `onPaper` alone: on a settled morning
        /// there are no first-run links and no backfill's rule ("What comes when" is the first run's, "See an example" is offered
        /// only before the first settled picture, and the rule only while the first backfill runs), and the property only says
        /// which ink such a mark would take.
        public var penTakesWordsInk: Bool {
            !onPaper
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
                onPaper: !(drawsLastScene && paintsWash), showsWords: false, pictureOpensPages: false, showsHandle: false,
                showsStrip: false, showsWhenLink: false
            )
        }
        if !hasSettledSnapshot {
            return Plan(
                onPaper: !paintsWash, showsWords: true, pictureOpensPages: false, showsHandle: false, showsStrip: true,
                showsWhenLink: true
            )
        }
        return Plan(
            onPaper: !paintsWash, showsWords: true, pictureOpensPages: true, showsHandle: true, showsStrip: true, showsWhenLink: false
        )
    }
}
