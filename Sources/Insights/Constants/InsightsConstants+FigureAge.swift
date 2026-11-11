import Foundation

extension InsightsConstants {
    /// The figure's daily age (`DailyFigureAge`): the design note `docs/plans/2026-11-10-figure-daily-age-design.md`, rule A,
    /// adopted by Roger on 10 November 2026 ("可以" to every recommendation of its section 11; docs/progress.md, "Takeover audit and
    /// fixes"). Every value is a product judgement of the note (confidence low), simulated in the replay lab (section 43 of the
    /// Linux preview, `docs/replay-previews-linux.md`) and to be rechecked on Roger's own store (lr-inspect section 17) before any
    /// UI. Changing one is a new `DailyFigureAge.version`.
    public enum FigureAge {
        // MARK: The score (note §4)

        /// The parts' weights in the composite, renormalized over the parts present: last night's heart, last night's sleep,
        /// yesterday's steps. Night is the strongest daily signal of the body's state (it moves first after a drinking night, a
        /// short night or the start of an illness); movement is the smallest because steps alone say little about the body and a
        /// rest day after a hard week is not neglect (note §4).
        public static let nightWeight = 0.45
        public static let sleepWeight = 0.35
        public static let movementWeight = 0.20
        /// Inside the night part: ln RMSSD up is good, sleeping heart rate up is bad, breathing counts only above usual (note §4;
        /// the lagged robust baseline's z, spec §7.1, nights t−21…t−7).
        public static let nightHRVWeight = 0.4
        public static let nightRHRWeight = 0.4
        public static let nightBreathingWeight = 0.2
        /// Inside the sleep part: duration and a later bedtime (the DLM innovations of total sleep time and sleep onset, spec §5.1,
        /// which know the person's own workday and weekend pattern). An earlier bedtime never counts (note §4).
        public static let sleepDurationWeight = 0.6
        public static let sleepBedtimeWeight = 0.4
        /// Every z the score reads is clipped to ±3 first (the engine already clips its innovations at ±3).
        public static let zClip = 3.0
        /// Longer sleep than usual counts up to +1.5 SD (oversleeping is not rewarded without limit), shorter down to −2.5.
        public static let sleepDurationClip = -2.5...1.5
        /// A later bedtime counts up to 2.5 SD.
        public static let bedtimeClip = 0.0...2.5
        /// Yesterday's steps against the person's usual for that kind of day, clipped like the sleep duration.
        public static let movementClip = -2.5...1.5
        /// On a TRAINING night (spec §5.2: the day's load at the person's 90th percentile) a negative night part counts half: a hard
        /// session is not neglect (note §4).
        public static let trainingNightFactor = 0.5

        // MARK: The level (note §5)

        /// Percentile cut points of today's score among the person's own scored days: below `oldBelowShare` old, at or above
        /// `childFromShare` child, the middle half in between (so everyone has about a quarter child's and a quarter old days,
        /// whatever their real age: rule A, Roger, 10 November 2026).
        public static let oldBelowShare = 0.25
        public static let childFromShare = 0.75
        /// The history: the scored days without an override among the previous 56 calendar days, at least 21 of them (note §5).
        public static let historyDays = 56
        public static let minimumHistory = 21
        /// Before 21 such days a fixed cut on the score stands in. Asymmetric because the score leans negative (breathing and
        /// bedtime count only one way, sleep and steps are capped higher up); about the pooled quartiles of the lab's steady period,
        /// so synthetic and to be rechecked on real data (note §5).
        public static let fallbackChildFrom = 0.25
        public static let fallbackOldAtMost = -0.50
        /// The cycle adjustment (note §4) needs at least this many luteal and other scored days with a night part in the history.
        public static let cycleMinimumDays = 7

        // MARK: The overrides (note §5; Roger's answer to question 3)

        /// A confirmed red night in the last this many nights, today included (the report's "likely" period), or an acute yellow
        /// night, makes the day old: an exception to spec §7.4 / §10.6 for the figure's age only (Roger, 10 November 2026).
        public static let redWindowNights = 7

        // MARK: Lab only: the picture-combinations preregistration (draft; `Parameters.heartReferenceWeight`)

        /// The recent reference of part B: the previous this many calendar days, and the reference nights a z needs among them.
        /// Production reads neither (its weight is 0). Not part of rule A; a value here is a new version only once a variant is
        /// adopted.
        public static let recentReferenceNights = 7
        public static let recentReferenceMinimum = 4
    }
}
