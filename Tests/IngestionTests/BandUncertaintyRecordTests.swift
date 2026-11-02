import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// RD-1 through a real store: the engine service records the target day's band shadow beside its `engineRun` (same run, same
/// `recordedAt`), on a full replay and on a one-day advance, and the issued-readiness record carries the shadow of the run behind
/// its engine facts, never another run's. Shadow only: the engine's outputs and the record's other fields are unchanged.
/// Builds a `ModelContainer` per test, so the suite runs serially.
@Suite("RD-1 band shadow: recorded with the target's engineRun, carried by the issued-readiness record", .serialized)
struct BandUncertaintyRecordTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// `count` consecutive days whose HRV varies (so the band has a spread) and dips over the last week.
    private func days(_ count: Int) -> EngineFixtures.DaySet {
        var set = EngineFixtures.consecutiveDays(count)
        for day in 0..<count {
            let dip = day >= count - 7 ? 0.8 : 1.0
            set.recoveries[CycleID("\(day + 1)")] = EngineFixtures.recovery(day: day, hrv: (55 + Double((day * 7) % 11)) * dip)
        }
        return set
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func shadows(_ store: VitalsStore) async throws -> [(cycleID: String, at: Date, shadow: SWCBandUncertainty.Shadow)] {
        try await store.events(kind: EngineService.bandUncertaintyEventKind).map {
            ($0.cycleID, $0.recordedAt, try JSONDecoder().decode(SWCBandUncertainty.Shadow.self, from: $0.detail))
        }
    }

    @Test("A full replay and a one-day advance each record the target's shadow with its engineRun; it reproduces the output")
    func recordedWithTheTarget() async throws {
        let store = try makeStore()
        try await ingest(days(60), into: store)
        let service = EngineService(
            store: store, profile: profile, seed: 20_261_102, now: { now }, engine: EngineRunnerDriver(calibrationSimulations: 200)
        )
        let replayed = try #require(try await service.run(upTo: CycleID("60"), forceReplay: false))
        #expect(replayed.band != .unavailable, "premise: the band has a position on day 59")
        let first = try await shadows(store)
        #expect(first.count == 1, "one shadow: the target's, not one per replayed day")
        let shadow = try #require(first.first)
        #expect(shadow.cycleID == "60" && shadow.at == now && shadow.shadow.cycleID == CycleID("60"))
        #expect(shadow.shadow.band == replayed.band && shadow.shadow.sustainedBand == (replayed.sustainedBand ?? replayed.band))
        #expect(shadow.shadow.statistics.weekMean == replayed.swcRolling7Mean && shadow.shadow.statistics.dayIndex == 59)
        #expect(shadow.shadow.method == SWCBandUncertainty.method)
        let runs = try await store.events(kind: EngineService.engineRunEventKind, cycleIDs: ["60"])
        #expect(runs.contains { $0.recordedAt == shadow.at }, "the same run wrote the target's engineRun")

        try await ingest(days(61), into: store)
        let advanced = try #require(try await service.run(upTo: CycleID("61"), forceReplay: false))
        let second = try await shadows(store).filter { $0.cycleID == "61" }
        #expect(second.count == (advanced.band == .unavailable ? 0 : 1))
        if let next = second.first {
            #expect(next.shadow.band == advanced.band && next.shadow.statistics.dayIndex == 60)
        }
    }

    // MARK: - The record

    static let settledAt = Date(timeIntervalSince1970: 1_793_400_000 + 8.5 * 3_600)
    static let drawnAt = settledAt.addingTimeInterval(90)

    static func shadow(within: Double) -> SWCBandUncertainty.Shadow {
        let statistics = SWCBandUncertainty.Statistics(
            dayIndex: 60, bandDay: 60, weekNights: 7, baselineNights: 26, sharedNights: 6, weekMean: 4.1, baselineMean: 4.0,
            baselineSD: 0.12, halfWidthFloor: 0.06, sdMultiplier: 0.5, phi: 0.4, adjacentPairs: 24, differenceVariance: 0.24,
            weekEffectiveNights: 3, baselineEffectiveNights: 11, sdDegreesOfFreedom: 18, sdScale: 0.123
        )
        let rest = (1 - within) / 2
        let vector = SWCBandUncertainty.PositionProbabilities(below: rest, within: within, above: rest)
        return SWCBandUncertainty.Shadow(
            cycleID: CycleID("c1"), statistics: statistics, previous: .initial, settings: .production, daily: vector,
            sustained: vector, band: .above, sustainedBand: .above
        )
    }

    @Test("The record carries the shadow of the run behind its engine facts; another run's shadow is not used")
    func recordCarriesTheSameRun() async throws {
        let store = try makeStore()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let output = DailyEngineOutput(
            cycleID: CycleID("c1"), dayIndex: 60,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: true, swcBand: true),
            labels: [], features: [:], baselineZ: [:], acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false,
            band: .above, sustainedBand: .above, swcRolling7Mean: 4.1, longTermFindings: [], behaviorFindings: [], degradations: []
        )
        let kind = EngineService.bandUncertaintyEventKind
        // An earlier run's shadow, then the run the record's facts come from (engineRun and shadow at one time).
        try await store.appendEvent(
            cycleID: "c1", kind: kind, detail: try encoder.encode(Self.shadow(within: 0.5)), at: Self.settledAt.addingTimeInterval(-600)
        )
        try await store.appendEvent(
            cycleID: "c1", kind: EngineService.engineRunEventKind, detail: try encoder.encode(output), at: Self.settledAt
        )
        try await store.appendEvent(cycleID: "c1", kind: kind, detail: try encoder.encode(Self.shadow(within: 0.25)), at: Self.settledAt)
        let report = IssuedReadinessLogTests.report(tier: .go)
        try await IssuedReadinessLog.markShown(report, at: Self.drawnAt, trigger: "settlement", store: store, admit: { true })
        let record = try #require(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c1")))
        let probabilities = try #require(record.tierProbabilities)
        #expect(probabilities.band == Self.shadow(within: 0.25), "the shadow recorded with the engine facts' run")
        #expect(probabilities.tiers == TierProbabilities.Vector(recover: 0, care: 0.375, steady: 0.25, go: 0.375))
        #expect(record.engine?.recordedAt == Self.settledAt)

        // A cycle whose engine run recorded no shadow (before RD-1, or no band position): the record has none.
        try await store.appendEvent(
            cycleID: "c2", kind: EngineService.engineRunEventKind,
            detail: try encoder.encode(DailyEngineOutput(
                cycleID: CycleID("c2"), dayIndex: 61, activeLayers: output.activeLayers, labels: [], features: [:], baselineZ: [:],
                acute: .none, acuteIsYellow: false, cusumStatistic: 0, cusumIsRed: false, band: .above, sustainedBand: .above,
                swcRolling7Mean: 4.1, longTermFindings: [], behaviorFindings: [], degradations: []
            )),
            at: Self.settledAt
        )
        try await IssuedReadinessLog.markShown(
            IssuedReadinessLogTests.report(cycle: "c2", tier: .go), at: Self.drawnAt, trigger: "settlement", store: store,
            admit: { true }
        )
        let bare = try #require(try await IssuedReadinessLog.record(store: store, cycleID: CycleID("c2")))
        #expect(bare.engine != nil && bare.tierProbabilities == nil)
    }
}
