import Foundation

/// What the scene Home draws in each of its states (UI plan lane 3, part 2, U-1 step 1; 23 November 2026; the design is the
/// prototype's `?state=`, `docs/specs/ui-mocks/product-v3/index.html`). Since this change the scene Home draws the first run, a
/// morning without a sleep record and the entitlement's pending seconds itself, where until now the classic Home did.
///
/// - **The page before the paint** (`onPaper`): when the picture paints nothing (a full sketch, `SceneParameters.paintsWash`
///   false), the scene Home is the notebook's paper in the appearance's colours (never the time of day's: D-UI-17's light is a
///   rule for painted pictures), with the pencil's road and the figure, the words in the notebook's inks.
/// - **Before the first picture of one's own** (`SceneScreenModel.hasSettledSnapshot` false) a sample day stands in this page's place
///   since 25 December 2026 (D-UI-25, `SceneHomePageKind`), and it says where the person's own day is. This page is there then only
///   while a focus session runs, which has its own words and "End focus", and for the first instant of a launch, before the store has
///   been read: the words and the strip; no handle, no key row and no taps on the picture (there is nothing to read yet; the header's
///   button stays).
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
        /// The words at the top: the day's, a session's, an answer.
        public let showsWords: Bool
        /// The picture's parts answer a touch, and open their pages at the second (Energy, Recovery, You today), and the key row
        /// stands in the foot card: on a settled morning only, painted or on paper. The picture's own touches are hidden from
        /// VoiceOver, which has the key row's buttons.
        public let pictureOpensPages: Bool
        public let showsHandle: Bool
        /// The foot's strip (Start focus, How do you feel?) and a session's card over it.
        public let showsStrip: Bool

        public init(onPaper: Bool, showsWords: Bool, pictureOpensPages: Bool, showsHandle: Bool, showsStrip: Bool) {
            self.onPaper = onPaper
            self.showsWords = showsWords
            self.pictureOpensPages = pictureOpensPages
            self.showsHandle = showsHandle
            self.showsStrip = showsStrip
        }

        /// The pen's marks in the words' column take the words' ink (`SceneInk.Words.primary`) rather than the pen (24 November 2026): a
        /// sample day's rule and its link ("What do I need?"), a first focus session's "Remind me then". Words on the painting take the
        /// painting's ink, by the daylight it is lit at (D-UI-17), with the veil, checked against the washes; pen blue and the printed
        /// rule's colour follow the appearance and belong to paper: over a painted picture they would be dark on a night sky or light on
        /// a day sky. So the property reads `onPaper` alone.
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
                showsStrip: false
            )
        }
        if !hasSettledSnapshot {
            return Plan(onPaper: !paintsWash, showsWords: true, pictureOpensPages: false, showsHandle: false, showsStrip: true)
        }
        return Plan(onPaper: !paintsWash, showsWords: true, pictureOpensPages: true, showsHandle: true, showsStrip: true)
    }
}
