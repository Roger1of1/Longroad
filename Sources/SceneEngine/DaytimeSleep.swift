import Foundation
import VitalsCore

/// One observed sleep interval after the main wake, with the time it became known to the app (SceneEngine 3.7.0, LP1).
public struct ObservedSleepEpisode: Sendable, Equatable, Codable {
    public let start: Date
    public let end: Date
    /// Upper bound on when the record was first available. A later recomputation with an earlier issue time excludes it.
    public let availableAt: Date

    public init(start: Date, end: Date, availableAt: Date) {
        self.start = start
        self.end = end
        self.availableAt = availableAt
    }
}

/// Daytime sleep known when a forecast was issued (SceneEngine 3.7.0; preregistration
/// `docs/plans/2026-10-22-lp1-nap-aware-preregistration.md`).
///
/// An episode contributes only when it is completed and available at `issuedAt` (`end <= issuedAt`, `availableAt <= issuedAt`) and
/// ends after the main wake. The part before the main wake is clipped (the main-sleep recursion owns it); zero-length and inverted
/// episodes are dropped; overlapping or touching episodes are merged. Order and duplicates do not change the result.
public struct ObservedDaytimeSleep: Sendable, Equatable, Codable {
    /// When the forecast that uses these observations was issued.
    public let issuedAt: Date
    public let episodes: [ObservedSleepEpisode]

    public init(issuedAt: Date, episodes: [ObservedSleepEpisode]) {
        self.issuedAt = issuedAt
        self.episodes = episodes
    }

    /// The data-path rule: nap records (`isNap`) that end after `wakeTime` and no later than `issuedAt`. Non-nap records after the wake
    /// are excluded: a new main sleep redefines the wake through the cycle path, and an overlapping duplicate of the main sleep from
    /// another source must not read as a nap. A record read from the store at `issuedAt` is known by then, so its availability is
    /// `min(issuedAt, max(end, updatedAt))`; `updatedAt` is never earlier than first availability, so a recomputation with an earlier
    /// issue time can only exclude it. Episodes are sorted by (start, end, availableAt) so the encoded bytes do not depend on store order.
    /// No qualifying record → nil: the inputs keep the 3.6.0 shape and bytes.
    public static func observed(sleeps: [SleepRecord], wakeTime: Date, issuedAt: Date) -> ObservedDaytimeSleep? {
        var episodes: [ObservedSleepEpisode] = []
        for record in sleeps where record.isNap && record.end > record.start && record.end > wakeTime && record.end <= issuedAt {
            let availableAt = min(issuedAt, max(record.end, record.updatedAt))
            episodes.append(ObservedSleepEpisode(start: record.start, end: record.end, availableAt: availableAt))
        }
        guard !episodes.isEmpty else { return nil }
        episodes.sort { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            if lhs.end != rhs.end { return lhs.end < rhs.end }
            return lhs.availableAt < rhs.availableAt
        }
        return ObservedDaytimeSleep(issuedAt: issuedAt, episodes: episodes)
    }
}

/// The nap-aware part of the two-process model (SceneEngine 3.7.0). See `TwoProcessModel` for the trajectory it modifies.
public enum DaytimeSleep {

    private static let secondsPerHour: Double = 3_600

    /// The canonical intervals that enter the forecast: qualifying episodes of `inputs.daytimeSleep` (type documentation of
    /// `ObservedDaytimeSleep`), clipped at the main wake, sorted by (start, end), overlapping or touching ones merged. Empty when the
    /// field is nil or nothing qualifies; the forecast is then the 3.6.0 one, bitwise.
    public static func knownIntervals(inputs: ForecastInputs) -> [(start: Date, end: Date)] {
        guard let observed = inputs.daytimeSleep else { return [] }
        let wake = inputs.wakeTime
        var known: [(start: Date, end: Date)] = []
        for episode in observed.episodes {
            guard episode.availableAt <= observed.issuedAt, episode.end <= observed.issuedAt,
                  episode.end > episode.start, episode.end > wake else { continue }
            known.append((start: max(episode.start, wake), end: episode.end))
        }
        known.sort { lhs, rhs in lhs.start == rhs.start ? lhs.end < rhs.end : lhs.start < rhs.start }
        var merged: [(start: Date, end: Date)] = []
        for interval in known {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1].end = max(last.end, interval.end)
            } else {
                merged.append(interval)
            }
        }
        return merged
    }

    /// One canonical daytime sleep with S at both ends, precomputed once per evaluator.
    struct Segment: Equatable {
        let start: Date
        let end: Date
        /// S when this sleep began (awake rise from the main wake or from the previous segment's end).
        let sAtStart: Double
        /// S when this sleep ended (asleep decay over the interval).
        let sAtEnd: Double
        /// End of the previous daytime sleep: its inertia keeps decaying while this one is in progress.
        let previousEnd: Date?
    }

    /// The segments of `knownIntervals`, with S propagated: awake rise to the start (the first one uses exactly the 3.6.0 expression
    /// from the main wake), asleep decay to the end, then awake rise again.
    static func segments(inputs: ForecastInputs, s0: Double, parameters: ForecastParameters) -> [Segment] {
        let intervals = knownIntervals(inputs: inputs)
        guard !intervals.isEmpty else { return [] }
        var segments: [Segment] = []
        var s = s0
        var cursor = inputs.wakeTime
        var previousEnd: Date?
        for interval in intervals {
            let atStart = TwoProcessModel.awake(s, seconds: interval.start.timeIntervalSince(cursor), parameters: parameters)
            let atEnd = TwoProcessModel.decayAsleep(atStart, seconds: interval.end.timeIntervalSince(interval.start), parameters: parameters)
            segments.append(Segment(start: interval.start, end: interval.end, sAtStart: atStart, sAtEnd: atEnd, previousEnd: previousEnd))
            s = atEnd
            cursor = interval.end
            previousEnd = interval.end
        }
        return segments
    }

    /// S and W at `t` inside or after `segment` (the latest segment with `start < t`). `mainWakeInertia` is the 3.6.0 W at `t`.
    ///
    /// - During the sleep: S decays from `sAtStart`; W is the larger of the main-wake inertia and the previous daytime sleep's.
    /// - After it: S rises from `sAtEnd`; W = max(main-wake inertia, W₀·exp(−(t − end)/τ_W)). Reusing the main-wake W₀ and τ_W for naps
    ///   is the prototype's declared assumption (preregistration section 3), not a calibrated value; duration and stage do not modulate it.
    static func adjusted(
        _ segment: Segment, at t: Date, mainWakeInertia: Double, parameters: ForecastParameters
    ) -> (s: Double, w: Double) {
        let s: Double
        let inertiaFrom: Date?
        if t < segment.end {
            s = TwoProcessModel.decayAsleep(segment.sAtStart, seconds: t.timeIntervalSince(segment.start), parameters: parameters)
            inertiaFrom = segment.previousEnd
        } else {
            s = TwoProcessModel.awake(segment.sAtEnd, seconds: t.timeIntervalSince(segment.end), parameters: parameters)
            inertiaFrom = segment.end
        }
        guard let from = inertiaFrom else { return (s, mainWakeInertia) }
        let napInertia = parameters.w0 * exp(-t.timeIntervalSince(from) / (parameters.tauWHours * secondsPerHour))
        return (s, Swift.max(mainWakeInertia, napInertia))
    }
}
