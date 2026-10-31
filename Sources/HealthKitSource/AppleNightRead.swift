import Foundation
import VitalsCore

/// One Apple-night read and what it covered (`HealthKitSource.appleNightRead`, 29 October 2026). The reader compares the
/// nights it stored against it to find the ones deleted in Apple Health (`AppleNightlyReader`); a night the read could not
/// have seen must never look deleted, so the coverage says exactly what the read saw.
public struct AppleNightRead: Sendable, Equatable {

    /// What the read can vouch for: a stored night inside it that the samples no longer form is gone from Apple Health.
    public struct Coverage: Sendable, Equatable {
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

        public init(onsetsFrom: Date, onsetsTo: Date, samplesTo: Date, formedCycleIDs: Set<CycleID>) {
            self.onsetsFrom = onsetsFrom
            self.onsetsTo = onsetsTo
            self.samplesTo = samplesTo
            self.formedCycleIDs = formedCycleIDs
        }

        /// A stored night this read shows deleted: its main sleep starts and ends inside what the read saw, and the samples
        /// formed no night with its cycle ID.
        public func showsDeleted(_ night: AppleNightRecord) -> Bool {
            night.main.start >= onsetsFrom && night.main.start < onsetsTo && night.main.end <= samplesTo
                && !formedCycleIDs.contains(night.cycleID)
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
