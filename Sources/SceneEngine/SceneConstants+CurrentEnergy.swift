import Foundation

extension SceneConstants.Scene {

    // MARK: - Scene-day horizon (LP4 design §4.3 rule 4, §5.1)

    /// The scene day ends at the first local 04:00 strictly after a moment (`SceneHorizon.after`). Moved here from
    /// `WidgetCoreConstants.horizonHour` (now an alias) so the app and the widget cannot drift: a spirit report never crosses into the
    /// next scene day, and the widget's snapshot validity ends at the same instant.
    public static let horizonHour: Int = 4

    // MARK: - Current energy: the spirit source (LP4 design §4, decisions LP4-D1…D5, D10, D15; 30 October 2026)

    /// Validity, correction and prediction rules of `CurrentEnergyPolicy`. All provisional starting values (confidence low); the
    /// Step B freshness check (`CurrentEnergyFreshness`) is the evidence Roger revisits LP4-D2 and LP4-D3 with before Step C.
    public enum CurrentEnergy {
        /// LP4-D2: a report holds for 3 hours from `observedAt` (provisional). The sky's "next one to three hours" is a forecast
        /// horizon, not evidence for how long a self-report stays true; a late arrival never extends it.
        public static let validity: TimeInterval = 3 * 3_600
        /// LP4-D15: a report followed by a newer one at most 5 minutes later is a correction and is never shown again.
        public static let correctionWindow: TimeInterval = 5 * 60
        /// The versions of the energy question that the LP4-D5 band mapping covers ("And your energy?", the optional five boxes of the
        /// check-in, from the least energy to the most). Version 2 (25 December 2026, D-UI-25) gives the same five boxes plainer words,
        /// "Very low" to "Very high", and the same mapping: 1 is drained, 2 low, 3 steady, 4 and 5 high. Check-ins store the version
        /// they were asked since 31 October 2026 (Insights `InsightsConstants.CheckIn.energyQuestion`); AppCore reads older ones as
        /// the first. A future version is covered only once it is added here.
        public static let questionVersions: ClosedRange<Int> = 1...2

        /// LP4-D10 (Roger, 30 October 2026): without a valid answer, spirit is predicted from the two-process forecast R(t) with the
        /// person's parameters, on the sky's grid and with the sky's θ and hysteresis h, so spirit and sky agree:
        ///
        /// | Band | Rule (R on the 5-minute grid from the wake time; state carried like the sky's rain) |
        /// |---|---|
        /// | low or drained ("trough") | enters at R ≥ θ + h, leaves only when R < θ − h — exactly the sky's rain rule, so the trough holds exactly when the sky rains |
        /// | drained | inside the trough, enters at R ≥ θ_d + h, leaves when R < θ_d − h, θ_d = θ + `drainedThetaOffset` |
        /// | high | outside the trough and R < θ − h (the sky's clear threshold applied to now; clear sky implies high spirit) |
        /// | steady | outside the trough otherwise (the hysteresis band) |
        ///
        /// Ruling (30 October 2026, LP4 lane; the design gave only "the same θ/hysteresis family"): θ_d = θ + 0.08 = θ + 4h, a second
        /// rain line one trough-width (from θ − h to θ + h is 2h; θ + h to θ_d − h is another 2h) deeper, with the same hysteresis.
        /// With the initial parameters (θ 0.33, h 0.02) it enters at 0.43: an 8 h night reaches it about 21:15 (habitual bedtime 23:00),
        /// a 5 h night about 20:30, a 3 h night by 08:00 and the whole day; a 5 h night's afternoon peak (R ≈ 0.41) stays low.
        /// Confidence low; never calibrated (θ is, so θ_d follows the person's θ).
        public static let drainedThetaOffset: Double = 0.08

        /// Strain days (Step C, 10 November 2026; plan `docs/plans/2026-11-10-picture-combinations-plan.md` §5 row R3, agreed in
        /// principle by Roger): on an acute yellow or red day (`SettlementFacts.isAcuteStrain`) the figure's spirit still follows
        /// current energy, reported or predicted, but is drawn never above this band — the middle one, steady (LP6's three bands:
        /// 1–2 / 3 / 4–5). The slope stays steep (strain is what the slope means that day). A bouncing figure on a strain night has
        /// no honest story; a figure with the energy of an ordinary day does. A display rule applied to the policy's reading
        /// (`SpiritReading.capped(at:)`, `CurrentEnergyInputs.drawnReading(at:)`), not part of the policy: `rulesVersion` and the
        /// shadow reading the check-ins record are unchanged by it.
        public static let strainCeiling: SpiritBand = .steady

        /// The version of the rules above and in `CurrentEnergyPolicy` (validity, corrections, the sleep and horizon cuts, the LP4-D5
        /// band mapping, the predicted band rule and `CurrentEnergyPolicy.fallback`). Recorded with every check-in's shadow reading
        /// (31 October 2026, `CheckInExposure.ShadowSpirit.rulesVersion`) so that readings made under different rules are never
        /// pooled; while the policy only runs in shadow a change to it moves no SceneEngine version, so this number is the record.
        /// Bump it with any change to those rules; switching the policy on (Step C) alone does not change them, and neither does the
        /// strain-day ceiling (`strainCeiling`, a display rule applied after the policy).
        ///
        /// 2 (25 December 2026): the mapping covers the second version of the energy question. No answer to the first reads otherwise.
        public static let rulesVersion: Int = 2
    }
}
