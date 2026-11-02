import Foundation

/// How well an Apple night was recorded (research report HK-4, 1 November 2026): the watchOS version of the Watch that wrote
/// it and how much of its main sleep holds Watch heart rate. Stored with the night (`AppleNightRecord.quality`) so that later
/// rules have their inputs on every night read from now on: DQ-1's heart-rate coverage gate (with the SDNN sample count,
/// `AppleNightRecord.sdnnSampleCount`, which was already stored) and DQ-2's watchOS 26 staging epoch. Since 2 November 2026 it
/// also holds DQ-1's RMSSD over asleep stages (`asleepRMSSD`), the one shadow input a stored night cannot give later.
///
/// Recorded only: no engine, assembler, report or scene reads it, so it changes no output and needs no version bump. A night
/// whose stored copy differs from a new read only here is not a new version of the night (`AppleNightRecord.hasSameMeasurements`,
/// `VitalsStore.ingest(appleNight:fetchedAt:)`). DQ-1's shadow (`Ingestion.AppleNightQualityShadow`) and lr-inspect read it;
/// production never does.
public struct AppleNightQuality: Sendable, Equatable, Codable {

    /// The watchOS version, "major.minor.patch" (`versionText`), of the Watch that wrote the main sleep's asleep stages: the
    /// most common among those samples written by the night's Watch (`AppleNightRecord.watchProductType`), read from each
    /// sample's `HKSourceRevision.operatingSystemVersion` (or `HKDevice.softwareVersion` when that is empty). nil when no
    /// sample carries one.
    public let watchOSVersion: String?
    /// Watch heart rate across the main sleep; nil when the read had no Watch heart-rate source to ask (heart rate unreadable,
    /// not absent: `heartBucketCount` is 0 either way).
    public let heartRateCoverage: HeartRateCoverage?
    /// The night's RMSSD over the main sleep's asleep stages (research report DQ-1, 2 November 2026; a shadow input,
    /// `AsleepRMSSD`). nil when the night has no RMSSD sample (`AppleNightRecord.rmssdSampleCount` is 0, as on a system without
    /// the type or a Watch that does not write it) and in nights read before DQ-1; nil is not encoded, so their payloads keep
    /// HK-4's keys.
    public let asleepRMSSD: AsleepRMSSD?

    public init(watchOSVersion: String?, heartRateCoverage: HeartRateCoverage?, asleepRMSSD: AsleepRMSSD? = nil) {
        self.watchOSVersion = watchOSVersion
        self.heartRateCoverage = heartRateCoverage
        self.asleepRMSSD = asleepRMSSD
    }

    /// The major version (26 for "26.1.0"); nil without a version or when it does not start with a number.
    public var watchOSMajorVersion: Int? {
        watchOSVersion?.split(separator: ".", omittingEmptySubsequences: false).first.flatMap { Int($0) }
    }

    /// "major.minor.patch" of an operating-system version; nil when the major version is not positive (an unset version).
    public static func versionText(major: Int, minor: Int, patch: Int) -> String? {
        guard major > 0, minor >= 0, patch >= 0 else { return nil }
        return "\(major).\(minor).\(patch)"
    }

    /// A device's software version ("26.1", "11.6.1") in the same form, missing parts as 0; nil unless it is one to three
    /// dot-separated whole numbers with a positive major.
    public static func versionText(softwareVersion: String) -> String? {
        let parts = softwareVersion.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.allSatisfy(\.isASCII), part.allSatisfy(\.isNumber), let number = Int(part) else { return nil }
            numbers.append(number)
        }
        while numbers.count < 3 { numbers.append(0) }
        return versionText(major: numbers[0], minor: numbers[1], patch: numbers[2])
    }
}

extension AppleNightQuality {

    /// The share of the main sleep, of its first half and of its second half that lies inside 5-minute buckets holding Watch
    /// heart rate (the same buckets as `AppleNightRecord.heartBucketCount` and the sleeping RHR). The buckets are aligned to
    /// the main sleep's start, so `whole` is the share of its buckets that hold heart rate, the last, shorter bucket weighted
    /// by its length; a bucket across the midpoint counts in each half for its part there. Shares are in [0, 1], rounded to
    /// four decimals, so a re-read of the same buckets gives the same values bit for bit.
    public struct HeartRateCoverage: Sendable, Equatable, Codable {
        public let whole: Double
        /// From the main sleep's start to its midpoint.
        public let firstHalf: Double
        /// From the midpoint to the main sleep's end.
        public let secondHalf: Double

        public init(whole: Double, firstHalf: Double, secondHalf: Double) {
            self.whole = whole
            self.firstHalf = firstHalf
            self.secondHalf = secondHalf
        }

        /// The coverage of `[start, end)` by buckets starting at `bucketStarts`, each `bucketLength` long (overlapping or
        /// repeated buckets count once; parts outside the interval do not count). No buckets gives 0 everywhere. nil for an
        /// empty interval or a bucket length that is not positive.
        public init?(bucketStarts: some Sequence<Date>, bucketLength: TimeInterval, start: Date, end: Date) {
            guard start < end, bucketLength > 0, bucketLength.isFinite else { return nil }
            let spans = Self.joined(bucketStarts.compactMap { bucket -> Range<Date>? in
                let lower = max(bucket, start)
                let upper = min(bucket.addingTimeInterval(bucketLength), end)
                return lower < upper ? lower..<upper : nil
            })
            let middle = start.addingTimeInterval(end.timeIntervalSince(start) / 2)
            self.init(
                whole: Self.share(of: start..<end, in: spans),
                firstHalf: Self.share(of: start..<middle, in: spans),
                secondHalf: Self.share(of: middle..<end, in: spans)
            )
        }

        /// Sorted spans with touching or overlapping ones joined.
        static func joined(_ spans: [Range<Date>]) -> [Range<Date>] {
            var joined: [Range<Date>] = []
            for span in spans.sorted(by: { $0.lowerBound < $1.lowerBound }) {
                if let last = joined.last, span.lowerBound <= last.upperBound {
                    joined[joined.count - 1] = last.lowerBound..<max(last.upperBound, span.upperBound)
                } else {
                    joined.append(span)
                }
            }
            return joined
        }

        /// The share of `interval` inside `spans` (sorted and disjoint), rounded to four decimals; 0 for an empty interval.
        static func share(of interval: Range<Date>, in spans: [Range<Date>]) -> Double {
            let length = interval.upperBound.timeIntervalSince(interval.lowerBound)
            guard length > 0 else { return 0 }
            var covered: TimeInterval = 0
            for span in spans {
                let lower = max(span.lowerBound, interval.lowerBound)
                let upper = min(span.upperBound, interval.upperBound)
                if lower < upper { covered += upper.timeIntervalSince(lower) }
            }
            return (min(1, covered / length) * 10_000).rounded() / 10_000
        }
    }
}

extension AppleNightQuality {

    /// The night's RMSSD restricted to asleep stages (research report DQ-1, 2 November 2026; shadow only). Apple Watch writes
    /// RMSSD while the person lies awake too, and production's `AppleNightRecord.hrvRMSSD` is the median over the whole main
    /// sleep. Here a sample counts when its midpoint lies inside an asleep stage of the main sleep (`SleepStageSample.Stage
    /// .isAsleep`: core, deep, REM or unspecified; a stage covers `[start, end)`), and the median is production's
    /// (`AppleNightPhysiology.hrvMilliseconds`), so the stage restriction is the only difference. Computed at the read, where
    /// the samples' times and the stages are at hand (`HealthKitSource`); the stored night keeps only this result.
    public struct AsleepRMSSD: Sendable, Equatable, Codable {
        /// The median (ms) of the counted samples; nil when none has a usable value (none counted, or none finite and positive).
        public let median: Double?
        /// The samples counted, every one whatever its value, as `AppleNightRecord.rmssdSampleCount` counts the night's.
        public let sampleCount: Int

        public init(median: Double?, sampleCount: Int) {
            self.median = median
            self.sampleCount = sampleCount
        }

        /// From the night's RMSSD samples and the main sleep's stage samples (only the asleep ones count); nil without RMSSD
        /// samples, when there is nothing to restrict. A sample's midpoint is `start + (end − start) / 2`; one whose end is not
        /// after its start (a sample read without its end) counts at its start.
        public init?(samples: [(start: Date, end: Date, value: Double)], stages: [SleepStageSample]) {
            guard !samples.isEmpty else { return nil }
            let asleep = stages.filter(\.stage.isAsleep).map { $0.start..<max($0.start, $0.end) }
            let counted = samples.filter { sample in
                let midpoint = sample.end > sample.start
                    ? sample.start.addingTimeInterval(sample.end.timeIntervalSince(sample.start) / 2) : sample.start
                return asleep.contains { $0.contains(midpoint) }
            }
            self.init(median: AppleNightPhysiology.hrvMilliseconds(samples: counted.map(\.value)), sampleCount: counted.count)
        }
    }
}
