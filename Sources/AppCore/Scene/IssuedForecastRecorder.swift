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
public struct IssuedForecastRecorder: Sendable {
    private let store: VitalsStore
    private static let logger = Logger(subsystem: "com.longroad.app", category: "forecast")

    public init(store: VitalsStore) {
        self.store = store
    }

    /// Appends `forecast` on `cycleID` unless this cycle already has an issued forecast in the same slot or `admit()` refuses.
    /// Returns whether it wrote.
    @discardableResult
    public func record(_ forecast: IssuedForecast, cycleID: String, admit: @escaping @Sendable () -> Bool) async -> Bool {
        let detail: Data
        do {
            detail = try CanonicalJSON.encode(forecast)
        } catch {
            Self.logger.error("Issued forecast could not be encoded: \(String(describing: error), privacy: .public)")
            return false
        }
        let slotStart = IssuedForecast.slotStart(forecast.issueSlot)
        let slotEnd = IssuedForecast.slotStart(forecast.issueSlot + 1)
        do {
            let written = try await store.appendEvent(
                cycleID: cycleID, kind: IssuedForecast.eventKind, at: forecast.issuedAt, sameCycleOnly: true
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
}
