import Foundation
import Testing
@testable import VitalsCore

/// HK-4 (1 November 2026): an Apple night's quality record. Heart-rate coverage of the main sleep and its halves from the
/// 5-minute buckets, the watchOS version text, and the encoding.
@Suite("Apple night quality (HK-4)")
struct AppleNightQualityTests {

    typealias Coverage = AppleNightQuality.HeartRateCoverage

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// 23:00–07:00, 96 five-minute buckets, the midpoint at 03:00.
    private static let start = h(23)
    private static let end = h(31)
    private static let bucket: TimeInterval = 300

    /// Bucket starts on the main sleep's grid, indices `range`.
    private static func buckets(_ range: Range<Int>) -> [Date] {
        range.map { start.addingTimeInterval(Double($0) * bucket) }
    }

    private static func coverage(_ starts: [Date], start: Date = start, end: Date = end) -> Coverage? {
        Coverage(bucketStarts: starts, bucketLength: bucket, start: start, end: end)
    }

    @Test("No heart rate: 0 for the night and both halves (unreadable heart rate is nil, a level up)")
    func noHeartRate() {
        #expect(Self.coverage([]) == Coverage(whole: 0, firstHalf: 0, secondHalf: 0))
    }

    @Test("Every bucket: 1 for the night and both halves")
    func everyBucket() {
        #expect(Self.coverage(Self.buckets(0..<96)) == Coverage(whole: 1, firstHalf: 1, secondHalf: 1))
    }

    @Test("Only the first half (a Watch that died at 03:00): half the night, all of the first half, none of the second")
    func onlyFirstHalf() {
        #expect(Self.coverage(Self.buckets(0..<48)) == Coverage(whole: 0.5, firstHalf: 1, secondHalf: 0))
        // The second half only, for symmetry.
        #expect(Self.coverage(Self.buckets(48..<96)) == Coverage(whole: 0.5, firstHalf: 0, secondHalf: 1))
    }

    @Test("A bucket across the midpoint counts in each half for its part there; the last, shorter bucket by its length")
    func partialBuckets() throws {
        // 23:00–23:12:30: three buckets, the last 2.5 minutes long; the midpoint at 23:06:15 falls inside the second bucket.
        let end = Self.start.addingTimeInterval(750)
        let middleOnly = try #require(Self.coverage(Self.buckets(1..<2), end: end))
        // The second bucket [5:00, 10:00) lies 75 s in the first half [0, 6:15) and 225 s in the second [6:15, 12:30).
        #expect(middleOnly == Coverage(whole: 0.4, firstHalf: 0.2, secondHalf: 0.6))
        let lastOnly = try #require(Self.coverage(Self.buckets(2..<3), end: end))
        #expect(lastOnly == Coverage(whole: 0.2, firstHalf: 0, secondHalf: 0.4), "150 s of 750 s, all in the second half")
    }

    @Test("Repeated and overlapping buckets count once; parts outside the main sleep do not count")
    func unionAndClipping() {
        let repeated = Self.buckets(0..<12) + Self.buckets(0..<12) + [Self.start.addingTimeInterval(150)]
        #expect(Self.coverage(repeated) == Self.coverage(Self.buckets(0..<12)))
        // Buckets before the onset and after the wake, and one straddling the onset (half of it inside).
        let outside = [Self.h(22), Self.h(31), Self.h(32), Self.start.addingTimeInterval(-150)]
        let clipped = Self.coverage(outside)
        #expect(clipped?.whole == (150.0 / 28_800 * 10_000).rounded() / 10_000)
        #expect(clipped?.secondHalf == 0)
    }

    @Test("Shares are rounded to four decimals, so a re-read gives the same values bit for bit")
    func rounding() {
        // 1 bucket in 3: 0.3333; the halves are 1.5 buckets long, so one bucket covers 2/3 of the first half.
        let third = Self.coverage(Self.buckets(0..<1), end: Self.start.addingTimeInterval(900))
        #expect(third == Coverage(whole: 0.3333, firstHalf: 0.6667, secondHalf: 0))
        // Twenty buckets of 96 (the read's test night): 20 / 96 = 0.208333…
        #expect(Self.coverage(Self.buckets(0..<20))?.whole == 0.2083)
    }

    @Test("An empty main sleep or a bucket length that is not positive has no coverage")
    func degenerate() {
        #expect(Self.coverage(Self.buckets(0..<3), start: Self.end, end: Self.end) == nil)
        #expect(Self.coverage(Self.buckets(0..<3), start: Self.end, end: Self.start) == nil)
        #expect(Coverage(bucketStarts: Self.buckets(0..<3), bucketLength: 0, start: Self.start, end: Self.end) == nil)
        #expect(Coverage(bucketStarts: Self.buckets(0..<3), bucketLength: -300, start: Self.start, end: Self.end) == nil)
    }

    @Test("watchOS version text: major.minor.patch from the source revision, a device's software version in the same form")
    func versionText() {
        #expect(AppleNightQuality.versionText(major: 26, minor: 1, patch: 0) == "26.1.0")
        #expect(AppleNightQuality.versionText(major: 11, minor: 6, patch: 1) == "11.6.1")
        #expect(AppleNightQuality.versionText(major: 0, minor: 0, patch: 0) == nil, "an unset version")
        #expect(AppleNightQuality.versionText(major: 26, minor: -1, patch: 0) == nil)
        #expect(AppleNightQuality.versionText(softwareVersion: "26.1") == "26.1.0")
        #expect(AppleNightQuality.versionText(softwareVersion: "11.6.1") == "11.6.1")
        #expect(AppleNightQuality.versionText(softwareVersion: " 26 ") == "26.0.0")
        for bad in ["", "abc", "26.1.2.3", "26..1", "26.1b", "0.1", "-1.0", "２６.1"] {
            #expect(AppleNightQuality.versionText(softwareVersion: bad) == nil, "\(bad)")
        }
    }

    @Test("watchOS major version")
    func majorVersion() {
        #expect(AppleNightQuality(watchOSVersion: "26.1.0", heartRateCoverage: nil).watchOSMajorVersion == 26)
        #expect(AppleNightQuality(watchOSVersion: "11.6.1", heartRateCoverage: nil).watchOSMajorVersion == 11)
        #expect(AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil).watchOSMajorVersion == nil)
        #expect(AppleNightQuality(watchOSVersion: "beta", heartRateCoverage: nil).watchOSMajorVersion == nil)
    }

    @Test("JSON round trip; nil members are left out of the payload and decode as nil")
    func codable() throws {
        let full = AppleNightQuality(watchOSVersion: "26.1.0", heartRateCoverage: Coverage(whole: 0.9, firstHalf: 1, secondHalf: 0.8))
        #expect(try JSONDecoder().decode(AppleNightQuality.self, from: try JSONEncoder().encode(full)) == full)
        let empty = AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil)
        let data = try JSONEncoder().encode(empty)
        #expect(String(decoding: data, as: UTF8.self) == "{}")
        #expect(try JSONDecoder().decode(AppleNightQuality.self, from: data) == empty)
    }
}
