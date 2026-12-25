import Foundation
import Testing
import VitalsCore
@testable import Insights

/// The figure's daily-age shadow record (`FigureAgeShadow`, phase 1): it says exactly what the rule decided, encodes canonically
/// (pinned bytes), decodes version-1 payloads and keeps one record per cycle, the earliest. The store side (one per cycle, from
/// the first settlement with a level) is `FigureAgeShadowAssemblerTests` (Linux) and `FigureAgeShadowLogTests` (Mac) in
/// IngestionTests.
@Suite("Figure age shadow: the record says what the rule decided, canonical bytes, one per cycle")
struct FigureAgeShadowTests {

    static let recordedAt = Date(timeIntervalSince1970: 1_794_300_000.5)
    static let day = LocalDay(year: 2026, month: 11, day: 9)

    /// A ranked old day, sleep-led, on a luteal night with an adjustment.
    static func outcome() -> DailyFigureAge.Outcome {
        DailyFigureAge.Outcome(
            day: 120, level: .old, basis: .history, reason: .sleepLength,
            score: DailyFigureAge.Score(value: -0.75, night: -0.125, sleepLength: -0.5, bedtime: -0.25, movement: 0.125, override: nil),
            percentile: 0.125, historyCount: 40, cycleShift: 0.25
        )
    }

    static func record() -> FigureAgeShadow {
        FigureAgeShadow(
            outcome: outcome(), cycleID: CycleID("aw-2026-11-09"), day: day, recordedAt: recordedAt, settlementKind: .final,
            engineVersion: "2.19.0"
        )
    }

    @Test("The record copies the outcome, the cycle, the day and the versions")
    func recordCopiesTheOutcome() {
        let record = Self.record()
        #expect(record.recordVersion == 1 && FigureAgeShadow.currentRecordVersion == 1)
        #expect(record.rulesVersion == DailyFigureAge.version && record.engineVersion == "2.19.0")
        #expect(record.cycleID == CycleID("aw-2026-11-09") && record.day == Self.day && record.dayIndex == 120)
        #expect(record.recordedAt == Self.recordedAt && record.settlementKind == .final)
        #expect(record.level == .old && record.basis == .history && record.reason == .sleepLength)
        #expect(record.score == -0.75 && record.night == -0.125 && record.sleepLength == -0.5 && record.bedtime == -0.25)
        #expect(record.movement == 0.125 && record.cycleShift == 0.25 && record.percentile == 0.125 && record.historyDays == 40)
        #expect(FigureAgeShadow.eventKind == "figureAgeShadow")
    }

    /// The picture carries the record's reason under the same name (`VitalsCore.FigureAgeCause`, SceneEngine 3.15.0), so a snapshot
    /// and a record of one morning can be read side by side.
    @Test("Every reason has its cause for the picture, under the same raw value, and there is no other cause")
    func everyReasonHasItsCause() {
        #expect(DailyFigureAge.Reason.allCases.map(\.cause.rawValue) == DailyFigureAge.Reason.allCases.map(\.rawValue))
        #expect(Set(DailyFigureAge.Reason.allCases.map(\.cause)) == Set(FigureAgeCause.allCases))
    }

    /// `days` back from the record's own day.
    private static func earlier(
        days: Int, level: FigureAgeLevel = .old, reason: DailyFigureAge.Reason = .sleepLength, backfilled: Bool = false
    ) -> FigureAgeShadow {
        FigureAgeShadow(
            engineVersion: "2.19.0", cycleID: CycleID("c-\(days)"), day: day.adding(days: -days), dayIndex: 120 - days,
            recordedAt: recordedAt.addingTimeInterval(-86_400 * Double(days)), settlementKind: .final, level: level, basis: .history,
            reason: reason, score: nil, night: nil, sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil, percentile: nil,
            historyDays: 40, backfilled: backfilled
        )
    }

    /// The widget's joke about an age is for its first morning (plan 3.13 (a)).
    @Test("The morning before: the latest earlier record, at most two days back, with the same age for the same reason; none that was written after the fact")
    func theMorningBefore() {
        let record = Self.record()
        func repeats(_ records: [FigureAgeShadow]) -> Bool { record.repeatsTheMorningBefore(in: records) }
        #expect(repeats([Self.earlier(days: 1)]) && repeats([record, Self.earlier(days: 1)]))
        #expect(repeats([Self.earlier(days: 2)]), "one night without a record between")
        #expect(!repeats([]) && !repeats([record]) && !repeats([Self.earlier(days: 3)]))
        #expect(!repeats([Self.earlier(days: 1, reason: .lateBedtime)]), "old again, for another reason")
        #expect(!repeats([Self.earlier(days: 1, level: .child)]))
        #expect(!repeats([Self.earlier(days: 1, level: .middle, reason: .usual), Self.earlier(days: 2)]), "the latest one counts")
        #expect(!repeats([Self.earlier(days: 1, backfilled: true)]), "that one was never shown")
        let ordinary = Self.earlier(days: 0, level: .middle, reason: .usual)
        #expect(!ordinary.repeatsTheMorningBefore(in: [Self.earlier(days: 1, level: .middle, reason: .usual)]), "no age to joke about")
    }

    @Test("Canonical bytes: sorted keys, seconds since 1970, names not ranks; nil members left out; round trip")
    func canonicalBytes() throws {
        let data = try CanonicalJSON.encode(Self.record())
        let expected = #"{"basis":"history","bedtime":-0.25,"cycleID":"aw-2026-11-09","cycleShift":0.25,"day":{"day":9,"month":11,"year":2026},"#
            + #""dayIndex":120,"engineVersion":"2.19.0","historyDays":40,"level":"old","movement":0.125,"night":-0.125,"#
            + #""percentile":0.125,"reason":"sleepLength","recordVersion":1,"recordedAt":1794300000.5,"rulesVersion":"1.0.0","#
            + #""score":-0.75,"settlementKind":"final","sleepLength":-0.5}"#
        #expect(String(decoding: data, as: UTF8.self) == expected)
        #expect(try CanonicalJSON.decode(FigureAgeShadow.self, from: data) == Self.record())
        // An override day without a reading: only what exists is written.
        let travel = FigureAgeShadow(
            outcome: DailyFigureAge.Outcome(
                day: 7, level: .middle, basis: .override, reason: .travel,
                score: DailyFigureAge.Score(value: nil, night: nil, sleepLength: nil, bedtime: nil, movement: nil, override: .travel),
                percentile: nil, historyCount: 3, cycleShift: nil
            ),
            cycleID: CycleID("7"), day: Self.day, recordedAt: Self.recordedAt, settlementKind: .provisional, engineVersion: "2.19.0"
        )
        let text = String(decoding: try CanonicalJSON.encode(travel), as: UTF8.self)
        for absent in ["score", "night", "sleepLength", "bedtime", "movement", "cycleShift", "percentile"] {
            #expect(!text.contains("\"\(absent)\""), "\(absent) is left out")
        }
        #expect(text.contains(#""level":"middle""#) && text.contains(#""reason":"travel""#) && !text.contains("null"))
        #expect(try CanonicalJSON.decode(FigureAgeShadow.self, from: Data(text.utf8)) == travel)
    }

    @Test("A version-1 payload decodes, also with a member a later version might add")
    func versionOnePayloadsDecode() throws {
        let payload = #"{"basis":"fallback","cycleID":"12","day":{"day":1,"month":10,"year":2026},"dayIndex":12,"#
            + #""engineVersion":"2.19.0","futureMember":true,"historyDays":5,"level":"child","night":0.5,"reason":"nightHeart","#
            + #""recordVersion":1,"recordedAt":1790000000,"rulesVersion":"1.0.0","score":0.5,"settlementKind":"corrected"}"#
        let record = try CanonicalJSON.decode(FigureAgeShadow.self, from: Data(payload.utf8))
        #expect(record.level == .child && record.basis == .fallback && record.reason == .nightHeart && record.score == 0.5)
        #expect(record.percentile == nil && record.movement == nil && record.settlementKind == .corrected)
    }

    @Test("One record per cycle: the earliest, in recording order")
    func uniqueRecordsKeepTheEarliest() {
        func record(_ cycle: String, at seconds: TimeInterval, level: FigureAgeLevel) -> FigureAgeShadow {
            FigureAgeShadow(
                engineVersion: "2.19.0", cycleID: CycleID(cycle), day: Self.day, dayIndex: 1, recordedAt: Date(timeIntervalSince1970: seconds),
                settlementKind: .final, level: level, basis: .fallback, reason: .usual, score: 0, night: 0, sleepLength: nil,
                bedtime: nil, movement: nil, cycleShift: nil, percentile: nil, historyDays: 0
            )
        }
        let unique = FigureAgeShadow.uniqueRecords([
            record("b", at: 20, level: .old), record("a", at: 30, level: .child), record("b", at: 10, level: .middle),
            record("a", at: 30, level: .old),
        ])
        #expect(unique.map(\.cycleID.rawValue) == ["b", "a"])
        #expect(unique.map(\.level) == [.middle, .child])
    }
}
