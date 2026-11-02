import Foundation

/// Everything the LP6 analysis fixes (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md; Roger let the section 15
/// recommendations stand on 30 October 2026). Values the protocol states are quoted with their section. Values the protocol leaves to
/// "the analysis code hash committed before final data" are fixed here too, each marked **analysis choice**; the how-to note
/// (docs/plans/2026-10-31-lp6-trial-analysis.md) lists them. Changing any value changes `version`: a report always names the version
/// it was computed with, and the interim amendment (section 9 step 2) records the commit that holds it.
public enum TrialConstants {

    /// The analysis version, printed in every report. Bump it with any change to what a report computes.
    /// 1.1.0 (31 October 2026, review fixes): export nights read like a store's (`aw-` cycles are Apple Watch nights); a cohort
    /// participant without a matched response holds the development run open until D_dev + 28 days; development missingness counts
    /// drops and undecodable events of the development period only; B-freq trains before the stored C1 cutoff; a participant-week
    /// is the week a stored cutoff opens.
    /// 1.2.0 (1 November 2026, second review): a stored C1 cutoff is read by offline recomputation's acceptance rule (at or before
    /// the issue, within three hours of Monday 00:00 under the issue-time offset), for B-freq, B-clock and the stability weeks; the
    /// development period ends after its last local day under the smallest offset shown in it; the final report's decoding
    /// failures are those of the final-evaluation period before the as-of instant.
    public static let version = "lp6-analysis 1.2.0"

    // MARK: Endpoint and matching (section 3)

    /// h = 60 minutes; only records with this horizon are matched.
    public static let horizon: TimeInterval = 60 * 60
    /// A response takes a record issued 75 to 45 minutes before it, both ends included (target within ±15 minutes).
    public static let matchEarliest: TimeInterval = 75 * 60
    public static let matchLatest: TimeInterval = 45 * 60
    /// An answer followed by another no more than 5 minutes later is a correction and is dropped; a chain keeps its last (LP6-Q12).
    public static let correctionGap: TimeInterval = 5 * 60

    // MARK: Candidates (sections 4 and 6)

    /// The five C1 candidates in the order every record stores them (λ ∈ {0.25, 0.5, 1, 2, 4}, LP6-Q6).
    public static let candidates: [(id: String, lambda: Double)] = [
        ("C1-λ0.25", 0.25), ("C1-λ0.5", 0.5), ("C1-λ1", 1), ("C1-λ2", 2), ("C1-λ4", 4),
    ]
    /// δ = k · 0.02 for k ∈ −4…6 (section 6).
    public static let deltaStep: Double = 0.02
    public static let deltaSteps: ClosedRange<Int> = -4...6
    /// Weekly re-estimation at Monday 00:00 local (LP6-Q7). 1970-01-05, day 4 of the Unix epoch, was a Monday.
    public static let epochMondayDay = 4

    // MARK: Baselines (section 4)

    /// B-persist looks back 6 hours from the issue time.
    public static let persistenceLookBack: TimeInterval = 6 * 3_600
    /// Section 7 splits B-persist error by answer age at 3 hours (≤ 3 h vs 3–6 h).
    public static let persistenceAgeSplit: TimeInterval = 3 * 3_600
    /// B-clock slots as `FeelCheckInRules.slot`: before 12:00, 12:00–18:00, after 18:00 (local).
    public static let morningEndsHour = 12
    public static let afternoonEndsHour = 18

    // MARK: Development and final (section 9)

    /// `SHA-256(seed ‖ studyID)` first byte mod 3: 0 and 1 are development, 2 is held out (LP6-Q4).
    /// **Analysis choice:** the seed is the bytes of its hexadecimal text and the study id its UTF-8 bytes, concatenated.
    public static let allocationModulus: UInt8 = 3
    public static let developmentResidues: Set<UInt8> = [0, 1]
    /// The development period: 28 consecutive local calendar days from the local date of the first matched response (LP6-Q5).
    public static let developmentDays = 28
    /// D_dev = 8 weeks after the first enrolment (LP6-Q5), unless the plan names a date.
    public static let developmentCutoffAfterFirstEnrolment: TimeInterval = 56 * 86_400
    /// A cohort participant with no matched response by D_dev + 28 days contributes nothing to selection (section 9 step 1); until
    /// that instant has passed it stays in the cohort and holds the development run open.
    public static let cohortFirstResponseGrace: TimeInterval = 28 * 86_400
    /// The development analysis runs no later than D_dev + 56 days (section 9 step 1).
    public static let developmentAnalysisLatest: TimeInterval = 56 * 86_400

    // MARK: Metrics and uncertainty (section 7)

    /// Paired participant bootstrap: 10,000 resamples, seed 0x4C5036. Single-participant reports: moving-block bootstrap with
    /// 7-day blocks, same count and seed.
    public static let resamples = 10_000
    public static let bootstrapSeed: UInt64 = 0x4C5036
    public static let blockDays = 7
    /// **Analysis choice:** the 95 % interval is the percentile interval with the inverse empirical distribution (sorted replicate
    /// statistics, the value at index ⌈p · B⌉ − 1 for p = 0.025 and 0.975). Each bootstrap (every group, subset and participant)
    /// restarts SplitMix64 at `bootstrapSeed`; a resampled index is drawn by Lemire's multiply-and-reject method. The
    /// probabilities are in per mille so that the index is integer arithmetic.
    public static let lowerQuantilePerMille = 25
    public static let upperQuantilePerMille = 975
    /// **Analysis choice:** two participant-weighted errors closer than this are a tie (λ selection, section 6). Every error is a
    /// mean of integers over a few hundred pairs, so a real difference is far larger.
    public static let tieTolerance = 1e-12
    /// Learning-curve checkpoints at each participant's 15th, 30th, 60th and 120th matched response (section 7).
    /// **Analysis choice:** final-evaluation pairs are grouped by their rank among the participant's matched responses
    /// (1–15, 16–30, 31–60, 61–120, over 120).
    public static let learningCheckpoints = [15, 30, 60, 120]

    // MARK: Promotion and stability (sections 13 and 14)

    /// m = 0.05 bands (LP6-Q1).
    public static let margin = 0.05
    /// Condition 4: after a participant's fourth week, the weekly δ moves by at most one step in ≥ 90 % of participant-weeks.
    /// **Analysis choice:** a participant's weeks are the distinct weeks of their stored locked-λ estimates (fallback entries are
    /// not estimates) from their enrolment week on, in order: the week a stored cutoff opens under the record's issue-time offset,
    /// so two cutoffs in one week (a daylight-saving change, a flight) are one week, with its first record's estimate; the changes
    /// counted are those into the fifth week and later, each against the previous estimate.
    public static let stableWeeksAfter = 4
    public static let stableShare = 0.9
    public static let stableMaximumStep = 1
    /// Condition 4: the shadow C1 timeline has no more weather transitions per day than F0-display plus 10 %.
    /// **Analysis choice:** the timeline is the stored bands of consecutive in-block records issued on the same local day (issue-time
    /// offset), on final-evaluation days, pooled over participants: C1 transitions ≤ 1.1 × F0-display transitions.
    public static let transitionAllowance = 1.1
    /// Condition 5: the locked-λ entry falls back to F0-fixed for ≤ 5 % of issued forecasts (in-block records issued on
    /// final-evaluation days; a record without a usable locked-λ entry counts as a fallback).
    public static let maximumFallbackShare = 0.05
}
