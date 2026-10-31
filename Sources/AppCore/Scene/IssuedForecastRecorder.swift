import Foundation
import os
import SceneEngine
import Storage
import VitalsCore

/// Saves issued energy forecasts before their outcome (LP3; preregistration docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md).
///
/// `SceneService` calls `record` after every successful scene-snapshot write with the forecast that snapshot issues
/// (`IssuedForecast.issue`). At most one append-only `issuedForecast` event per 30-minute issue slot within a cycle: the check for
/// an event already recorded in the slot and the append happen in one store call (`VitalsStore.appendEvent(…decide:)`), so
/// concurrent refreshes cannot both write. Later snapshot writes in the same slot and cycle (after imports, recalibration,
/// anything) add nothing and change nothing.
///
/// The check reads only this cycle's events (`sameCycleOnly`), comparing record times (= issue times) with the slot bounds, so it
/// never decodes payloads. A slot that straddles a new settlement's cycle can get a second record; the evaluator keeps the earliest
/// per slot (`IssuedForecastEvaluator.uniqueIssues`). The data-erasure write fence is asked inside the same store call.
/// Failures are logged only: the record must never block the snapshot or the widget.
///
/// LP6 (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 6 and 10): before the append, the record gets its shadow
/// block, the five C1 entries (`PersonalOffsetShadow`). That costs a read of the person's answers, so a cheap look at the slot comes
/// first: when this cycle already holds the slot the block is not computed. The append still runs unchanged either way, so the
/// atomic check and the erasure fence decide exactly as before (a record vanishes from a slot only through a data deletion, which
/// the fence refuses). The shadow block is written here and read only by lr-inspect and the trial's analysis.
public struct IssuedForecastRecorder: Sendable {
    private let store: VitalsStore
    /// LP6: computes the shadow block (one per recorder, so its weekly cache lives as long as the scene service).
    private let shadow: PersonalOffsetShadow
    private static let logger = Logger(subsystem: "com.longroad.app", category: "forecast")

    public init(store: VitalsStore) {
        self.store = store
        self.shadow = PersonalOffsetShadow(store: store)
    }

    /// Appends `forecast` on `cycleID` unless this cycle already has an issued forecast in the same slot or `admit()` refuses.
    /// A forecast without a shadow block gets one first (nil when it has no stored inputs). Returns whether it wrote.
    @discardableResult
    public func record(_ forecast: IssuedForecast, cycleID: String, admit: @escaping @Sendable () -> Bool) async -> Bool {
        let slotStart = IssuedForecast.slotStart(forecast.issueSlot)
        let slotEnd = IssuedForecast.slotStart(forecast.issueSlot + 1)
        var complete = forecast
        if forecast.shadowForecasts == nil {
            let taken: Bool = await slotIsTaken(cycleID: cycleID, slotStart: slotStart, slotEnd: slotEnd)
            if !taken {
                let entries: [IssuedForecast.ShadowForecast]? = await shadow.shadowForecasts(for: forecast)
                complete = forecast.withShadowForecasts(entries)
            }
        }
        let detail: Data
        do {
            detail = try CanonicalJSON.encode(complete)
        } catch {
            Self.logger.error("Issued forecast could not be encoded: \(String(describing: error), privacy: .public)")
            return false
        }
        do {
            let written = try await store.appendEvent(
                cycleID: cycleID, kind: IssuedForecast.eventKind, at: complete.issuedAt, sameCycleOnly: true
            ) { existing in
                let times: [Date] = existing.map(\.recordedAt)
                return Self.shouldAppend(existingTimes: times, slotStart: slotStart, slotEnd: slotEnd, admitted: admit()) ? detail : nil
            }
            return written != nil
        } catch {
            Self.logger.error("Issued forecast event write failed: \(String(describing: error), privacy: .public)")
            return false
        }
    }

    /// Append only when the fence admits and no existing record time falls in [slotStart, slotEnd).
    static func shouldAppend(existingTimes: [Date], slotStart: Date, slotEnd: Date, admitted: Bool) -> Bool {
        guard admitted else { return false }
        return !existingTimes.contains { $0 >= slotStart && $0 < slotEnd }
    }

    /// The non-atomic look before the shadow block is computed: does this cycle already hold a record in [slotStart, slotEnd)?
    /// A read that fails answers no (the block is computed, and the atomic check decides as always).
    private func slotIsTaken(cycleID: String, slotStart: Date, slotEnd: Date) async -> Bool {
        do {
            let events: [EventLogSnapshot] = try await store.events(kind: IssuedForecast.eventKind, from: slotStart, to: slotEnd)
            return events.contains { $0.cycleID == cycleID }
        } catch {
            return false
        }
    }
}
