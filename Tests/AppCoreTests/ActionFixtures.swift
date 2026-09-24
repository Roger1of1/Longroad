import ActionEngine
import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import Synchronization
import VitalsCore
@testable import AppCore

/// 动作接线测试的库夹具（阶段 4b Task 16）。时刻都在 `Fixture` 的 +08:00 日历上。
///
/// 第 d 天 = 周期 `"c<d>"`：第 d − 1 天 `bedHour` 点入睡（缺省 23:00，≥ 24 即次日凌晨）的主睡眠 `"s<d>"`（在床 8 h、TST 7 h、
/// 睡眠需求 7 h 15 min、已打分）开始，周期长 24 h（最后一天开放）、没有 strain；recovery 已打分（HRV 60、RHR 50）；
/// 自己白天的 Apple 日聚合（起床起 16 h，8,000 步——是第 d + 1 天的「昨日步数」）；第 d 天 07:30 结算；同一时刻一条 `engineRun`
///（各层全开、带内、无急性、ln rMSSD 偏离 0.02、无发现）。引擎行下标 = d − 第一天。
enum ActionFixtures {

    static let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let allLayers = ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: true, behavior: true, swcBand: true)

    /// 一天的草稿；缺省即「平常日」。
    struct Day {
        var bedHour: Double = 23
        var inBedHours: Double = 8
        var tst: TimeInterval? = 7 * 3_600
        var need: TimeInterval? = 7.25 * 3_600
        /// 本周期自己白天的 strain（第 d + 1 天的「前一白天」）。缺省没有：常数 strain 会让「前两日 ≥ P90」天天成立（D）。
        var strain: Double?
        /// 本周期自己白天的步数（第 d + 1 天的「昨日步数」）。
        var steps: Double? = 8_000
        var isProvisional = false
        var labels: Set<ContextLabel> = []
        var yellow = false
        var red = false
        var band: BandPosition = .within
        var deviation: Double? = 0.02
        var kiviniemi = false
        var stepsDecline = false
        var longTermFindings: [LongTermFinding] = []
        var layers: ActiveLayers = ActionFixtures.allLayers
        var settledHour: Double = 7.5
        /// 修订号（秒）：加到周期、睡眠、recovery 的 `updatedAt` 上——同一天再写一次（修正）时让库按「来源更新」覆盖。
        var revision: TimeInterval = 0
        /// 写不写 `engineRun`、结算。
        var engine = true
        var settle = true
    }

    static func cycleID(_ day: Int) -> String { "c\(day)" }

    /// 第 `day` 天周期（第 day − 1 天 `bedHour` 入睡起）。
    static func cycle(_ day: Int, draft: Day, isOpen: Bool) -> CycleRecord {
        let start = Fixture.at(day: day - 1, hour: draft.bedHour)
        return CycleRecord(
            cycleID: CycleID(cycleID(day)), start: start, end: isOpen ? nil : start.addingTimeInterval(24 * 3_600),
            timezoneOffset: Fixture.offset, strain: draft.strain, scoreState: .scored,
            updatedAt: start.addingTimeInterval((isOpen ? 0 : 24 * 3_600) + draft.revision)
        )
    }

    static func sleep(_ day: Int, draft: Day) -> SleepRecord {
        let start = Fixture.at(day: day - 1, hour: draft.bedHour)
        let end = start.addingTimeInterval(draft.inBedHours * 3_600)
        return SleepRecord(
            sleepID: SleepID("s\(day)"), start: start, end: end, timezoneOffset: Fixture.offset, isNap: false,
            scoreState: draft.tst == nil ? .pendingScore : .scored, totalSleepTime: draft.tst, remTime: nil, slowWaveTime: nil,
            awakeTime: nil, respiratoryRate: nil, sleepNeeded: draft.need, updatedAt: end.addingTimeInterval(draft.revision)
        )
    }

    static func output(_ day: Int, dayIndex: Int, draft: Day) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID(cycleID(day)), dayIndex: dayIndex, activeLayers: draft.layers, labels: draft.labels,
            features: draft.deviation.map {
                [.lnRMSSD: FeatureDailyOutput(
                    level: 4.1, levelInterval: 4.0...4.2, deviationFromLevel: $0, standardizedInnovation: nil, logPredictiveDensity: nil
                )]
            } ?? [:],
            baselineZ: [:], acute: draft.yellow ? .illnessCandidate : .none, acuteIsYellow: draft.yellow,
            cusumStatistic: draft.red ? 6 : 0, cusumIsRed: draft.red, band: draft.band, kiviniemiTrigger: draft.kiviniemi,
            longTermFindings: draft.longTermFindings,
            behaviorFindings: draft.stepsDecline
                ? [BehaviorFinding(key: .steps, slopePerWeek: -300, probabilityDeclining: 0.99, cumulativeChange: -2_100, weeks: 8)]
                : [],
            degradations: []
        )
    }

    /// 写第 `day` 天（`dayIndex` 是它的引擎行下标）。`isLast` 的周期开放。
    static func seedDay(_ store: VitalsStore, day: Int, dayIndex: Int, draft: Day, isLast: Bool) async throws {
        let settledAt = Fixture.at(day: day, hour: draft.settledHour)
        let cycle = cycle(day, draft: draft, isOpen: isLast)
        let sleep = sleep(day, draft: draft)
        _ = try await store.ingest(cycle: cycle, fetchedAt: settledAt)
        _ = try await store.ingest(sleep: sleep, fetchedAt: settledAt)
        _ = try await store.ingest(recovery: RecoveryRecord(
            cycleID: cycle.cycleID, sleepID: sleep.sleepID, scoreState: .scored, userCalibrating: false,
            restingHeartRate: 50, hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: sleep.updatedAt
        ), fetchedAt: settledAt)
        _ = try await store.ingest(appleDaily: AppleDailyRecord(
            cycleID: cycle.cycleID, windowStart: sleep.end, windowEnd: sleep.end.addingTimeInterval(16 * 3_600),
            steps: draft.steps, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: 150, fetchedAt: settledAt
        ), fetchedAt: settledAt)
        if draft.settle {
            try await store.upsertSettlement(try Fixture.settlement(
                cycleID: cycle.cycleID.rawValue, sleepID: sleep.sleepID.rawValue, settledAt: settledAt,
                isProvisional: draft.isProvisional, labels: draft.labels.map(\.rawValue).sorted()
            ))
        }
        if draft.engine {
            try await store.appendEvent(
                cycleID: cycle.cycleID.rawValue, kind: EngineService.engineRunEventKind,
                detail: try JSONEncoder().encode(output(day, dayIndex: dayIndex, draft: draft)), at: settledAt
            )
        }
    }

    /// 写 `days` 这一段（下标从 0 起），`configure` 按天改草稿；最后一天的周期开放。
    static func seed(
        _ store: VitalsStore, days: ClosedRange<Int>, configure: (Int, inout Day) -> Void = { _, _ in }
    ) async throws {
        for day in days {
            var draft = Day()
            configure(day, &draft)
            try await seedDay(store, day: day, dayIndex: day - days.lowerBound, draft: draft, isLast: day == days.upperBound)
        }
    }

    /// 只看某一天：把前一天改成闭合周期（逐日推进的模拟里，今天的周期开放、昨天的在今天落库时闭合）。
    static func closeCycle(_ store: VitalsStore, day: Int, draft: Day = Day()) async throws {
        _ = try await store.ingest(cycle: cycle(day, draft: draft, isOpen: false), fetchedAt: Fixture.at(day: day + 1, hour: 7))
    }

    // MARK: - 事件读取

    static func decisions(_ store: VitalsStore) async throws -> [DailyActionDecision] {
        try await store.events(kind: AppCoreConstants.Action.decisionEventKind).map {
            try CanonicalJSON.decode(DailyActionDecision.self, from: $0.detail)
        }
    }

    static func adoptions(_ store: VitalsStore) async throws -> [ActionAdoption] {
        try await store.events(kind: AppCoreConstants.Action.adoptionEventKind).map {
            try CanonicalJSON.decode(ActionAdoption.self, from: $0.detail)
        }
    }
}

/// 可编排的 `ActionSources`：首个打分日、改标、跨源、锻炼、VO2 max、步数都可拨，读失败可注入。
final class FakeActionSources: Sendable {
    private struct State {
        var firstScored: Int? = 0
        var relabels: [Int: ContextLabel] = [:]
        var inconsistent = false
        var workouts: [WorkoutRecord] = []
        var workoutError: FakeFailure?
        var vo2: [(date: Date, value: Double)] = []
        var vo2Error: FakeFailure?
        var steps: Double? = 3_000
        var stepsError: FakeFailure?
        var workoutCalls: [DateInterval] = []
        /// 挂住 `deviceInconsistent`（决定前读的最后一个外部量）直到 `releaseDecisions()`：触发中枢的时限测试用。
        var hangsDecisions = false
        var hungDecisions: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())

    func setFirstScored(_ index: Int?) { state.withLock { $0.firstScored = index } }
    func setRelabels(_ relabels: [Int: ContextLabel]) { state.withLock { $0.relabels = relabels } }
    func setWorkouts(_ workouts: [WorkoutRecord]) { state.withLock { $0.workouts = workouts } }
    func setWorkoutError(_ error: FakeFailure?) { state.withLock { $0.workoutError = error } }
    func setVO2(_ samples: [(date: Date, value: Double)]) { state.withLock { $0.vo2 = samples } }
    func setVO2Error(_ error: FakeFailure?) { state.withLock { $0.vo2Error = error } }
    func setSteps(_ steps: Double?) { state.withLock { $0.steps = steps } }
    func setStepsError(_ error: FakeFailure?) { state.withLock { $0.stepsError = error } }
    var workoutCalls: [DateInterval] { state.withLock { $0.workoutCalls } }
    func hangDecisions() { state.withLock { $0.hangsDecisions = true } }
    /// 放开挂住的（与之后的）决定。
    func releaseDecisions() {
        let waiting = state.withLock { state -> [CheckedContinuation<Void, Never>] in
            state.hangsDecisions = false
            defer { state.hungDecisions = [] }
            return state.hungDecisions
        }
        for continuation in waiting { continuation.resume() }
    }

    /// 挂着的开关开着时一直等到 `releaseDecisions()`；判断与登记在同一把锁里（放开之后才到的不挂）。
    private func waitWhileHung() async {
        await withCheckedContinuation { continuation in
            let resumeNow = state.withLock { state -> Bool in
                guard state.hangsDecisions else { return true }
                state.hungDecisions.append(continuation)
                return false
            }
            if resumeNow { continuation.resume() }
        }
    }

    var sources: ActionSources {
        ActionSources(
            firstScoredDayIndex: { self.state.withLock { $0.firstScored } },
            relabels: { self.state.withLock { $0.relabels } },
            deviceInconsistent: {
                await self.waitWhileHung()
                return self.state.withLock { $0.inconsistent }
            },
            workoutRecords: { from, to in
                let (records, error) = self.state.withLock { state -> ([WorkoutRecord], FakeFailure?) in
                    state.workoutCalls.append(DateInterval(start: from, end: to))
                    return (state.workouts, state.workoutError)
                }
                if let error { throw error }
                return records.filter { $0.end > from && $0.start < to }
            },
            vo2MaxSamples: { from, to in
                let (samples, error) = self.state.withLock { ($0.vo2, $0.vo2Error) }
                if let error { throw error }
                return samples.filter { $0.date >= from && $0.date < to }
            },
            steps: { _, _ in
                let (steps, error) = self.state.withLock { ($0.steps, $0.stepsError) }
                if let error { throw error }
                return steps
            }
        )
    }
}

/// 一套动作服务：内存库 + 可拨时钟 + 假外部量。
struct ActionHarness {
    let store: VitalsStore
    let clock: TestClock
    let defaults: SharedDefaults
    let fakes: FakeActionSources
    let service: ActionService

    init(
        now: Date = Fixture.at(day: 0, hour: 7.5), store: VitalsStore? = nil, defaults: SharedDefaults? = nil, lifeTable: LifeTable? = nil
    ) throws {
        let store = try store ?? Fixture.makeStore()
        self.store = store
        clock = TestClock(now)
        let defaults = defaults ?? makeDefaults()
        self.defaults = defaults
        fakes = FakeActionSources()
        service = ActionService(
            store: store, sources: fakes.sources, defaults: defaults, profile: ActionFixtures.profile, lifeTable: lifeTable,
            now: clock.closure, calendar: Fixture.calendar
        )
    }

    /// 同一个库、同一套外部量与 defaults 上的另一个服务实例（档案重建后新旧两个实例并存）。
    func secondInstance() -> ActionService {
        ActionService(
            store: store, sources: fakes.sources, defaults: defaults, profile: ActionFixtures.profile, now: clock.closure,
            calendar: Fixture.calendar
        )
    }
}
