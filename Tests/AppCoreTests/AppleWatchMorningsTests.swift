import AgeEngine
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// Twenty-one mornings of an Apple Watch-only user through the production pipeline (31 October 2026): the trigger hub, the
/// settlement coordinator with the Apple night reader, the backfill, the age service and the engine (`EngineRunnerDriver`) over
/// one in-memory store, with a fake HealthKit at the boundary (`AppleWatchWorld`). The bugs this guards against only showed
/// across days through the real store, where no unit test looked:
///
/// | Check | Past bug it would have caught |
/// |---|---|
/// | every cycle but the latest is stored closed; every closed row's strain slot carries the day's load (L1) | Apple cycles never closed in the store, so the daytime load never reached the model (`AppleNightAssembler` stamps) |
/// | each trigger reads HealthKit's nights once, 72 hours back; the catch-up only the gap | catch-up re-read every night since the backfill at each settlement |
/// | WHOOP's request budget stays untouched | Apple reads spent WHOOP's 12 a day and cut off catch-up and recovery refetch |
/// | the steps after a settlement run once, also after a background refresh past its time limit | lost follow-up steps after a background timeout (`TriggerHub` follow-up record) |
/// | after the failed morning, a deleted night and the zone change, the engine's state equals a full replay of the same store | a lost "history changed" signal (the snapshot's digest of its rows) |
/// | a night deleted in Health leaves the store, the engine replays from the night before | deleted nights stayed (`VitalsStore.removeAppleNights`) |
/// | after the flight each morning settles that zone's last night, with that zone's 14:00 cutoff | a run that mixed two zones (the calendar adopted in the gate) |
///
/// The scenario: 14 nights in Health at install (Shanghai, UTC+8), then mornings 0–20. Night 3 syncs at noon; night 4's heart
/// rate after the wake comes at 09:30; morning 7's read fails and no other trigger comes that day; the user flies to London
/// (UTC+0) on day 10 and night 10's heart rate syncs only at 16:00; night 13 is deleted in Health on day 15; morning 18's
/// background refresh outlives its time limit. Mornings are foreground triggers (with the backfill the composition root runs
/// after them) unless noted.
@Suite("Apple Watch only: twenty-one mornings through the real store", .serialized)
struct AppleWatchMorningsTests {

    @Test(
        "Twenty-one Apple Watch mornings: cycles close, the load reaches the rows, reads stay bounded, the WHOOP budget stays full, a deleted night leaves, the zone change keeps one zone a run, and the engine equals a full replay",
        .timeLimit(.minutes(3))
    )
    func twentyOneMornings() async throws {
        let phone = try await AppleWatchPhone()
        let sh = AppleWatchPhone.shanghai
        let ln = AppleWatchPhone.london
        func at(_ day: Int, _ hour: Double, _ offset: TimeInterval) -> Date { AppleWatchPhone.at(day: day, hour: hour, offset: offset) }

        // Morning 0, install: the first settlement (catch-up waits for the backfill), the backfill of the 14 nights already in
        // Health, and the re-settlement the backfill asks for.
        await phone.step(
            "morning 0", at: at(0, 8.5, sh),
            results: ["foreground settled night -1", "backfill corrected night -1"], reads: [.recent, .backfill, .recent]
        ) { await phone.foreground($0) }
        try await phone.endOfMorning("morning 0", lastSettledNight: -1)

        // Morning 1: the backfill's one-time revision of its dailies reads no nights.
        await phone.step("morning 1", at: at(1, 8.5, sh), results: ["foreground settled night 0"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 1", lastSettledNight: 0)

        // Morning 2: a background refresh settles; the foreground after it finds the night settled and its steps done.
        await phone.step(
            "morning 2, background", at: at(2, 7 + 55.0 / 60, sh), results: ["backgroundRefresh settled night 1"], reads: [.recent]
        ) { hub in #expect(await hub.backgroundRefresh()) }
        await phone.step("morning 2", at: at(2, 8.5, sh), results: ["foreground alreadySettled night 1"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 2", lastSettledNight: 1)

        await phone.step("morning 3", at: at(3, 8.5, sh), results: ["foreground settled night 2"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 3", lastSettledNight: 2)

        // Morning 4: night 3 is not in Health yet at 08:30; the Watch syncs it at noon.
        await phone.step("morning 4", at: at(4, 8.5, sh), results: ["foreground alreadySettled night 2"], reads: [.recent]) {
            await phone.foreground($0)
        }
        await phone.step("morning 4, after the sync", at: at(4, 12.5, sh), results: ["foreground settled night 3"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.expectIncrementalEqualsFullReplay("morning 4")
        try await phone.endOfMorning("morning 4", lastSettledNight: 3)

        // Morning 5: night 4 is in Health but its heart rate after the wake comes at 09:30: wait, then settle.
        await phone.step("morning 5", at: at(5, 8.5, sh), results: ["foreground pending"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.expectIncrementalEqualsFullReplay("morning 5, pending")
        await phone.step("morning 5, after the sync", at: at(5, 10, sh), results: ["foreground settled night 4"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 5", lastSettledNight: 4)

        await phone.step("morning 6", at: at(6, 8.5, sh), results: ["foreground settled night 5"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 6", lastSettledNight: 5)

        // Morning 7: the night read fails, and nothing else triggers that day.
        await phone.world.failNextNightRead()
        await phone.step("morning 7", at: at(7, 8.5, sh), results: ["foreground noData"], reads: [.failed]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 7", lastSettledNight: 5)

        // Morning 8: night 5's cycle is still open in the store and night 6 was never settled. The catch-up reads from the last
        // closed cycle (night 4's) only, closes night 5's cycle and aggregates its day, which no settlement had as "yesterday".
        let dailyReadsBefore = await phone.world.dailyReads.count
        let night4 = try #require(phone.world.night(4))
        await phone.step(
            "morning 8", at: at(8, 8.5, sh), results: ["foreground settled night 7"], reads: [.recent, .since(night4.onset)]
        ) { await phone.foreground($0) }
        let dailiesRead = await phone.world.dailyReads.dropFirst(dailyReadsBefore)
        #expect(
            Set(dailiesRead) == Set([5, 6].compactMap { phone.world.cycleID(ofNight: $0) }),
            "morning 8: the days of nights 5 (catch-up) and 6 (yesterday) are read: \(dailiesRead.map { phone.nightName($0) })"
        )
        try await phone.expectIncrementalEqualsFullReplay("morning 8, after the failed morning")
        try await phone.endOfMorning("morning 8", lastSettledNight: 7)

        await phone.step("morning 9", at: at(9, 8.5, sh), results: ["foreground settled night 8"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 9", lastSettledNight: 8)
        await phone.step("morning 10", at: at(10, 8.5, sh), results: ["foreground settled night 9"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 10", lastSettledNight: 9)

        // The flight: London's calendar is adopted in the gate's exclusive section, then a new generation is built.
        try await phone.adoptZone(ln, at: at(10, 20, ln))

        // Morning 11, London: night 10's heart rate after the wake syncs at 16:00. London's 14:00 cutoff (Shanghai's had passed
        // before the wake, so a run on the old calendar would settle provisionally at 08:30).
        await phone.step("morning 11", at: at(11, 8.5, ln), results: ["foreground pending"], reads: [.recent]) {
            await phone.foreground($0)
        }
        await phone.step(
            "morning 11, past 14:00", at: at(11, 15, ln), results: ["foreground provisional night 10"], reads: [.recent]
        ) { await phone.foreground($0) }
        await phone.step("morning 11, synced", at: at(11, 17, ln), results: ["foreground settled night 10"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.expectIncrementalEqualsFullReplay("morning 11, after the zone change")
        try await phone.endOfMorning("morning 11", lastSettledNight: 10)

        for day in 12...15 {
            await phone.step("morning \(day)", at: at(day, 8.5, ln), results: ["foreground settled night \(day - 1)"], reads: [.recent]) {
                await phone.foreground($0)
            }
            try await phone.endOfMorning("morning \(day)", lastSettledNight: day - 1)
        }

        // Morning 16: night 13 was deleted in Health on day 15. It leaves the store with what was stored from it; night 12's
        // cycle now closes at night 14 and the engine replays from it.
        let replaysBefore = try await phone.store.events(kind: EngineService.replayEventKind).count
        await phone.step("morning 16", at: at(16, 8.5, ln), results: ["foreground settled night 15"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.expectNightDeleted(13, replaysBefore: replaysBefore)
        try await phone.expectIncrementalEqualsFullReplay("morning 16, after the deleted night")
        try await phone.endOfMorning("morning 16", lastSettledNight: 15)

        await phone.step("morning 17", at: at(17, 8.5, ln), results: ["foreground settled night 16"], reads: [.recent]) {
            await phone.foreground($0)
        }
        try await phone.endOfMorning("morning 17", lastSettledNight: 16)

        // Morning 18: the background refresh gives up after 0.05 s while its night read takes 0.3 s; the settlement goes on and
        // writes its row, but the steps after it did not run. The foreground runs them, once.
        await phone.world.delayNextNightRead(by: .milliseconds(300))
        let backgroundOutcomes = phone.log.all.count
        await phone.step(
            "morning 18, background past its limit", at: at(18, 7.75, ln),
            results: ["backgroundRefresh settled night 17"], reads: [.recent], followUps: 0
        ) { hub in
            #expect(await hub.backgroundRefresh(timeout: 0.05) == false)
            #expect(await phone.waitForOutcomes(count: backgroundOutcomes + 1), "the settlement goes on after the handler gave up")
        }
        #expect(phone.followUpRecord == phone.world.cycleID(ofNight: 16)?.rawValue, "morning 18: night 17's steps did not run yet")
        await phone.step(
            "morning 18", at: at(18, 8.5, ln), results: ["foreground alreadySettled night 17"], reads: [.recent], followUps: 1
        ) { await phone.foreground($0) }
        try await phone.expectIncrementalEqualsFullReplay("morning 18")
        try await phone.endOfMorning("morning 18", lastSettledNight: 17)

        for day in 19...20 {
            await phone.step("morning \(day)", at: at(day, 8.5, ln), results: ["foreground settled night \(day - 1)"], reads: [.recent]) {
                await phone.foreground($0)
            }
            try await phone.endOfMorning("morning \(day)", lastSettledNight: day - 1)
        }
        try await phone.expectIncrementalEqualsFullReplay("morning 20")
        try await phone.expectFinalState()
    }
}

// MARK: - The phone

/// The hub's answers from the coordinator, in order, across generations.
final class SettlementLog: Sendable {
    struct Entry: Sendable, Equatable {
        let trigger: SettlementTrigger
        let result: SettlementResult
    }

    private let entries = Mutex<[Entry]>([])

    var all: [Entry] { entries.withLock { $0 } }

    func append(_ entry: Entry) {
        entries.withLock { $0.append(entry) }
    }
}

/// The production coordinator behind the hub, every answer written down.
struct RecordingSettlement: SettlementPerforming {
    let coordinator: SettlementCoordinator
    let log: SettlementLog

    func settle(trigger: SettlementTrigger) async -> SettlementResult {
        let result = await coordinator.settle(trigger: trigger)
        log.append(SettlementLog.Entry(trigger: trigger, result: result))
        return result
    }

    func rerunEngineForLatestSettlement() async {
        await coordinator.rerunEngineForLatestSettlement()
    }
}

/// One Apple Watch-only phone (the public build): the store, scene service and HealthKit source of `SceneServiceTests.Harness`,
/// the production backfill, and per generation the engine, age service, settlement coordinator (with the Apple night reader, no
/// WHOOP budget store or traffic governor, as the composition root wires it for Apple Watch) and trigger hub behind one pipeline
/// gate. The night source, the day aggregates and the clock are the fakes'.
final class AppleWatchPhone {

    struct Generation {
        let engine: EngineService
        let coordinator: SettlementCoordinator
        let hub: TriggerHub
    }

    /// What a night read asked for.
    enum NightReadKind: Equatable, CustomStringConvertible {
        /// The daily re-read of the last 72 hours (`AppleNightlyReader.recentWindow`).
        case recent
        /// The first launch's 90 days (`BackfillPlanner.windowDays`).
        case backfill
        /// A read that threw.
        case failed
        /// From this instant to the read's time (the catch-up).
        case since(Date)

        var description: String {
            switch self {
            case .recent: "recent"
            case .backfill: "backfill"
            case .failed: "failed"
            case .since(let date): "since \(date.formatted(.iso8601))"
            }
        }
    }

    static let profile = UserProfile(sex: .male, ageYears: 41, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let seed: UInt64 = 20_261_031
    static let calibrationSimulations = 200
    static let shanghai: TimeInterval = 8 * 3_600
    static let london: TimeInterval = 0
    /// The nights in the scenario: 14 before the install (−14…−1) and one before each morning 1…20.
    static let nightRange = -14...19

    let scene: SceneServiceTests.Harness
    let world: AppleWatchWorld
    let backfill: BackfillService
    let lifeTable: LifeTable
    let gate: PipelineGate
    /// The App Group defaults holding the hub's follow-up record (`AppCoreConstants.Pipeline.followUpsDoneDefaultsKey`).
    let followUps: SharedDefaults
    /// Runs of the steps after a settlement: the late fill is the last step but one.
    let lateFills: CallCounter
    let log: SettlementLog
    private(set) var generation: Generation

    var store: VitalsStore { scene.store }
    var clock: TestClock { scene.clock }

    init() async throws {
        let scene = try await SceneServiceTests.Harness(now: Self.at(day: 0, hour: 8.5, offset: Self.shanghai))
        let world = AppleWatchWorld(nights: Self.schedule(), now: scene.clock.closure)
        let backfill = BackfillService(
            whoop: AppleNightlyReader(health: world, store: scene.store, now: scene.clock.closure), store: scene.store, health: world,
            now: scene.clock.closure
        )
        let lifeTable = try LifeTable.bundled(region: "US")
        let gate = PipelineGate()
        let followUps = makeDefaults()
        let lateFills = CallCounter()
        let log = SettlementLog()
        self.scene = scene
        self.world = world
        self.backfill = backfill
        self.lifeTable = lifeTable
        self.gate = gate
        self.followUps = followUps
        self.lateFills = lateFills
        self.log = log
        generation = Self.makeGeneration(
            calendar: Calendar.deterministic(offset: Self.shanghai), scene: scene, world: world, backfill: backfill,
            lifeTable: lifeTable, gate: gate, followUps: followUps, lateFills: lateFills, log: log
        )
    }

    // MARK: Time and the schedule

    /// `hour` o'clock on day `day` (day 0 = 1 March 2026) in the zone `offset` seconds east of UTC.
    static func at(day: Int, hour: Double, offset: TimeInterval) -> Date {
        Fixture.day0.addingTimeInterval(Fixture.offset - offset + Double(day) * 86_400 + hour * 3_600)
    }

    static func zone(ofNight index: Int) -> TimeInterval { index <= 9 ? shanghai : london }

    private static func mod(_ value: Int, _ divisor: Int) -> Int { ((value % divisor) + divisor) % divisor }

    /// Bedtime 22:45–23:15 local, 7.5–8.25 hours asleep; the Watch syncs 20 minutes after the wake, except for the four nights
    /// of the scenario (type doc of `AppleWatchMorningsTests`).
    static func schedule() -> [AppleWatchWorld.Night] {
        let shifts: [Double] = [0, 0.25, -0.25]
        return nightRange.map { (index: Int) -> AppleWatchWorld.Night in
            let offset = zone(ofNight: index)
            let onset = at(day: index, hour: 23 + shifts[mod(index, 3)], offset: offset)
            let wake = onset.addingTimeInterval((7.5 + 0.25 * Double(mod(index, 4))) * 3_600)
            let synced = wake.addingTimeInterval(20 * 60)
            var visibleAt = synced
            var syncedAt = synced
            var deletedAt: Date?
            switch index {
            case 3:
                // The Watch syncs the whole night at noon.
                visibleAt = at(day: 4, hour: 12, offset: shanghai)
                syncedAt = visibleAt
            case 4:
                syncedAt = at(day: 5, hour: 9.5, offset: shanghai)
            case 10:
                syncedAt = at(day: 11, hour: 16, offset: london)
            case 13:
                deletedAt = at(day: 15, hour: 12, offset: london)
            default:
                break
            }
            return AppleWatchWorld.Night(
                index: index, offset: offset, onset: onset, wake: wake, visibleAt: visibleAt, syncedAt: syncedAt, deletedAt: deletedAt
            )
        }
    }

    /// `aw-yyyy-MM-dd` for the night that begins on day `day`, worked out from the date alone (not with the anchor-day rule the
    /// production uses), so a night filed under another zone's day shows.
    static func expectedCycleID(night day: Int) -> CycleID {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        // 1 March 2026, 12:00 UTC.
        let noon = Date(timeIntervalSince1970: 1_772_366_400 + Double(day) * 86_400)
        let parts = utc.dateComponents([.year, .month, .day], from: noon)
        func twoDigits(_ value: Int?) -> String {
            let text = String(value ?? 0)
            return text.count < 2 ? "0" + text : text
        }
        return CycleID("aw-\(parts.year ?? 0)-\(twoDigits(parts.month))-\(twoDigits(parts.day))")
    }

    // MARK: Generations

    private static func makeGeneration(
        calendar: Calendar, scene: SceneServiceTests.Harness, world: AppleWatchWorld, backfill: BackfillService,
        lifeTable: LifeTable, gate: PipelineGate, followUps: SharedDefaults, lateFills: CallCounter, log: SettlementLog
    ) -> Generation {
        let store = scene.store
        let now = scene.clock.closure
        let engine = EngineService(
            store: store, profile: profile, seed: seed, now: now, engine: EngineRunnerDriver(calibrationSimulations: calibrationSimulations)
        )
        let age = AgeService(
            store: store, profile: profile, settings: ProfileSettings(), lifeTable: lifeTable, health: world, calendar: calendar
        )
        let coordinator = SettlementCoordinator(
            whoop: AppleNightlyReader(health: world, store: store, now: now), store: store, health: world, engine: engine, age: age,
            budgetStore: nil, backfill: backfill, traffic: nil, now: now, calendar: calendar
        )
        let hub = TriggerHub(
            coordinator: RecordingSettlement(coordinator: coordinator, log: log), scene: scene.service, health: scene.health,
            now: now,
            backfill: { await backfill.run(engine: engine) },
            lateOutcomes: { lateFills.increment() },
            gate: gate, nightSource: .appleWatch, followUps: followUps
        )
        return Generation(engine: engine, coordinator: coordinator, hub: hub)
    }

    /// A time-zone change with the process alive, as `AppEnvironment+TimeZone.swift` does it: the scene, its reload budget and
    /// HealthKit adopt the new calendar inside the gate's exclusive section, then a new generation is built on it.
    func adoptZone(_ offset: TimeInterval, at instant: Date) async throws {
        clock.set(instant)
        let calendar = Calendar.deterministic(offset: offset)
        let service = scene.service
        let budget = scene.budget
        let health = scene.health
        try await gate.performLocalMaintenance {
            await service.adopt(calendar: calendar)
            await budget.adopt(calendar: calendar)
            await health.adopt(calendar: calendar)
        }
        generation = Self.makeGeneration(
            calendar: calendar, scene: scene, world: world, backfill: backfill, lifeTable: lifeTable, gate: gate,
            followUps: followUps, lateFills: lateFills, log: log
        )
    }

    // MARK: Triggers

    /// Trigger 2, then the backfill the composition root starts after it a minute later (`AppEnvironment.startBackfill`).
    func foreground(_ hub: TriggerHub) async {
        await hub.appBecameActive()
        clock.advance(by: 60)
        await hub.continueBackfill()
    }

    /// One trigger at `instant`: what the coordinator answered (`results`, as `describe` writes them), the night reads it made,
    /// that WHOOP's request budget is untouched, and how many times the steps after a settlement ran (`followUps`; default: once
    /// per result that wrote a settlement).
    func step(
        _ label: String, at instant: Date, results expected: [String], reads expectedReads: [NightReadKind], followUps: Int? = nil,
        _ body: (TriggerHub) async -> Void
    ) async {
        clock.set(instant)
        let outcomesBefore = log.all.count
        let readsBefore = await world.nightReads.count
        let fillsBefore = lateFills.count
        await body(generation.hub)
        let outcomes = Array(log.all.dropFirst(outcomesBefore))
        #expect(outcomes.map(describe) == expected, "\(label): settlement results")
        let reads = Array(await world.nightReads.dropFirst(readsBefore))
        #expect(reads.map(kind) == expectedReads, "\(label): HealthKit night reads")
        let budget = await generation.coordinator.requestBudget(at: clock.now)
        #expect(
            budget.requests == 0 && budget.recoveryRefetches == 0,
            "\(label): Apple Watch reads counted against WHOOP's budget (\(budget.requests) requests, \(budget.recoveryRefetches) refetches)"
        )
        let written = outcomes.filter { Self.writesSettlement($0.result) }.count
        #expect(lateFills.count - fillsBefore == followUps ?? written, "\(label): runs of the steps after the settlement")
    }

    /// Waits (at most 5 s) until the coordinator has answered `count` times in all.
    func waitForOutcomes(count: Int) async -> Bool {
        for _ in 0..<500 {
            if log.all.count >= count { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return log.all.count >= count
    }

    var followUpRecord: String? {
        followUps.defaults.string(forKey: AppCoreConstants.Pipeline.followUpsDoneDefaultsKey)
    }

    static func writesSettlement(_ result: SettlementResult) -> Bool {
        switch result {
        case .settled, .provisional, .corrected: true
        case .alreadySettled, .pending, .noData, .needsReauthorization, .rateLimited: false
        }
    }

    func nightName(_ cycleID: CycleID) -> String {
        world.index(of: cycleID).map { "night \($0)" } ?? cycleID.rawValue
    }

    func describe(_ entry: SettlementLog.Entry) -> String {
        let trigger = entry.trigger.rawValue
        switch entry.result {
        case .settled(let id): return "\(trigger) settled \(nightName(id))"
        case .alreadySettled(let id): return "\(trigger) alreadySettled \(nightName(id))"
        case .provisional(let id): return "\(trigger) provisional \(nightName(id))"
        case .corrected(let id): return "\(trigger) corrected \(nightName(id))"
        case .pending: return "\(trigger) pending"
        case .noData: return "\(trigger) noData"
        case .needsReauthorization: return "\(trigger) needsReauthorization"
        case .rateLimited: return "\(trigger) rateLimited"
        }
    }

    func kind(_ read: AppleWatchWorld.NightRead) -> NightReadKind {
        if read.failed { return .failed }
        let back = read.now.timeIntervalSince(read.from)
        if read.to == read.now, back == AppleNightlyReader.recentWindow { return .recent }
        if read.to == read.now, back == TimeInterval(BackfillPlanner.windowDays) * 86_400 { return .backfill }
        return .since(read.from)
    }

    // MARK: Checks through the store

    /// The rows the engine builds from the store (no labels; the strain slot and the placeholders are what is checked).
    func storedRows() async throws -> [FeatureRow] {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let dailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        return FeatureRowBuilder.rows(
            cycles: cycles, sleeps: try await store.sleeps(from: .distantPast, to: .distantFuture),
            recoveries: try await store.recoveries(forCycles: cycles.map(\.cycleID)),
            appleDailies: Dictionary(dailies.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, newer in newer }), labels: [:]
        )
    }

    /// After a morning's last trigger: every cycle but the latest is stored closed and its row carries the day's load in the
    /// strain slot (L1); the steps after the latest settlement have run.
    func endOfMorning(_ label: String, lastSettledNight: Int) async throws {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let open = cycles.dropLast().filter { $0.end == nil }.map { nightName($0.cycleID) }
        #expect(open.isEmpty, "\(label): cycles stored open before the latest: \(open)")
        #expect(cycles.last?.end == nil, "\(label): the latest cycle is open")
        let rows = try await storedRows()
        for cycle in cycles where cycle.end != nil {
            guard let index = world.index(of: cycle.cycleID) else {
                Issue.record("\(label): a cycle that is not in the schedule: \(cycle.cycleID.rawValue)")
                continue
            }
            let strain = rows.first { $0.cycleID == cycle.cycleID }?.strain
            #expect(
                strain == AppleWatchWorld.daytimeLoad(night: index),
                "\(label): night \(index)'s row carries \(String(describing: strain)) in its strain slot, not the day's load"
            )
        }
        #expect(
            followUpRecord == world.cycleID(ofNight: lastSettledNight)?.rawValue,
            "\(label): the steps after night \(lastSettledNight)'s settlement ran to the end"
        )
    }

    /// The engine's stored state equals a full replay of a copy of the store (no snapshot) up to the same cycle, byte for byte.
    func expectIncrementalEqualsFullReplay(_ label: String) async throws {
        let stored = try #require(try await store.loadEngineSnapshot(), "\(label): no engine snapshot")
        let target = try #require(try JSONDecoder().decode(EngineSnapshot.self, from: stored.data).lastCycleID)
        let copy = try Fixture.makeStore()
        _ = try await copy.importEnvelope(try await store.exportEnvelope())
        let engine = EngineService(
            store: copy, profile: Self.profile, seed: Self.seed, now: clock.closure,
            engine: EngineRunnerDriver(calibrationSimulations: Self.calibrationSimulations)
        )
        _ = try await engine.run(upTo: target, forceReplay: false)
        let full = try await copy.loadEngineSnapshot()?.data
        #expect(full == stored.data, "\(label): the engine's state up to \(nightName(target)) differs from a full replay of the same store")
    }

    /// Night `index`, deleted in Health, has left the store with its cycle, recovery, sleeps, day and settlement; the night
    /// before closes at the night after; the morning's engine run recomputed from the night before.
    func expectNightDeleted(_ index: Int, replaysBefore: Int) async throws {
        let deleted = try #require(world.cycleID(ofNight: index))
        let before = try #require(world.cycleID(ofNight: index - 1))
        let after = try #require(world.night(index + 1))
        #expect(!(try await store.appleNights(from: .distantPast, to: .distantFuture)).contains { $0.cycleID == deleted })
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(!cycles.contains { $0.cycleID == deleted }, "the deleted night's cycle left the store")
        #expect(cycles.first { $0.cycleID == before }?.end == after.onset, "night \(index - 1)'s cycle now closes at night \(index + 1)")
        #expect(try await store.recovery(forCycle: deleted) == nil)
        #expect(try await store.settlement(forCycle: deleted) == nil)
        #expect(!(try await store.sleeps(from: .distantPast, to: .distantFuture)).contains { $0.sleepID.rawValue.hasPrefix(deleted.rawValue + "-") })
        #expect(!(try await store.appleDailies(from: .distantPast, to: .distantFuture)).contains { $0.cycleID == deleted })

        let rows = try await storedRows()
        let restampedRow = try #require(rows.firstIndex { $0.cycleID == before })
        let replays = try await store.events(kind: EngineService.replayEventKind).dropFirst(replaysBefore)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
        #expect(replays.count == 1, "one engine run this morning, and not a plain advance: \(replays)")
        if let replay = replays.last {
            #expect(replay.from <= restampedRow, "the engine recomputed from night \(index - 1)'s row (\(restampedRow)) or earlier: \(replay)")
            #expect(replay.to == rows.count - 1)
        }
    }

    /// After the last morning: the nights and cycles are each night's own local day in its own zone (no day lost or doubled across
    /// the flight); the only placeholder row is the deleted night's; the first London nights carry TRAVEL; every closed cycle has
    /// its day; every morning but the failed one settled, finally.
    func expectFinalState() async throws {
        let kept = Self.nightRange.filter { $0 != 13 }
        let expectedIDs = kept.map(Self.expectedCycleID(night:))
        let nights = try await store.appleNights(from: .distantPast, to: .distantFuture)
        #expect(nights.map(\.cycleID) == expectedIDs, "each night filed under its own local day")
        #expect(nights.map(\.main.timezoneOffset) == kept.map(Self.zone(ofNight:)))
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.map(\.cycleID) == expectedIDs)
        #expect(cycles.map(\.timezoneOffset) == kept.map(Self.zone(ofNight:)), "each cycle in the zone of its night")

        let rows = try await storedRows()
        let placeholders = rows.map(\.cycleID.rawValue).filter { $0.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) }
        #expect(placeholders == ["missing-2026-03-14"], "the flight adds no placeholder row; the deleted night 13 leaves one")

        func labels(_ index: Int) async throws -> [String]? {
            guard let id = world.cycleID(ofNight: index) else { return nil }
            return try await store.settlement(forCycle: id)?.contextLabels
        }
        #expect(try await labels(9)?.contains("TRAVEL") == false, "night 9, the last in Shanghai")
        #expect(try await labels(10)?.contains("TRAVEL") == true, "night 10, the first in London: 8 zones west")
        #expect(try await labels(14)?.contains("TRAVEL") == false, "4 days of TRAVEL for 8 zones west are over by night 14")

        let dailies = Set(try await store.appleDailies(from: .distantPast, to: .distantFuture).map(\.cycleID))
        let closed = cycles.filter { $0.end != nil }.map(\.cycleID)
        #expect(Set(closed) == dailies, "every closed cycle has its day, and only those")

        let settled = (-1...19).filter { $0 != 6 && $0 != 13 }.compactMap { world.cycleID(ofNight: $0) }
        let settlements = try await store.settlements(from: .distantPast, to: .distantFuture)
        #expect(Set(settlements.map(\.cycleID)) == Set(settled.map(\.rawValue)), "night 6 (failed morning) and 13 (deleted) have none")
        #expect(settlements.allSatisfy { !$0.isProvisional }, "night 10's provisional settlement was made final")
    }
}
