import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The current-energy inputs of a scene refresh (LP4 Steps A–B, `docs/plans/2026-10-22-lp4-scene-axes-design.md` §5.2), built from
/// stored records. Pure: times and the calendar come from the caller. Under the default `.morningTier` policy the composer ignores
/// them; they travel in the snapshot undrawn (`SceneSnapshot.currentEnergyInputs`), and `SceneSnapshot.spiritReading(at:)` turns
/// them into the shadow reading a check-in records.
extension SceneInputsBuilder {

    /// The candidate energy answers of the current scene day: every stored check-in with an explicit energy answer observed in
    /// `[dayStart, now]` (`dayStart = SceneHorizon.dayStart(containing: now, calendar:)`), as `CurrentEnergyReport`s. The feel
    /// answer is never a report (LP4-D1); a check-in without energy gives none. Expired ones stay in, so the reading can say
    /// "expired".
    ///
    /// The check-in's explicit `energy` field is the typed energy answer: LP2 writes the same value as the `.energy` forecast label
    /// and LP3 reads it as an `EnergyResponse`. `observedAt` = `availableAt` = the check-in's `recordedAt` (every current surface
    /// records in the app process at answer time; the event is stored at that instant). `surface` = the entry's raw value,
    /// `recordID` = the check-in id, `questionVersion` = the stored energy question's version (31 October 2026); a check-in stored
    /// before then carries none and was asked version 1, the one the band mapping covers. Input order does not matter (the policy
    /// sorts).
    public static func currentEnergyReports(checkIns: [FeelCheckIn], dayStart: Date, now: Date) -> [CurrentEnergyReport] {
        checkIns.compactMap { checkIn -> CurrentEnergyReport? in
            guard let energy = checkIn.energy, checkIn.recordedAt >= dayStart, checkIn.recordedAt <= now else { return nil }
            return CurrentEnergyReport(
                value: energy, observedAt: checkIn.recordedAt, availableAt: checkIn.recordedAt, surface: checkIn.entry.rawValue,
                questionVersion: checkIn.energyQuestion?.version ?? SceneConstants.Scene.CurrentEnergy.questionVersion,
                recordID: checkIn.id
            )
        }
    }

    /// Starts of the recorded sleep episodes (main sleep or nap) that can cut a report of the current scene day (LP4-D4): records
    /// that already ended (`end <= now`; a record exists only after its episode ends, so replays never see a future sleep) and
    /// started in `[dayStart, now]`. Sorted ascending.
    public static func knownSleepStarts(sleeps: [SleepRecord], dayStart: Date, now: Date) -> [Date] {
        sleeps.filter { $0.end <= now && $0.start >= dayStart && $0.start <= now }.map(\.start).sorted()
    }

    /// The predicted spirit timeline for a refresh (LP4-D10 as changed on 30 October 2026): the same forecast inputs, personal
    /// parameters and window (`[wakeTime, timelineEnd]`) as the sky's `WeatherForecaster.timeline`, so spirit and sky agree. Empty
    /// without forecast inputs.
    public static func predictedSpirit(
        forecast: ForecastInputs?, timelineEnd: Date?, parameters: ForecastParameters
    ) -> [SpiritTransition] {
        guard let forecast, let timelineEnd else { return [] }
        return CurrentEnergyPolicy.predictedTimeline(
            from: forecast.wakeTime, until: timelineEnd, inputs: forecast, parameters: parameters
        )
    }
}
