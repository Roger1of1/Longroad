import Foundation
import Insights
import os
import SceneEngine
import Storage
import VitalsCore

/// LP6 candidate C1 in shadow (docs/plans/2026-10-22-lp6-calibration-trial-protocol.md sections 6 and 10): the five `C1-λ…`
/// entries an issued forecast carries. It reads the person's explicit energy answers (`feelCheckIn` events with an energy answer)
/// and the issued records stored 45 to 75 minutes before each, and hands them to `PersonalOffsetCalibration`, which estimates one
/// offset per λ for the week and predicts the band at the target. The entries go only into the issued record
/// (`IssuedForecastRecorder`); nothing that draws or notifies reads them.
///
/// **Same result as a recomputation.** The week's estimate is a pure function of the stored answers before the week's cutoff and
/// the stored records, so `PersonalOffsetCalibration.recomputedShadowForecasts` on an export gives the stored entries bit for bit.
/// It is kept in memory for the cutoff, the reference and the exact training answers it was computed from: a later issue in the
/// same week recomputes nothing unless one of those answers changed (an import, a deletion); a new process recomputes it once.
/// Answers carry their check-in time as availability: check-ins are stored when answered. An answer imported from a backup after
/// the cutoff it predates is therefore treated as available before it (protocol section 6 assumes answers arrive when given).
///
/// **Failures** never block the record: a store read that fails gives the fallback entries (δ = 0, the F0-fixed band,
/// `trainingDataUnavailable`), and only a log line.
actor PersonalOffsetShadow {
    private let store: VitalsStore
    private var cached: Cached?
    private static let logger = Logger(subsystem: "com.longroad.app", category: "forecast")

    /// One week's estimate and what it was computed from.
    private struct Cached {
        let cutoff: Date
        let reference: ForecastParameters
        let answers: [PersonalOffsetCalibration.Response]
        let estimates: [PersonalOffsetCalibration.Estimate]
    }

    init(store: VitalsStore) {
        self.store = store
    }

    /// The shadow block for `forecast`; nil when it has no stored inputs or F0-fixed (then nothing can be computed or reproduced).
    /// `timeZone` is the zone the forecast was issued in (the scene service's calendar): the week's cutoff is Monday 00:00 there,
    /// so a week with a daylight-saving change keeps one cutoff (`PersonalOffsetCalibration.weekCutoff(at:timezoneOffset:timeZone:)`;
    /// nil, or a zone whose offset at the issue is not the record's, uses the issue-time offset).
    func shadowForecasts(for forecast: IssuedForecast, timeZone: TimeZone?) async -> [IssuedForecast.ShadowForecast]? {
        guard let inputs = forecast.forecastInputs, let reference = forecast.referenceForecast else { return nil }
        let cutoff = PersonalOffsetCalibration.weekCutoff(at: forecast.issuedAt, timezoneOffset: inputs.timezoneOffset, timeZone: timeZone)
        let estimates: [PersonalOffsetCalibration.Estimate]
        do {
            estimates = try await weeklyEstimates(cutoff: cutoff, reference: reference.parameters)
        } catch {
            Self.logger.error("C1 shadow: training data could not be read: \(String(describing: error), privacy: .public)")
            return PersonalOffsetCalibration.fallbackShadowForecasts(reference: reference, cutoff: cutoff, reason: .trainingDataUnavailable)
        }
        return PersonalOffsetCalibration.shadowForecasts(
            inputs: inputs, targetTime: forecast.targetTime, reference: reference.parameters, estimates: estimates
        )
    }

    /// The week's estimates: from the cache when the training answers are the ones it was computed from, else recomputed.
    private func weeklyEstimates(cutoff: Date, reference: ForecastParameters) async throws -> [PersonalOffsetCalibration.Estimate] {
        let answers = PersonalOffsetCalibration.trainingResponses(try await energyAnswers(), before: cutoff)
        if let cached, cached.cutoff == cutoff, cached.reference == reference, cached.answers == answers {
            return cached.estimates
        }
        let records = try await candidateRecords(for: answers)
        let pairs = PersonalOffsetCalibration.matchedPairs(responses: answers, records: records)
        let estimates = PersonalOffsetCalibration.estimates(pairs: pairs, reference: reference, cutoff: cutoff)
        cached = Cached(cutoff: cutoff, reference: reference, answers: answers, estimates: estimates)
        return estimates
    }

    /// Every stored check-in's explicit energy answer (undecodable check-ins and feeling-only ones skipped).
    private func energyAnswers() async throws -> [PersonalOffsetCalibration.Response] {
        try await store.events(kind: FeelCheckIn.eventKind).compactMap { event -> PersonalOffsetCalibration.Response? in
            guard let checkIn = try? CanonicalJSON.decode(FeelCheckIn.self, from: event.detail), let energy = checkIn.energy else {
                return nil
            }
            return PersonalOffsetCalibration.Response(
                id: checkIn.id, observedAt: checkIn.recordedAt, availableAt: checkIn.recordedAt, energy: energy
            )
        }
    }

    /// The stored records that can be matched to `answers`: those recorded inside some answer's candidate window. The windows are
    /// merged first (including ones less than a second apart), so each record is read once; the matcher applies the exact window.
    /// Records are made whole with their sleep histories (`IssuedForecastLog`), so a pair's bands recompute from the inputs as issued.
    private func candidateRecords(for answers: [PersonalOffsetCalibration.Response]) async throws -> [IssuedForecast] {
        let windows = answers.map { PersonalOffsetCalibration.candidateWindow(for: $0) }.sorted { $0.lowerBound < $1.lowerBound }
        var merged: [ClosedRange<Date>] = []
        for window in windows {
            if let last = merged.last, window.lowerBound <= last.upperBound.addingTimeInterval(1) {
                merged[merged.count - 1] = last.lowerBound...max(last.upperBound, window.upperBound)
            } else {
                merged.append(window)
            }
        }
        var events: [EventLogSnapshot] = []
        for window in merged {
            // `events(kind:from:to:)` is half-open; one second past the inclusive upper end keeps it.
            events += try await store.events(
                kind: IssuedForecast.eventKind, from: window.lowerBound, to: window.upperBound.addingTimeInterval(1)
            )
        }
        return try await IssuedForecastLog.records(events, store: store)
    }
}
