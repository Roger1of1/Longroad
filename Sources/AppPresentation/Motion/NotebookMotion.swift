import Foundation

/// The Field Notebook's motion numbers, all in one place (docs/specs/notebook-motion.md; the lead's ruling for Roger's request
/// of 10 November 2026 to raise the app's aesthetics and animation): paint breathes, ink writes, paper settles. Three materials,
/// each with one behaviour; everything else stays still. Every value here carries its reason in one line.
///
/// Pure numbers (seconds, points, shares): the app turns them into SwiftUI animations (`App/Notebook/Motion/`), and the timing
/// demo (docs/specs/ui-mocks/motion-v1) runs the same ones in a browser. Nothing here moves the picture: its figure keeps its own
/// clock, capped at 30 frames a second (`SceneRenderingConstants.Animation.minimumFrameInterval`, a hard limit of Roger's), and
/// the notebook's motion never drives it.
public enum NotebookMotion {

    /// No single animation of the notebook runs longer than this (seconds); a sequence of them may.
    public static let longestAnimation: TimeInterval = 1

    // MARK: - Ink writes

    /// What the pen draws appears as if written, once: a chart's line from its start to its end, then its dots and its dotted
    /// projection, then the margin note with its arrow. Once written it stays (`MotionLedger`).
    public enum Ink {
        /// A chart's line: a hand rules a line across a card in about this long (decided range 0.6–0.9 s), slowing into its end.
        public static let stroke = MotionCurve.easeOut(0.7)
        /// The dotted projection after the line it continues: shorter than the line, as it is a guess added to it.
        public static let projection = MotionCurve.easeOut(0.35)
        /// End dots and their pen values: set down, not drawn, once the stroke that carries them is there.
        public static let marks = MotionCurve.easeOut(0.2)
        /// The hand's way from the end of the line to the margin before it writes the note (decided range 0.2–0.3 s).
        public static let noteGap: TimeInterval = 0.25
        /// A margin note's words, revealed left to right at a writing pace.
        public static let noteWords = MotionCurve.easeOut(0.35)
        /// The note's arrow starts while its last word is still wet, so words and arrow take about 0.5 s together.
        public static let noteArrowGap: TimeInterval = 0.2
        /// The arrow, drawn along its own direction from the note towards the point it names.
        public static let noteArrow = MotionCurve.easeOut(0.3)
        /// One pen mark of a wrist's length: an underline, a check, a brace.
        public static let mark = MotionCurve.easeOut(0.3)
        /// The second stroke of a double underline follows the first while it is still being drawn, as a hand does.
        public static let secondStrokeGap: TimeInterval = 0.18
        /// A ring around a word, swept once from where the pen sets down: longer than a straight mark, it goes all the way round.
        public static let ring = MotionCurve.easeOut(0.45)
        /// Hatching and washes are laid, not drawn: they fade in.
        public static let wash = MotionCurve.easeOut(0.3)
        /// The pen marks on a headline (ring, underline) wait for the number they mark to have settled.
        public static let headlineGap: TimeInterval = Number.settle.duration
        /// The soft edge of handwriting as it is revealed, in points: wet ink, not a mask's cut.
        public static let revealEdge: Double = 10
        /// How far a reveal reaches past the frame it covers, in points: tilted handwriting and overshooting strokes stay whole.
        public static let revealBleed: Double = 8
        /// A card's ink starts once this share of it is in view…
        public static let inViewShare: Double = 0.4
        /// …or this many points of it, for a card taller than the screen shows (points).
        public static let inViewPoints: Double = 64

        /// The beats of ink on one card, in the order a hand makes them. A chart uses the first seven, a note on its own the
        /// next two; a headline's pen marks (the ring on today's tier, the underline under the number) start when the number
        /// has settled. (The confidence tally's beat went with the tally, 20 November 2026.)
        public enum Beat: Sendable, Equatable, CaseIterable {
            case wash
            case stroke
            case marks
            case projection
            case projectionMarks
            case noteWords
            case noteArrow
            /// A margin note that follows no line (beside a number line, a drawing or a row's mark): its words at once.
            case loneWords
            /// Such a note's arrow.
            case loneArrow
            case ring
            case underline
            case secondUnderline
        }

        /// When `beat` starts after its card's ink begins, and how it runs.
        public static func beat(_ beat: Beat) -> MotionBeat {
            switch beat {
            case .wash: MotionBeat(delay: 0, curve: wash)
            case .stroke: MotionBeat(delay: 0, curve: stroke)
            case .marks: MotionBeat(delay: stroke.duration, curve: marks)
            case .projection: MotionBeat(delay: stroke.duration, curve: projection)
            case .projectionMarks: MotionBeat(delay: stroke.duration + projection.duration, curve: marks)
            case .noteWords: MotionBeat(delay: stroke.duration + noteGap, curve: noteWords)
            case .noteArrow: MotionBeat(delay: stroke.duration + noteGap + noteArrowGap, curve: noteArrow)
            case .loneWords: MotionBeat(delay: 0, curve: noteWords)
            case .loneArrow: MotionBeat(delay: noteArrowGap, curve: noteArrow)
            case .ring: MotionBeat(delay: headlineGap, curve: ring)
            case .underline: MotionBeat(delay: headlineGap, curve: mark)
            case .secondUnderline: MotionBeat(delay: headlineGap + secondStrokeGap, curve: mark)
            }
        }
    }

    // MARK: - Measured numbers settle

    /// A monospaced readout that is the hero of its card settles into place like an instrument; small numbers do not animate.
    public enum Number {
        /// It settles from 92 % of its value: enough travel to read as a needle coming to rest, not a count-up from zero.
        public static let startShare: Double = 0.92
        /// About 0.45 s with a strong ease-out: most of the way at once, then a slow last step.
        public static let settle = MotionCurve.strongEaseOut(0.45)
        /// On a data refresh the old value gives way to the new in a short cross-fade…
        public static let change = MotionCurve.easeOut(0.2)
        /// …with a slide of this many points in the direction of the change (up when it rose).
        public static let changeTravel: Double = 4
    }

    // MARK: - Paper settles

    /// Cards and sheets move like paper laid down; nothing overshoots more than paper would.
    public enum Paper {
        /// Paper coming to rest: a critically damped spring of about 0.38 s, so it slows into place and never bounces.
        public static let settle = MotionSpring(response: 0.38, dampingFraction: 1)
        /// How far a card travels as it arrives, in points: enough to see it laid down, too little to read as a slide.
        public static let travel: Double = 6
        /// Rows of one unfold arrive this far apart, in order.
        public static let rowGap: TimeInterval = 0.035
        /// Rows after this many arrive with the last of them, so a long list still unfolds within a second.
        public static let staggeredRows: Int = 8
        /// Folding is quicker than unfolding and has no order: the paper is taken away.
        public static let fold = MotionCurve.easeOut(0.2)
        /// A sheet's content rises this far as the sheet arrives, in points.
        public static let sheetRise: Double = 8
        /// Ink and numbers on a sheet wait this long after it starts to rise, so they are written on a sheet that has arrived.
        public static let sheetLead: TimeInterval = 0.3
        /// A row's number starts to settle this long after its row begins to arrive, when the row can be read.
        public static let rowReadable: TimeInterval = 0.12
        /// The verdict's words change with a slide this small, in points (the old ones leave on `fold`).
        public static let changeTravel: Double = 4
        /// A landing card comes down this far from the top edge as it appears, in points (the mock's 14).
        public static let landingTravel: Double = 14
        /// A landing card dragged this far sideways is flicked away when let go, in points…
        public static let flickDistance: Double = 96
        /// …and so is one let go fast enough to pass this share of the card's width by itself.
        public static let flickThrow: Double = 0.6
        /// A sideways drag counts as a flick only when it is this many times longer than it is tall: the page still scrolls.
        public static let flickSlope: Double = 1.5

        /// When row `index` of an unfold starts to arrive (0 for the first).
        public static func rowDelay(_ index: Int) -> TimeInterval {
            rowGap * Double(min(max(index, 0), staggeredRows - 1))
        }

        /// Whether a landing card let go after a sideways drag of `translation` points, heading for `predicted` points, on a
        /// card `width` points wide, is flicked away.
        public static func flicksAway(translation: Double, predicted: Double, width: Double) -> Bool {
            abs(translation) >= flickDistance || (width > 0 && abs(predicted) >= width * flickThrow)
        }

        /// Whether a drag of (`dx`, `dy`) points is sideways enough to move a landing card.
        public static func dragsSideways(dx: Double, dy: Double) -> Bool {
            abs(dx) > abs(dy) * flickSlope
        }
    }

    // MARK: - Stamps press

    /// The pen-outlined buttons and tappable rows press like a rubber stamp.
    public enum Stamp {
        /// A button under the finger: small enough to feel pressed, not squeezed.
        public static let pressedScale: Double = 0.97
        /// A full-width row or card moves about as far at its edges as a button does at 0.97, so it is scaled less.
        public static let rowPressedScale: Double = 0.985
        /// Touch down: the stamp is on the paper within 80 ms.
        public static let press = MotionCurve.easeOut(0.08)
        /// Release: a quick settle with no bounce.
        public static let release = MotionSpring(response: 0.25, dampingFraction: 1)
        /// The ink a shade deeper while a button is pressed: this far towards black on the day's paper, towards white on the
        /// night's, so the press reads as more ink on both and never as less contrast.
        public static let pressedShade: Double = 0.05
    }

    // MARK: - The opening

    /// The app's one orchestrated moment, on a cold launch only: Home opens on the bare pad, the picture blooms in like a wash
    /// laid on paper, then the verdict card, the summary line and the two actions settle in, in that order.
    public enum Opening {
        /// The picture's bloom: opacity 0 to 1 over about 0.7 s, easing out, as a wash soaks into paper.
        public static let bloom = MotionCurve.easeOut(0.7)
        /// The picture grows from this scale as it blooms: a wash spreads a little as it is laid.
        public static let bloomScale: Double = 0.985
        /// The verdict card follows the start of the bloom by this much: the page is read picture first.
        public static let cardLead: TimeInterval = 0.25
        /// The parts after the picture arrive this far apart (the rows' gap).
        public static let partGap: TimeInterval = Paper.rowGap
        /// The opening waits at most this long for Home's first data before it starts, so a slow store never holds the page.
        public static let longestWait: TimeInterval = 0.35
        /// From its start to the last part at rest, the opening stays under this (seconds).
        public static let budget: TimeInterval = 1.3

        /// The opening's parts, in the order they arrive.
        public enum Part: Int, Sendable, CaseIterable {
            case picture
            case verdict
            case summary
            case firstAction
            case secondAction
            /// The scene Home's own part (product v3), after the classic Home's: its actions strip, with the Notebook's handle, in its
            /// place after the classic Home's last (the scene Home has no `summary`: the why line that stood there is gone since
            /// 28 November 2026, the first run's two links since 25 December 2026). The classic Home never plays it. Until 1 December 2026 the scene Home's four notes
            /// arrived 35 ms apart before it; Roger removed them from the scene Home that day (D-UI-23).
            case sceneStrip
        }

        /// When `part` starts after the opening does.
        public static func lead(_ part: Part) -> TimeInterval {
            part == .picture ? 0 : cardLead + partGap * Double(part.rawValue - 1)
        }

        /// How long the opening takes, from its start to its last part at rest.
        public static var length: TimeInterval {
            max(bloom.duration, lead(.secondAction) + Paper.settle.settlingTime())
        }

        /// The same for the scene Home, whose last part is its actions strip, one gap after the classic Home's last.
        public static var sceneLength: TimeInterval {
            max(bloom.duration, lead(.sceneStrip) + Paper.settle.settlingTime())
        }
    }

    // MARK: - The Notebook pulled up by hand

    /// The scene Home's Notebook comes up under the finger (26 November 2026; Roger on his phone: a swipe up on the handle at the
    /// foot of Home pulled nothing, only a tap opened the Notebook). A grabber promises that the thing it holds moves with the
    /// finger, so a drag up that starts on the handle, on the picture or on the strip lifts the Notebook's paper from the screen's
    /// bottom edge exactly as far as the finger has gone up. Let go once it stands `openDistance` high, or thrown that far, the
    /// Notebook opens: the paper goes on rising to where the sheet stands while the system's sheet comes up under it. Let go short
    /// of that, it settles back down. A tap on the handle still opens the Notebook; VoiceOver's way in is the header's button.
    public enum Pull {
        /// A finger that moves less than this (points) taps; a drag starts beyond it.
        public static let startDistance: Double = 8
        /// The paper is let go to open once it stands this high (points over the bottom edge), by the finger's travel or by its
        /// throw: about the actions strip's height (78 pt over the safe area, 106 pt over the edge of a 402 x 874 pt screen), so
        /// the Notebook opens once its paper has come up over the strip. The landing card's flick asks the same distance.
        public static let openDistance: Double = Paper.flickDistance
        /// The paper's way from where it was let go to the sheet's place: critically damped, about as long as the system's sheet
        /// takes to rise, so the paper's edge leads the sheet and they meet at rest.
        public static let handOff = MotionSpring(response: 0.42, dampingFraction: 1)
        /// How long the paper stays after it is let go to open (seconds): past the hand-off's rest (`handOff.settlingTime()`, about
        /// 0.62 s) and the sheet's rise, when the sheet covers it; then it is taken away unseen.
        public static let paperStays: TimeInterval = 0.75

        /// Whether a drag of (`dx`, `dy`) points (y grows downwards) pulls the Notebook: upwards, and at least as far up as it goes
        /// sideways. A mostly sideways drag is left to the landing card's flick (`Paper.dragsSideways`), a downward one to nothing.
        public static func pulls(dx: Double, dy: Double) -> Bool {
            guard dx.isFinite, dy.isFinite else { return false }
            return -dy > 0 && -dy >= abs(dx)
        }

        /// How high the paper stands (points over the bottom edge) after a drag of `dy` points (y down), where the sheet's top
        /// stands `highest` points over the edge: as far as the finger has gone up, never under the edge and never past the
        /// sheet's place.
        public static func lift(dy: Double, highest: Double) -> Double {
            guard dy.isFinite, highest.isFinite, highest > 0 else { return 0 }
            return min(max(-dy, 0), highest)
        }

        /// Whether a pull let go after `dy` points, its predicted end `predictedDY` (the drag's own projection of where the
        /// finger's speed would carry it; y down), opens the Notebook: the throw counts as travel, so a short quick flick opens it
        /// and a pull drawn back down before it is let go does not.
        public static func opens(dy: Double, predictedDY: Double) -> Bool {
            guard dy.isFinite, predictedDY.isFinite else { return false }
            return -dy > 0 && -predictedDY >= openDistance
        }
    }

    // MARK: - Home answers a touch

    /// The scene Home under a touch (D-UI-25, 24 December 2026): the words change first and quickly, and nothing slides, folds or
    /// overshoots. What the picture does with it, and how long that takes, is the picture's own (SceneRendering, `SceneHighlight`).
    public enum Answer {
        /// The headline gives way to other words: a plain fade, short enough to read as at once. The paper fold (`Paper.fold`,
        /// 0.2 s and a slide) reads as slow under a finger.
        public static let words = MotionCurve.easeOut(0.12)
        /// How long an answer stands before the day's sentence comes back by itself, in seconds (`SceneTouch.hold`: not for whoever
        /// listens to the page or reads it very large).
        public static let hold: TimeInterval = 8
    }

    /// The scene Home on a sample day (D-UI-25): another day is chosen, and the same page shows it.
    public enum Sample {
        /// The new day's picture dissolves in over the old one, in place.
        public static let dissolve = MotionCurve.easeOut(0.35)
        /// The same with Reduce Motion: a plain fade.
        public static let reducedDissolve = MotionCurve.easeOut(0.2)
        /// The person's own first picture takes the sample's place: their page fades in over it, slowly enough to be seen happening.
        public static let ownDay = MotionCurve.easeOut(0.6)
        /// The same with Reduce Motion, and every other change between the two pages (a focus session, which has the person's own; the
        /// store's first answer at a launch).
        public static let pageChange = MotionCurve.easeOut(0.2)
    }

    // MARK: - Reduce Motion

    /// With Reduce Motion every movement becomes a plain fade or nothing: ink is there complete, numbers show their value.
    public enum Reduced {
        /// The fade that stands in for a movement.
        public static let fade = MotionCurve.easeOut(0.15)
    }
}
