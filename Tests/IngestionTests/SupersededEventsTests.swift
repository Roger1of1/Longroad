import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// The rule for superseded `engineRun` and `dailyReport` rows (`SupersededEvents`; the data review's D3, Roger, 9 November 2026)
/// and the report order it shares with the readers (`DailyReportOrder`). Pure, so it runs on Linux; the store glue is
/// `SupersededEventPrunerTests` (macOS). Besides the cases, two seeded property tests check, over random cycles, that what the
/// readers would read is the same before and after, and that a second application removes nothing.
@Suite("Superseded events: which engineRun and dailyReport rows a prune removes (D3)")
struct SupersededEventsTests {

    static let now = Date(timeIntervalSince1970: 1_794_000_000)
    static let cutoff = now.addingTimeInterval(-SupersededEvents.keepRecent)

    static func daysAgo(_ days: Double) -> Date {
        now.addingTimeInterval(-days * 86_400)
    }

    // MARK: - engineRun

    static func run(_ cycle: String, day: Int = 60) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(EngineFixtures.output(cycleID: CycleID(cycle), dayIndex: day))) ?? Data()
    }

    static let garbage = Data("not an engine output".utf8)

    /// The decision, with the positions whose detail it read.
    static func engineRuns(_ rows: [(Date, Data)], cycle: String = "c1") -> (removed: [Int], read: [Int]) {
        var read: [Int] = []
        let removed = SupersededEvents.engineRunsToRemove(cycleID: cycle, recordedAt: rows.map(\.0), cutoff: cutoff) { position in
            read.append(position)
            return rows[position].1
        }
        return (removed, read)
    }

    @Test("A cycle keeps its newest engineRun; the older copies recorded before the cutoff go, and only the newest detail is read")
    func keepsTheNewest() {
        let rows = [(Self.daysAgo(40), Self.run("c1")), (Self.daysAgo(20), Self.run("c1")), (Self.daysAgo(9), Self.run("c1", day: 61))]
        let decision = Self.engineRuns(rows)
        #expect(decision.removed == [0, 1])
        #expect(decision.read == [2])
    }

    @Test("When the newest copy does not decode (or holds another cycle's output), the newest that does is kept with everything after it")
    func newestUsableWins() {
        let rows = [
            (Self.daysAgo(40), Self.run("c1")), (Self.daysAgo(30), Self.run("c1")),
            (Self.daysAgo(20), Self.garbage), (Self.daysAgo(10), Self.run("c2")),
        ]
        let decision = Self.engineRuns(rows)
        #expect(decision.removed == [0])
        #expect(decision.read == [3, 2, 1])
    }

    @Test("A cycle none of whose rows decodes keeps them all")
    func nothingUsableKeepsAll() {
        let rows = [(Self.daysAgo(40), Self.garbage), (Self.daysAgo(20), Self.garbage)]
        #expect(Self.engineRuns(rows).removed.isEmpty)
    }

    @Test("Rows recorded within keepRecent stay, and so do rows recorded at the kept row's own moment; with nothing to remove, no detail is read")
    func recentAndTiedRowsStay() {
        let recent = [(Self.daysAgo(40), Self.run("c1")), (Self.daysAgo(3), Self.run("c1")), (Self.daysAgo(1), Self.run("c1"))]
        #expect(Self.engineRuns(recent).removed == [0])
        let tied = [(Self.daysAgo(40), Self.run("c1")), (Self.daysAgo(20), Self.run("c1")), (Self.daysAgo(20), Self.run("c1"))]
        #expect(Self.engineRuns(tied).removed == [0])
        let untouched: [[(Date, Data)]] = [
            [(Self.daysAgo(3), Self.run("c1")), (Self.daysAgo(1), Self.run("c1"))],
            [(Self.daysAgo(40), Self.run("c1"))],
            [(Self.daysAgo(40), Self.run("c1")), (Self.daysAgo(40), Self.run("c1"))],
        ]
        for rows in untouched {
            let decision = Self.engineRuns(rows)
            #expect(decision.removed.isEmpty && decision.read.isEmpty, "\(rows.map(\.0))")
        }
    }

    // MARK: - dailyReport

    static let generation = daysAgo(30)

    static func report(
        cycle: String = "c1", generatedAt: Date = generation, enriched: Bool, tier: StatusTier? = .steady,
        model: String = ModelEngine.version, notes: Int = 0
    ) -> DailyReport {
        let readiness = tier.map { tier in
            ReadinessSummary(
                displayTier: tier, sustainedTier: tier, rawTier: tier, displayAdjustment: nil, bandPosition: 0.4,
                rolling7LnRMSSD: 4.1, band: 3.75...4.25, contributors: [], driver: .noClearDriver, tierChange: nil
            )
        }
        return DailyReport(
            cycleID: CycleID(cycle), day: LocalDay(year: 2026, month: 10, day: 10), generatedAt: generatedAt,
            versions: EngineVersions(model: model, age: "3.7.0", scene: "3.9.0", action: enriched ? "1.2.0" : "", insights: Insights.version),
            settlementKind: .final,
            coverage: NightCoverage(
                sleepDetected: true, recoveryScored: tier != nil, inBedHours: 8, asleepHours: 7.25, hrvQuality: .good,
                channelsPresent: [.restingHeartRate, .hrv], watchWearHours: 12, watchWearAdequate: true
            ),
            baseline: BaselineDepth(validHRVNights: 40, bandEstablished: true), confidence: tier == nil ? nil : .high,
            haze: tier == nil ? .full([.unscorable]) : .clear, readiness: readiness, offSignal: .none, bodyAge: nil, action: nil,
            feel: nil, dataNotes: Array(repeating: DataNote(kind: .deviceChanged), count: notes), revision: nil,
            wakeDay: LocalDay(year: 2026, month: 10, day: 11)
        )
    }

    static func encoded(_ report: DailyReport) -> Data {
        (try? CanonicalJSON.encode(report)) ?? Data()
    }

    static func mark(_ generatedAt: Date, tier: StatusTier = .steady) -> (recordedAt: Date, detail: Data) {
        (recordedAt: generatedAt.addingTimeInterval(60), detail: (try? CanonicalJSON.encode(ReportShown(reportGeneratedAt: generatedAt, displayTier: tier))) ?? Data())
    }

    static func reports(_ rows: [(Date, Data)], marks: [(recordedAt: Date, detail: Data)]) -> [Int] {
        SupersededEvents.reportsToRemove(recordedAt: rows.map(\.0), detail: { rows[$0].1 }, shownMarks: marks, cutoff: cutoff)
    }

    /// What the readers see in `rows` (`DailyReportOrder`, as `DailyReportLog` reads it): the latest report, the shown mark's
    /// anchor, and what the stickiness rule makes of `new`.
    static func readers(
        _ rows: [(Date, Data)], marks: [(recordedAt: Date, detail: Data)], new: [DailyReport]
    ) -> (latest: DailyReport?, anchor: DailyReport?, resolved: [DailyReport]) {
        let previous = DailyReportOrder.ordered(rows.map { (recordedAt: $0.0, detail: $0.1) }).entries.map(\.report)
        let shown = DailyReportOrder.shownMark(marks)
        let anchor = shown.flatMap { ReportStickiness.anchor(for: $0, in: previous) }
        return (previous.last, anchor, new.map { ReportStickiness.resolve(new: $0, previous: previous, shown: shown) })
    }

    static func removing(_ positions: [Int], from rows: [(Date, Data)]) -> [(Date, Data)] {
        rows.indices.filter { !positions.contains($0) }.map { rows[$0] }
    }

    @Test("A shown cycle keeps its latest report and the one its mark points at (the last of the shown generation); the core, the first enrichment and the other revisions go")
    func keepsLatestAndAnchor() {
        let core = Self.report(enriched: false)
        let enriched = Self.report(enriched: true)
        let checkIn = Self.report(enriched: true, notes: 1)
        let rebuilt = Self.report(generatedAt: Self.daysAgo(12), enriched: true, model: "9.9.9")
        let rows = [
            (Self.daysAgo(30), Self.encoded(core)), (Self.daysAgo(29.9), Self.encoded(enriched)),
            (Self.daysAgo(29), Self.encoded(checkIn)), (Self.daysAgo(12), Self.encoded(rebuilt)),
        ]
        let marks = [Self.mark(Self.generation)]
        let removed = Self.reports(rows, marks: marks)
        #expect(removed == [0, 1])
        let new = [Self.report(generatedAt: Self.daysAgo(0.1), enriched: false, tier: .recover, model: "9.9.10")]
        let before = Self.readers(rows, marks: marks, new: new)
        let after = Self.readers(Self.removing(removed, from: rows), marks: marks, new: new)
        #expect(before.latest == rebuilt && after.latest == rebuilt)
        #expect(before.anchor == checkIn && after.anchor == checkIn)
        #expect(before.resolved == after.resolved)
    }

    @Test("Without a shown mark only the latest report stays; rows that do not decode and rows recorded within keepRecent stay too")
    func unshownUndecodableAndRecent() {
        let rows = [
            (Self.daysAgo(30), Self.encoded(Self.report(enriched: false))), (Self.daysAgo(29), Data("{".utf8)),
            (Self.daysAgo(28), Self.encoded(Self.report(enriched: true))),
            (Self.daysAgo(2), Self.encoded(Self.report(generatedAt: Self.daysAgo(2), enriched: false))),
            (Self.daysAgo(1), Self.encoded(Self.report(generatedAt: Self.daysAgo(2), enriched: true))),
        ]
        #expect(Self.reports(rows, marks: []) == [0, 2])
        let allRecent = [rows[3], rows[4]]
        #expect(Self.reports(allRecent, marks: []).isEmpty)
    }

    @Test("Reports the order tells apart only by position (the same generation, enrichment and recording time) are all kept")
    func tiesAreKept() {
        let rows = [
            (Self.daysAgo(30), Self.encoded(Self.report(enriched: false))),
            (Self.daysAgo(20), Self.encoded(Self.report(enriched: true, notes: 1))),
            (Self.daysAgo(20), Self.encoded(Self.report(enriched: true, notes: 2))),
        ]
        #expect(Self.reports(rows, marks: []) == [0])
    }

    @Test("A mark whose report is gone keeps the anchor the stickiness rule falls back to (the last report with a tier generated no later)")
    func fallbackAnchorIsKept() {
        let early = Self.report(generatedAt: Self.daysAgo(40), enriched: true)
        let later = Self.report(generatedAt: Self.daysAgo(20), enriched: true, model: "9.9.9")
        let rows = [(Self.daysAgo(40), Self.encoded(early)), (Self.daysAgo(20), Self.encoded(later))]
        let marks = [Self.mark(Self.daysAgo(30))]
        #expect(Self.reports(rows, marks: marks).isEmpty, "the fallback anchor (early) and the latest (later) both stay")
        let before = Self.readers(rows, marks: marks, new: [])
        #expect(before.anchor == early)
    }

    @Test("The order is the readers' one: by generation time (within 1 ms the same), an enriched report after its core, then recording time, then position; the mark is the earliest that decodes")
    func orderAndMark() {
        let core = Self.report(enriched: false)
        let enriched = Self.report(generatedAt: Self.generation.addingTimeInterval(0.0004), enriched: true)
        let newer = Self.report(generatedAt: Self.generation.addingTimeInterval(5), enriched: false)
        let events = [
            (recordedAt: Self.daysAgo(10), detail: Self.encoded(newer)), (recordedAt: Self.daysAgo(20), detail: Self.encoded(enriched)),
            (recordedAt: Self.daysAgo(30), detail: Self.encoded(core)), (recordedAt: Self.daysAgo(5), detail: Data("x".utf8)),
        ]
        let ordered = DailyReportOrder.ordered(events)
        #expect(ordered.entries.map(\.position) == [2, 1, 0])
        #expect(ordered.undecodable.map(\.position) == [3])
        let marks = [
            (recordedAt: Self.daysAgo(3), detail: Self.mark(Self.daysAgo(3)).detail), (recordedAt: Self.daysAgo(8), detail: Data("x".utf8)),
            (recordedAt: Self.daysAgo(5), detail: Self.mark(Self.generation, tier: .go).detail),
        ]
        #expect(DailyReportOrder.shownMark(marks) == ReportShown(reportGeneratedAt: Self.generation, displayTier: .go))
    }

    @Test("Batches: sorted, at most the size each, every cycle once")
    func batches() {
        let ids: Set<String> = Set((0..<450).map { "c\($0)" })
        let batches = SupersededEvents.batches(ids, size: 200)
        #expect(batches.map(\.count) == [200, 200, 50])
        #expect(batches.joined().map { $0 } == ids.sorted())
        #expect(SupersededEvents.batches([], size: 200).isEmpty)
        #expect(SupersededEvents.batches(["a", "b"], size: 0) == [["a"], ["b"]])
    }

    // MARK: - Properties over random cycles

    /// SplitMix64, so the random cycles are the same on every run and platform.
    struct Generator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        mutating func below(_ bound: Int) -> Int {
            Int(next() % UInt64(bound))
        }
    }

    @Test("Random engineRun histories: the readers' answers (the newest usable output, and the newest recorded since any moment) are the same after the prune, and a second prune removes nothing")
    func engineRunProperty() {
        var random = Generator(state: 20_261_109)
        var removedRows = 0
        defer { #expect(removedRows > 200, "the random histories exercise the prune: \(removedRows) rows removed") }
        for _ in 0..<400 {
            var rows: [(Date, Data)] = []
            var day = 60.0
            for _ in 0..<(1 + random.below(7)) {
                day -= Double(random.below(4)) * 3.5
                let detail: Data
                switch random.below(8) {
                case 0: detail = Self.garbage
                case 1: detail = Self.run("other")
                default: detail = Self.run("c1", day: random.below(3))
                }
                rows.append((Self.daysAgo(max(0, day)), detail))
            }
            rows.sort { $0.0 < $1.0 }
            let removed = Self.engineRuns(rows).removed
            removedRows += removed.count
            let kept = Self.removing(removed, from: rows)
            func newestUsable(_ rows: [(Date, Data)], since: Date) -> Data? {
                rows.reversed().first { $0.0 >= since && (try? JSONDecoder().decode(DailyEngineOutput.self, from: $0.1))?.cycleID == CycleID("c1") }?.1
            }
            for since in [Date.distantPast, Self.daysAgo(30), Self.daysAgo(10), Self.cutoff, Self.daysAgo(1)] {
                #expect(newestUsable(rows, since: since) == newestUsable(kept, since: since), "\(rows.map(\.0)) since \(since)")
            }
            #expect(Self.engineRuns(kept).removed.isEmpty, "idempotent")
        }
    }

    @Test("Random report histories: the latest report, the mark's anchor and the stickiness rule's answer for new reports are the same after the prune, and a second prune removes nothing")
    func reportProperty() {
        var random = Generator(state: 9_112_026)
        var removedRows = 0
        var anchorsApart = 0
        defer {
            #expect(removedRows > 200, "the random histories exercise the prune: \(removedRows) rows removed")
            #expect(anchorsApart > 20, "and the anchor rule: \(anchorsApart) cycles keep an anchor besides their latest")
        }
        let generations = [Self.daysAgo(40), Self.daysAgo(30), Self.daysAgo(12), Self.daysAgo(3)]
        let models = [ModelEngine.version, "9.9.9"]
        let tiers: [StatusTier?] = [.steady, .go, nil]
        for _ in 0..<400 {
            var rows: [(Date, Data)] = []
            for _ in 0..<(1 + random.below(6)) {
                let generatedAt = generations[random.below(generations.count)]
                let report = Self.report(
                    generatedAt: generatedAt, enriched: random.below(2) == 0, tier: tiers[random.below(tiers.count)],
                    model: models[random.below(models.count)], notes: random.below(3)
                )
                let recordedAt = generatedAt.addingTimeInterval(Double(random.below(3)) * 3_600)
                rows.append((recordedAt, random.below(12) == 0 ? Data("{".utf8) : Self.encoded(report)))
            }
            rows.sort { $0.0 < $1.0 }
            let marks = random.below(3) == 0 ? [] : [Self.mark(generations[random.below(generations.count)])]
            let removed = Self.reports(rows, marks: marks)
            let kept = Self.removing(removed, from: rows)
            let new = [
                Self.report(generatedAt: Self.daysAgo(0.2), enriched: false, tier: .recover),
                Self.report(generatedAt: Self.daysAgo(0.2), enriched: true, tier: .steady, model: "9.9.9"),
            ]
            let before = Self.readers(rows, marks: marks, new: new)
            let after = Self.readers(kept, marks: marks, new: new)
            removedRows += removed.count
            if let anchor = before.anchor, anchor != before.latest, !removed.isEmpty { anchorsApart += 1 }
            #expect(before.latest == after.latest)
            #expect(before.anchor == after.anchor)
            #expect(before.resolved == after.resolved)
            #expect(Self.reports(kept, marks: marks).isEmpty, "idempotent")
        }
    }
}
