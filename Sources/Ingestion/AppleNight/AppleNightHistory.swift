import Foundation
import ModelEngine
import VitalsCore

/// What a read of the Apple Watch's nights says about the person's history, before anything is stored (UI plan lane 3, 21
/// November 2026): the onboarding's last page and Home's first-run page say from it whether the first picture can come today, and
/// whether its slope will follow the person's own normal (`AppPresentation.FirstPictureOutlook`). Read only: the composition
/// root's probe reads the backfill's window from HealthKit and counts here; nothing is written.
public struct NightHistorySummary: Sendable, Equatable {
    /// Every night the read returned (scored or not).
    public let nightsFound: Int
    /// The scored nights the engine's cold-start gate counts on the latest night's day (`AppleNightHistory`, "The gate").
    public let scoredNightsBeforeLatest: Int
    /// Whether the latest night itself is scored (a sleep RHR, synced after waking).
    public let latestNightScored: Bool
    /// When the latest night's main sleep ended; nil without nights.
    public let latestNightEnd: Date?
    /// Every condition of a drawn band on the latest night's day that the nights alone can show holds (`AppleNightHistory`, "The
    /// band"). False is certain to under-promise; true is an upper bound (labels the nights do not hold can still take it away).
    public let bandExpectedOnLatestDay: Bool

    public init(
        nightsFound: Int, scoredNightsBeforeLatest: Int, latestNightScored: Bool, latestNightEnd: Date?, bandExpectedOnLatestDay: Bool
    ) {
        self.nightsFound = nightsFound
        self.scoredNightsBeforeLatest = scoredNightsBeforeLatest
        self.latestNightScored = latestNightScored
        self.latestNightEnd = latestNightEnd
        self.bandExpectedOnLatestDay = bandExpectedOnLatestDay
    }

    /// No night found (no Apple Watch, access refused, or a WHOOP night source, whose history this does not read).
    public static let empty = NightHistorySummary(
        nightsFound: 0, scoredNightsBeforeLatest: 0, latestNightScored: false, latestNightEnd: nil, bandExpectedOnLatestDay: false
    )
}

/// The count behind `NightHistorySummary`. The nights go through the engine's own assembly (`AppleNightAssembler`: the
/// recoveries' score state, the calibrating nights, the watch changes), and the engine's rules are applied to the result where
/// the nights alone hold what they need. The rows are calendar days from the first night (`FeatureRowBuilder` fills unworn days
/// with placeholders, R-P7-I2); the latest night's day is the settlement's day `t`.
///
/// - **The gate** (`ColdStartGate.activeLayers`, `EngineRunner` step 1): the gate feature's (`sleepRHR`) scored nights before `t`,
///   back to 0 after more than `EngineParameters.ColdStart.coldStartResetMissingDays` days in a row without one
///   (`ColdStartGate.resetKind`). Scored is the recovery's `hasScore` (`FeatureRow.isScored`), which for an Apple night always has
///   a sleep RHR, so every scored night is an observation of the gate feature.
/// - **The band** (`SWCBand.step`): the gate open; `t` at least `SWC.establishmentWindowCycles`; at least
///   `SWC.baselineMinimumValidNights` valid nights in `[t − 28, t)`; at least `SWC.earlyRollingMinimumValidNights` (before
///   `SWC.earlyPhaseCycles`) or `SWC.rollingMinimumValidNights` valid nights in `[t − 6, t]`; and the latest night scored (the tier
///   of an unscored day is nil, `StatusItem.tier`). Valid is scored, not calibrating (`FeatureRow.isDetectorEligible`) and with
///   the slope's HRV (ln rMSSD, or ln SDNN on a watch that never writes rMSSD: `AppleNightAssembler` fills `hrvSDNN` only then),
///   and not before the latest watch change in the window (`HardwareChangeFloor`; the band starts again after one).
///
/// Not applied, because the nights do not hold them: the labels that take a night out of the band or the gate
/// (`SWC.excludedLabels`: travel, altitude, an exogenous or transient-immune relabel by the acute detector, a "feeling unwell"
/// tag). They can only remove nights, so `bandExpectedOnLatestDay` is an upper bound, and `scoredNightsBeforeLatest` too.
public enum AppleNightHistory {

    /// The scored nights the gate needs before a day for the band (`EngineParameters.SWC.establishmentWindowCycles`, 28).
    public static let gateThreshold = EngineParameters.SWC.establishmentWindowCycles

    public static func summary(of nights: [AppleNightRecord]) -> NightHistorySummary {
        let assembled = AppleNightAssembler.assemble(nights)
        let anchorDays = Dictionary(nights.map { ($0.cycleID, $0.main.anchorDay) }, uniquingKeysWith: { first, _ in first })
        let days: [(day: Int, cycleID: CycleID)] = assembled.cycles.compactMap { cycle in
            anchorDays[cycle.cycleID].flatMap(dayNumber).map { (day: $0, cycleID: cycle.cycleID) }
        }
        guard let first = days.first, let latest = days.last else { return .empty }
        let scored: (CycleID) -> Bool = { assembled.recoveries[$0]?.scoreState.hasScore ?? false }

        // The gate.
        var gate = 0
        var lastScoredDay: Int?
        for entry in days.dropLast() where scored(entry.cycleID) {
            if let previous = lastScoredDay, entry.day - previous - 1 > EngineParameters.ColdStart.coldStartResetMissingDays { gate = 0 }
            gate += 1
            lastScoredDay = entry.day
        }
        if let previous = lastScoredDay, latest.day - previous - 1 > EngineParameters.ColdStart.coldStartResetMissingDays { gate = 0 }

        // The band.
        let t = latest.day - first.day
        let latestScored = scored(latest.cycleID)
        let changeDays = assembled.deviceChanges.compactMap { change in
            nights.first { $0.main.start == change }.flatMap { dayNumber($0.main.anchorDay) }
        }
        let floor = (changeDays.filter { $0 <= latest.day }.max() ?? first.day) - first.day
        var valid = Set<Int>()
        for entry in days {
            guard let recovery = assembled.recoveries[entry.cycleID], recovery.scoreState.hasScore, !recovery.userCalibrating,
                  (recovery.hrvRMSSD ?? 0) > 0 || (recovery.hrvSDNN ?? 0) > 0 else { continue }
            let index = entry.day - first.day
            if index >= floor { valid.insert(index) }
        }
        let established = valid.filter { (t - EngineParameters.SWC.establishmentWindowCycles)..<t ~= $0 }.count
        let rolling = valid.filter { (t - (EngineParameters.SWC.rollingWindowCycles - 1))...t ~= $0 }.count
        let rollingNeeded = t < EngineParameters.SWC.earlyPhaseCycles
            ? EngineParameters.SWC.earlyRollingMinimumValidNights
            : EngineParameters.SWC.rollingMinimumValidNights
        let band = latestScored
            && gate >= EngineParameters.SWC.establishmentWindowCycles
            && t >= EngineParameters.SWC.establishmentWindowCycles
            && established >= EngineParameters.SWC.baselineMinimumValidNights
            && rolling >= rollingNeeded

        return NightHistorySummary(
            nightsFound: days.count,
            scoredNightsBeforeLatest: gate,
            latestNightScored: latestScored,
            latestNightEnd: assembled.sleeps.first { $0.sleepID == AppleNightAssembler.mainSleepID(latest.cycleID) }?.end,
            bandExpectedOnLatestDay: band
        )
    }

    /// An anchor day (`yyyy-MM-dd`) as a day number (days since 1970-01-01, proleptic Gregorian); nil when it does not parse.
    /// Howard Hinnant's days-from-civil: exact for every Gregorian date, no calendar object or time zone involved.
    static func dayNumber(_ anchorDay: String) -> Int? {
        let parts = anchorDay.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let year = parts[0] - (parts[1] <= 2 ? 1 : 0)
        let month = parts[1]
        let era = (year >= 0 ? year : year - 399) / 400
        let yearOfEra = year - era * 400
        let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + parts[2] - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }
}
