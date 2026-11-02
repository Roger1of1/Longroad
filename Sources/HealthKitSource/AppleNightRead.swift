import Foundation
import VitalsCore

/// One Apple-night read and what it covered (`HealthKitSource.appleNightRead`, 29 October 2026). The reader compares the
/// nights it stored against it to find the ones deleted in Apple Health (`AppleNightlyReader`); a night the read could not
/// have seen must never look deleted, so the coverage says exactly what the read saw.
public struct AppleNightRead: Sendable, Equatable {

    /// What the read can vouch for: a stored night inside it that the samples no longer form is gone from Apple Health,
    /// provided this HealthKit still holds the Watch's heart rate from that night.
    public struct Coverage: Sendable, Equatable {
        /// How far into each end of a night's main sleep the heart-rate evidence is looked for (`holdsHeartRate(across:)`).
        public static let heartRateEvidenceWindow: TimeInterval = 3_600

        /// Main-sleep onsets from here (the window start; later under limited history, `authorizedHistoryNightMargin`
        /// after the bound) ...
        public let onsetsFrom: Date
        /// ... to here (exclusive; the window end).
        public let onsetsTo: Date
        /// Sleep samples were read up to here (`min(to, now)`): a night that ends later may be incomplete in this read.
        public let samplesTo: Date
        /// The cycle IDs of every night the samples formed, whether the read returned it or not (one still in progress,
        /// one that starts before the window).
        public let formedCycleIDs: Set<CycleID>
        /// Where HealthKit holds Apple Watch heart rate from `onsetsFrom` to `samplesTo` (its 5-minute buckets, adjacent
        /// ones joined; 31 October 2026). Deleting a sleep session in Apple Health leaves the heart rate recorded during it,
        /// while a night this HealthKit never had (a backup restored on a new iPhone whose Health holds no copy of those
        /// days, or a copy cut off by an older device backup) has none, so the absence of its sleep samples proves nothing.
        public let heartRateSpans: [Range<Date>]

        public init(
            onsetsFrom: Date, onsetsTo: Date, samplesTo: Date, formedCycleIDs: Set<CycleID>, heartRateSpans: [Range<Date>]
        ) {
            self.onsetsFrom = onsetsFrom
            self.onsetsTo = onsetsTo
            self.samplesTo = samplesTo
            self.formedCycleIDs = formedCycleIDs
            self.heartRateSpans = heartRateSpans
        }

        /// A stored night this read shows deleted: its main sleep starts and ends inside what the read saw, the samples
        /// formed no night with its cycle ID, and HealthKit still holds the Watch's heart rate across it
        /// (`holdsHeartRate(across:)`).
        public func showsDeleted(_ night: AppleNightRecord) -> Bool {
            night.main.start >= onsetsFrom && night.main.start < onsetsTo && night.main.end <= samplesTo
                && !formedCycleIDs.contains(night.cycleID) && holdsHeartRate(across: night.main)
        }

        /// Watch heart rate in the first and in the last `heartRateEvidenceWindow` of `session`: HealthKit holds the whole
        /// night, not just its start (a copy cut off mid-night) or none of it. The Watch records heart rate through the nights
        /// it records sleep; a night without heart rate at either end is kept, so at worst a deletion is not mirrored.
        public func holdsHeartRate(across session: SleepSession) -> Bool {
            guard session.start < session.end else { return false }
            let window = Self.heartRateEvidenceWindow
            let first = session.start..<min(session.end, session.start.addingTimeInterval(window))
            let last = max(session.start, session.end.addingTimeInterval(-window))..<session.end
            return heartRateSpans.contains { $0.overlaps(first) } && heartRateSpans.contains { $0.overlaps(last) }
        }

        /// Bucket starts of length `length` → the spans they cover, sorted, with touching or overlapping buckets joined.
        public static func spans(bucketStarts: some Sequence<Date>, length: TimeInterval) -> [Range<Date>] {
            var spans: [Range<Date>] = []
            for start in bucketStarts.sorted() {
                let end = start.addingTimeInterval(length)
                if let last = spans.last, start <= last.upperBound {
                    spans[spans.count - 1] = last.lowerBound..<max(last.upperBound, end)
                } else {
                    spans.append(start..<end)
                }
            }
            return spans
        }
    }

    /// The nights `appleNights(from:to:now:)` returns.
    public let nights: [AppleNightRecord]
    /// nil when the read cannot tell a deleted night from one it could not see: no Apple Watch sleep source (never worn,
    /// or sleep access turned off, which HealthKit answers with no data), a limited-history bound it could not query, or a
    /// window wholly before that bound.
    public let coverage: Coverage?

    public init(nights: [AppleNightRecord], coverage: Coverage?) {
        self.nights = nights
        self.coverage = coverage
    }
}
