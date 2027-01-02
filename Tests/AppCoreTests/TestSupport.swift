import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import SceneEngine
import Storage
import Synchronization
import VitalsCore
@testable import AppCore

/// 浮点近似比较，容差显式写出（阶段 3 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// 可拨的时钟：测试里 `now` 闭包读它，`advance` / `set` 改它。
final class TestClock: Sendable {
    private let value: Mutex<Date>

    init(_ start: Date) {
        value = Mutex(start)
    }

    var now: Date { value.withLock { $0 } }

    func advance(by seconds: TimeInterval) {
        value.withLock { $0 = $0.addingTimeInterval(seconds) }
    }

    func set(_ date: Date) {
        value.withLock { $0 = date }
    }

    var closure: @Sendable () -> Date {
        { self.now }
    }
}

/// 可拨的布尔开关（锁屏与否等）：测试里闭包读它，`set` 改它。
final class TestFlag: Sendable {
    private let value: Mutex<Bool>

    init(_ initial: Bool) {
        value = Mutex(initial)
    }

    var isOn: Bool { value.withLock { $0 } }

    func set(_ on: Bool) {
        value.withLock { $0 = on }
    }
}

/// 每个测试独占的 UserDefaults 域，用完清空。
func makeDefaults() -> SharedDefaults {
    let name = "AppCoreTests.\(UUID().uuidString)"
    // `UserDefaults(suiteName:)` 只在 suite 名为 bundle id 或 global domain 时返回 nil；随机名不会。
    let defaults = UserDefaults(suiteName: name) ?? .standard
    defaults.removePersistentDomain(forName: name)
    return SharedDefaults(defaults)
}

/// 固定偏移 +8 h 的日历（与 SceneEngine 测试的 `GoldenDay` 同一天：2026-03-01）。
enum Fixture {
    static let offset: TimeInterval = 8 * 3_600
    static let calendar = Calendar.deterministic(offset: offset)
    /// 2026-03-01T00:00:00+08:00。
    static let day0 = Date(timeIntervalSince1970: 1_772_294_400)

    static func at(day: Int, hour: Double) -> Date {
        day0.addingTimeInterval(Double(day) * 86_400 + hour * 3_600)
    }

    static let watch = SourceDescriptor(bundleIdentifier: "com.apple.health.ABC", name: "Apple Watch", productType: "Watch7,5", deviceModel: "Watch")
    static let phone = SourceDescriptor(
        bundleIdentifier: "com.apple.health.PHONE", name: "iPhone", productType: "iPhone17,1", deviceModel: "iPhone"
    )

    /// 35 岁男 k = 48/45 的黄金阶梯（Task 5 / Task 8 夹具）。
    static let ladder = MicrolifeLadder(
        sleepMicrolives: 0,
        sleepMinimum: -0.4714666666666667,
        stepKnots: [0, 4_000, 6_000, 8_000, 10_000],
        microliveKnots: [-0.8, -0.5866666666666667, 0, 0.4533333333333333, 0.7466666666666666]
    )

    /// day `endDay` 早晨 `wakeHour` 起床、睡 `hours` 小时的主睡眠记录。
    static func sleep(endDay: Int, wakeHour: Double = 7, hours: Double = 8, id: String? = nil, isNap: Bool = false) -> SleepRecord {
        let end = at(day: endDay, hour: wakeHour)
        return SleepRecord(
            sleepID: SleepID(id ?? "sleep-\(endDay)"), start: end.addingTimeInterval(-hours * 3_600), end: end,
            timezoneOffset: offset, isNap: isNap, scoreState: .scored,
            totalSleepTime: hours * 3_600 - 600, remTime: nil, slowWaveTime: nil, awakeTime: 600,
            respiratoryRate: nil, sleepNeeded: nil, updatedAt: end
        )
    }

    /// 以 day `startDay` 前一晚入睡为起点的周期。
    static func cycle(startDay: Int, id: String? = nil, bedHour: Double = 23, isOpen: Bool = false) -> CycleRecord {
        let start = at(day: startDay - 1, hour: bedHour)
        return CycleRecord(
            cycleID: CycleID(id ?? "cycle-\(startDay)"), start: start,
            end: isOpen ? nil : start.addingTimeInterval(24 * 3_600), timezoneOffset: offset,
            strain: 8, scoreState: .scored, updatedAt: start
        )
    }

    /// 一份「一切正常」的结算（day 0 07:30 结算，周期 cycle-0，主睡眠 sleep-0）。
    static func settlement(
        cycleID: String = "cycle-0", sleepID: String = "sleep-0", settledAt: Date = at(day: 0, hour: 7.5),
        statusTier: StatusTier = .steady, isProvisional: Bool = false, labels: [String] = [],
        hasSleepRecord: Bool = true, watchWornYesterday: Bool = true, isCalibrating: Bool = false,
        ageLower: Double = -4.5, ageUpper: Double = -1.5, ladder: MicrolifeLadder = ladder
    ) throws -> DailySettlementSnapshot {
        DailySettlementSnapshot(
            cycleID: cycleID, sleepID: sleepID, sourceUpdatedAt: settledAt, settledAt: settledAt,
            microlives: 0.3, microlivesLower: 0.1, microlivesUpper: 0.5,
            baselineAgeLower: ageLower, baselineAgeUpper: ageUpper, statusTier: statusTier.rawValue,
            contextLabels: labels, headline: "", advice: "", dataQuality: .complete, isProvisional: isProvisional,
            ageDelta: -3, ageDisplayDelta: isCalibrating ? nil : -3, ageIsCalibrating: isCalibrating,
            ageLine: isCalibrating ? "校准中" : "比实际 −3 岁 (35–39)", ageWeekIndex: 320,
            statusAdjustmentYears: 0, microlivesSleepComponent: 0, microlivesStepsComponent: 0.3,
            microlivesIsEvaluable: true, ladderPayload: try JSONEncoder().encode(ladder),
            hasSleepRecord: hasSleepRecord, watchWornYesterday: watchWornYesterday, ageEngineVersion: "3.0.0"
        )
    }

    static func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }
}

// MARK: - 假对象（记录调用参数）

/// 记录每次 reload 的假组件刷新器。
actor FakeWidgetReloader: WidgetReloading {
    private(set) var reloadCount = 0
    /// Runs at each reload, after the count (D2's order test reads the store there); nil = nothing.
    private var onReload: (@Sendable () async -> Void)?

    func setOnReload(_ hook: @escaping @Sendable () async -> Void) {
        onReload = hook
    }

    func reloadAll() async {
        reloadCount += 1
        await onReload?()
    }
}

/// 记录 Live Activity 每一步调用的假 presenter。
actor FakeLiveActivityPresenter: LiveActivityPresenting {
    enum Call: Equatable {
        case start(UUID, LiveActivityContent)
        case update(UUID, LiveActivityContent)
        case end(UUID, LiveActivityContent, TimeInterval)
    }

    private(set) var calls: [Call] = []
    /// Each `endAll(except:)` (WG-1: once per load of the service, the relaunch reconciliation). Kept out of `calls`, whose counts
    /// and order the session tests read from the first session operation on.
    private(set) var endAllCalls: [UUID?] = []
    var startError: (any Error)?

    func setStartError(_ error: (any Error)?) {
        startError = error
    }

    func endAll(except sessionID: UUID?) async {
        endAllCalls.append(sessionID)
    }

    func start(sessionID: UUID, content: LiveActivityContent) async throws {
        if let startError { throw startError }
        calls.append(.start(sessionID, content))
    }

    func update(sessionID: UUID, content: LiveActivityContent) async {
        calls.append(.update(sessionID, content))
    }

    func end(sessionID: UUID, content: LiveActivityContent, retention: TimeInterval) async {
        calls.append(.end(sessionID, content, retention))
    }

    var endCalls: [(content: LiveActivityContent, retention: TimeInterval)] {
        calls.compactMap {
            if case .end(_, let content, let retention) = $0 { return (content, retention) }
            return nil
        }
    }
}

/// 记录预约与取消的假通知调度器。
actor FakeNotificationScheduler: NotificationScheduling {
    private(set) var scheduled: [NotificationRequestSpec] = []
    private(set) var cancelled: [String] = []

    func schedule(_ specs: [NotificationRequestSpec]) async {
        scheduled.append(contentsOf: specs)
    }

    func cancel(ids: [String]) async {
        cancelled.append(contentsOf: ids)
    }
}

/// 记录提交的假 BGTaskScheduler。
final class FakeBackgroundTaskScheduler: BackgroundTaskScheduling, Sendable {
    private let state = Mutex<(submissions: [(String, Date)], submitError: (any Error)?)>(([], nil))

    func submit(identifier: String, earliestBeginDate: Date) throws {
        let error = state.withLock { $0.submitError }
        if let error { throw error }
        state.withLock { $0.submissions.append((identifier, earliestBeginDate)) }
    }

    func setSubmitError(_ error: (any Error)?) {
        state.withLock { $0.submitError = error }
    }

    var submissions: [(identifier: String, earliestBeginDate: Date)] {
        state.withLock { $0.submissions.map { ($0.0, $0.1) } }
    }
}

/// 可编排的假编排器：返回固定结果，可选延迟（慢编排器）。
actor FakeSettlementPerformer: SettlementPerforming {
    var result: SettlementResult
    var delay: Duration?
    /// Delays for the first settlements, one per call in call order, used up before `delay` applies (a settlement that returns
    /// later than a concurrent one).
    var delays: [Duration] = []
    /// No settlement returns before so many triggers have asked for one: two that began together, however late a busy machine starts the
    /// second. After ten seconds it returns all the same.
    var together = 1
    private(set) var triggers: [SettlementTrigger] = []

    init(result: SettlementResult = .alreadySettled(CycleID("cycle-0")), delay: Duration? = nil) {
        self.result = result
        self.delay = delay
    }

    func setResult(_ result: SettlementResult) {
        self.result = result
    }

    func setDelay(_ delay: Duration?) {
        self.delay = delay
    }

    func setDelays(_ delays: [Duration]) {
        self.delays = delays
    }

    func setTogether(_ count: Int) {
        together = count
    }

    func settle(trigger: SettlementTrigger) async -> SettlementResult {
        triggers.append(trigger)
        for _ in 0..<1_000 where triggers.count < together {
            try? await Task.sleep(for: .milliseconds(10))
        }
        let wait: Duration? = delays.isEmpty ? delay : delays.removeFirst()
        if let wait {
            try? await Task.sleep(for: wait)
        }
        return result
    }
}

/// 假的 HealthKit 查询层（`HealthKitSourceTests.FakeHealthQuerying` 的精简版，不跨测试 target 可见）。
actor FakeHealthQuerying: HealthQuerying {
    private(set) var sourcesByQuantity: [HealthQuantity: [SourceDescriptor]]
    /// `sources(forQuantity:)` calls: a refresh of the source lists is one per quantity.
    private(set) var sourcesCallCount = 0
    var bucketStatisticsByQuantity: [HealthQuantity: [Date: Double]] = [:]
    var workoutRecords: [WorkoutRecord] = []
    var latestCategoryEnd: Date?
    /// Non-nil: `latestSampleEnd` records the call and throws it (the sleep observer's filter on a locked device).
    var latestCategoryEndError: (any Error)?
    var bucketError: (any Error)?
    /// 非 nil 时 `bucketError` 只对起点早于它的区间生效（例如只让 HR_base 的 14 天桶出错、当日的日内桶照常）。
    var bucketErrorCutoff: Date?
    /// 非 nil 时锻炼查询记下调用后抛出它。
    var workoutError: (any Error)?
    /// 依次给前几次锻炼查询加的延迟（用完即止），用来让调用方挂在这次查询上。
    var workoutDelays: [Duration] = []
    /// 非 nil 时起点恰为 `from` 的桶查询先挂起 `duration` 再回（成本四量的查询起点是会话开始，场景与 HR_base 的起点不同）。
    var bucketDelay: (from: Date, duration: Duration)?
    private(set) var workoutsCallCount = 0
    private(set) var bucketStatisticsCalls: [(quantity: HealthQuantity, range: Range<Date>)] = []
    private(set) var latestSampleEndCalls: [(category: HealthCategory, sources: [SourceDescriptor])] = []

    init(sources: [SourceDescriptor] = [Fixture.watch, Fixture.phone]) {
        sourcesByQuantity = Dictionary(uniqueKeysWithValues: HealthQuantity.allCases.map { ($0, sources) })
    }

    func setBucketStatistics(_ values: [Date: Double], for quantity: HealthQuantity) {
        bucketStatisticsByQuantity[quantity] = values
    }

    func setWorkouts(_ workouts: [WorkoutRecord]) {
        workoutRecords = workouts
    }

    func setLatestCategoryEnd(_ end: Date?) {
        latestCategoryEnd = end
    }

    func setLatestCategoryEndError(_ error: (any Error)?) {
        latestCategoryEndError = error
    }

    func setBucketError(_ error: (any Error)?, forRangesStartingBefore cutoff: Date? = nil) {
        bucketError = error
        bucketErrorCutoff = cutoff
    }

    func setWorkoutError(_ error: (any Error)?) {
        workoutError = error
    }

    func setWorkoutDelays(_ delays: [Duration]) {
        workoutDelays = delays
    }

    func setBucketDelay(from: Date, duration: Duration) {
        bucketDelay = (from, duration)
    }

    /// A Watch paired (or unpaired) after launch: HealthKit lists other sources for every quantity from now on.
    func setSources(_ sources: [SourceDescriptor]) {
        sourcesByQuantity = Dictionary(uniqueKeysWithValues: HealthQuantity.allCases.map { ($0, sources) })
    }

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        sourcesCallCount += 1
        return sourcesByQuantity[quantity] ?? []
    }

    func sum(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? {
        nil
    }

    func latestSample(quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]) async throws -> Double? {
        nil
    }

    func workouts(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [WorkoutRecord] {
        workoutsCallCount += 1
        if !workoutDelays.isEmpty {
            try await Task.sleep(for: workoutDelays.removeFirst())
        }
        if let workoutError { throw workoutError }
        return workoutRecords.filter { $0.end >= from && $0.start < to }
    }

    func average(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> Double? {
        nil
    }

    func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? {
        latestSampleEndCalls.append((category, allowedSources))
        if let latestCategoryEndError { throw latestCategoryEndError }
        return latestCategoryEnd
    }

    func samples(quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [(date: Date, value: Double)] {
        []
    }

    func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        bucketStatisticsCalls.append((quantity, from..<to))
        if let bucketDelay, bucketDelay.from == from {
            try await Task.sleep(for: bucketDelay.duration)
        }
        if let bucketError, bucketErrorCutoff.map({ from < $0 }) ?? true { throw bucketError }
        // 只回区间内的桶，模拟 HealthKit 的时间谓词。
        return (bucketStatisticsByQuantity[quantity] ?? [:]).filter { $0.key >= from && $0.key < to }
    }

    func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] {
        []
    }
}

struct FakeFailure: Error, Equatable {
    let message: String
}
