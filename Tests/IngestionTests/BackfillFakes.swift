import Foundation
import HealthKitSource
import VitalsCore
import WhoopClient
@testable import Ingestion

/// 回填测试的合成历史：`EngineFixtures` 的周期模型（第 d 天 23:00 入睡开周期，次日 23:00 闭合），最后一天的周期进行中；
/// 每 `napEvery` 天一条次日 14:00 的 30 分钟小睡（落在该周期白天里），另可每天再加 `extraNapsPerDay` 条（撑爆睡眠页数上限用）。
struct BackfillDataset {
    var cycles: [CycleRecord] = []
    var sleeps: [SleepRecord] = []
    var recoveries: [RecoveryRecord] = []
    /// 阶段 4 收口：每 `workoutEvery` 天一次次日 18:00 的 45 分钟锻炼（nil = 没有锻炼）。
    var workouts: [WhoopWorkoutRecord] = []

    static func days(
        _ range: Range<Int>, napEvery: Int? = 3, extraNapsPerDay: Int = 0, workoutEvery: Int? = nil
    ) -> BackfillDataset {
        var set = BackfillDataset()
        for day in range {
            if let workoutEvery, day % workoutEvery == 0 {
                set.workouts.append(Self.workout(day: day + 1, hour: 18, id: "w\(day + 1)"))
            }
            let isLast = day == range.upperBound - 1
            set.cycles.append(EngineFixtures.cycle(day: day, isOpen: isLast))
            set.sleeps.append(EngineFixtures.sleep(day: day))
            set.recoveries.append(EngineFixtures.recovery(day: day))
            if let napEvery, day % napEvery == 0 {
                set.sleeps.append(EngineFixtures.sleep(day: day + 1, onsetHour: 14, durationHours: 0.5, isNap: true, id: "n\(day + 1)"))
            }
            for extra in 0..<extraNapsPerDay {
                set.sleeps.append(EngineFixtures.sleep(
                    day: day + 1, onsetHour: 15 + Double(extra), durationHours: 0.4, isNap: true, id: "x\(day + 1)-\(extra)"
                ))
            }
        }
        return set
    }

    /// 第 `day` 天 `hour` 点开始、45 分钟、打过分的 WHOOP 锻炼（`updated_at` = 结束后 10 分钟）。
    static func workout(day: Int, hour: Double, id: String, minutes: Double = 45) -> WhoopWorkoutRecord {
        let start = EngineFixtures.date(day: day, hour: hour)
        let end = start.addingTimeInterval(minutes * 60)
        return WhoopWorkoutRecord(
            workoutID: WorkoutID(id), start: start, end: end, timezoneOffset: 0, sportName: "running", sportID: 0,
            scoreState: .scored, strain: 10.5, averageHeartRate: 138, maxHeartRate: 171, kilojoule: 1_400, percentRecorded: 100,
            distanceMeter: 7_000, altitudeGainMeter: 30, altitudeChangeMeter: 0,
            zoneDurations: [200, 700, 900, 600, 250, 50], updatedAt: end.addingTimeInterval(600)
        )
    }
}

/// 可编排的 WHOOP 单页源：按 `[start, end)` 过滤、按开始时刻**降序**每页 25 条（WHOOP 集合接口的排列），游标 = "资源-偏移"。
/// 记录每次调用的资源、窗口与游标（阶段 1 教训：假对象要记下实际收到的参数）；可让某资源的第 n 次调用抛错。
actor FakeBackfillWhoop: WhoopBackfillReading {
    struct Call: Equatable {
        let resource: BackfillResource
        let start: Date
        let end: Date
        let nextToken: String?
    }

    static let pageSize = 25

    private var dataset: BackfillDataset
    private(set) var calls: [Call] = []
    private var callCounts: [BackfillResource: Int] = [:]
    /// 某资源第 n 次（从 1 数）调用抛的错误，只抛一次。
    private var scheduledFailures: [BackfillResource: [Int: WhoopReadError]] = [:]
    /// 每次调用都抛（未连接等）。
    private var standingError: WhoopReadError?
    /// 某资源第 n 次调用挂起，直到 `release()`（模拟请求在飞时进程被回收）。
    private var hold: (resource: BackfillResource, call: Int)?
    private var heldCall: CheckedContinuation<Void, Never>?
    private(set) var isHolding = false

    init(_ dataset: BackfillDataset) {
        self.dataset = dataset
    }

    /// 页读的是不是本机 HealthKit（模拟 Apple 夜间来源的 `AppleNightlyReader`）：有限历史放开时回填据此从头再来。缺省 false（WHOOP）。
    private(set) var readsHealthKit = false
    /// `historyAccessWidened()` 被调的次数。
    private(set) var widenedCalls = 0

    func setReadsHealthKit(_ value: Bool) {
        readsHealthKit = value
    }

    /// Another history from here on (Health allowed late, `BackfillLateAccessTests`).
    func set(_ dataset: BackfillDataset) {
        self.dataset = dataset
    }

    func historyAccessWidened() async -> Bool {
        widenedCalls += 1
        return readsHealthKit
    }

    func fail(_ resource: BackfillResource, onCall number: Int, with error: WhoopReadError) {
        scheduledFailures[resource, default: [:]][number] = error
    }

    func setStandingError(_ error: WhoopReadError?) {
        standingError = error
    }

    func hold(_ resource: BackfillResource, onCall number: Int) {
        hold = (resource, number)
    }

    func release() {
        isHolding = false
        heldCall?.resume()
        heldCall = nil
    }

    func calls(for resource: BackfillResource) -> [Call] {
        calls.filter { $0.resource == resource }
    }

    func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
        try note(.cycles, start: start, end: end, nextToken: nextToken)
        await holdIfNeeded(.cycles)
        let items = dataset.cycles.filter { $0.start >= start && $0.start < end }.sorted { $0.start > $1.start }
        return paginate(items, resource: .cycles, nextToken: nextToken)
    }

    func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
        try note(.sleeps, start: start, end: end, nextToken: nextToken)
        await holdIfNeeded(.sleeps)
        let items = dataset.sleeps.filter { $0.start >= start && $0.start < end }.sorted { $0.start > $1.start }
        return paginate(items, resource: .sleeps, nextToken: nextToken)
    }

    func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
        try note(.recoveries, start: start, end: end, nextToken: nextToken)
        await holdIfNeeded(.recoveries)
        let starts = Dictionary(dataset.cycles.map { ($0.cycleID, $0.start) }, uniquingKeysWith: { first, _ in first })
        let items = dataset.recoveries
            .compactMap { recovery in starts[recovery.cycleID].map { (recovery, $0) } }
            .filter { $0.1 >= start && $0.1 < end }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
        return paginate(items, resource: .recoveries, nextToken: nextToken)
    }

    func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
        try note(.workouts, start: start, end: end, nextToken: nextToken)
        await holdIfNeeded(.workouts)
        let items = dataset.workouts.filter { $0.start >= start && $0.start < end }.sorted { $0.start > $1.start }
        return paginate(items, resource: .workouts, nextToken: nextToken)
    }

    private func note(_ resource: BackfillResource, start: Date, end: Date, nextToken: String?) throws {
        calls.append(Call(resource: resource, start: start, end: end, nextToken: nextToken))
        let number = callCounts[resource, default: 0] + 1
        callCounts[resource] = number
        if let standingError { throw standingError }
        if let error = scheduledFailures[resource]?[number] {
            scheduledFailures[resource]?[number] = nil
            throw error
        }
    }

    private func holdIfNeeded(_ resource: BackfillResource) async {
        guard let hold, hold.resource == resource, hold.call == callCounts[resource] else { return }
        self.hold = nil
        isHolding = true
        await withCheckedContinuation { heldCall = $0 }
    }

    private func paginate<Record: Sendable>(_ items: [Record], resource: BackfillResource, nextToken: String?) -> WhoopPage<Record> {
        let prefix = "\(resource.rawValue)-"
        let offset = nextToken.flatMap { token in token.hasPrefix(prefix) ? Int(token.dropFirst(prefix.count)) : nil } ?? 0
        let slice = Array(items.dropFirst(offset).prefix(Self.pageSize))
        let next = offset + slice.count < items.count ? "\(prefix)\(offset + slice.count)" : nil
        return WhoopPage(records: slice, nextToken: next)
    }
}

/// 回填的 HealthKit 假源：可拨锁屏（`HealthSourceError.protectedDataUnavailable`）与来源缓存未就绪，可让某些周期读失败；
/// 每次查询挂起一小段并记录同时在飞的最大数（并发上限的测试靠它）。
actor FakeBackfillHealth: HealthSummarising {
    private(set) var locked: Bool
    private(set) var sourceCacheReady = true
    private let failing: Set<CycleID>
    private let delay: Duration
    private(set) var calls: [CycleID] = []
    private(set) var inFlight = 0
    private(set) var maxInFlight = 0

    init(locked: Bool = false, failing: Set<CycleID> = [], delay: Duration = .milliseconds(2)) {
        self.locked = locked
        self.failing = failing
        self.delay = delay
    }

    /// 读到的记录的版本戳（`fetchedAt`）；nil = 窗口终点。生产以查询时刻为戳，库按戳拒收乱序的旧版本——
    /// 测试要「先落一条旧口径记录、再让重拉覆盖它」时，把戳设得比那条记录晚。
    private(set) var fetchStamp: Date?
    /// 读到的日间静息心率终值（阶段 4 Task 6）。缺省 58：戴 Apple Watch、HealthKit 有 RHR；设为 nil 模拟阶段 4 之前的版本落库的记录
    ///（没有这个量）。
    private(set) var restingHeartRate: Double? = 58
    /// 读到的步速（实地核对 1）。缺省 1.3；设为 nil 模拟来源分类修好之前落库的记录（iPhone 的步速被判成手表、被白名单挡掉）。
    private(set) var walkingSpeed: Double? = 1.3
    /// 读这几个周期时像锁屏一样抛 `protectedDataUnavailable`（模拟重读读到一半锁屏；按周期而不是按调用次数，与并发的先后无关）。
    private(set) var lockedCycles: Set<CycleID> = []
    /// 读到的步行平均心率（阶段 7 Task 4 的补充字段之一，代表五个）。缺省 nil：模拟这一版之前读的记录（没有补充字段）。
    private(set) var walkingHeartRateAverage: Double?
    /// 读到的推动次数（补充字段里不进引擎的一个，阶段 7 Task 18 之后代表「只落库」的那类）。缺省 nil。
    private(set) var pushCount: Double?

    /// 有限历史的界（iOS 27，裁定 R-P7-I17）：`earliestAuthorizedDate()` 给它；窗起点早于它的读像生产一样抛 `beforeAuthorizedHistory`
    ///（先记下调用：测试据此断言回填没去读界前的周期）。
    private(set) var authorizedSince: Date?
    /// 非 nil 时 `earliestAuthorizedDate()` 抛它（锁屏或查询出错）。
    private(set) var authorizedSinceError: (any Error)?

    func setAuthorizedSince(_ date: Date?, error: (any Error)? = nil) {
        authorizedSince = date
        authorizedSinceError = error
    }

    func earliestAuthorizedDate() async throws -> Date? {
        if let authorizedSinceError { throw authorizedSinceError }
        return authorizedSince
    }

    func setLocked(_ locked: Bool) { self.locked = locked }
    func setWalkingSpeed(_ value: Double?) { walkingSpeed = value }
    func setLockedCycles(_ cycles: Set<CycleID>) { lockedCycles = cycles }
    func setRestingHeartRate(_ value: Double?) { restingHeartRate = value }
    func setSourceCacheReady(_ ready: Bool) { sourceCacheReady = ready }
    func setFetchStamp(_ stamp: Date?) { fetchStamp = stamp }
    func setWalkingHeartRateAverage(_ value: Double?) { walkingHeartRateAverage = value }
    func setPushCount(_ value: Double?) { pushCount = value }

    func appleDaily(for cycleID: CycleID, window: Range<Date>) async throws -> AppleDailyRecord {
        calls.append(cycleID)
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        defer { inFlight -= 1 }
        try? await Task.sleep(for: delay)
        if locked || lockedCycles.contains(cycleID) { throw HealthSourceError.protectedDataUnavailable }
        if !sourceCacheReady { throw HealthSourceError.sourceCacheNotReady }
        if let authorizedSince, window.lowerBound < authorizedSince { throw HealthSourceError.beforeAuthorizedHistory }
        if failing.contains(cycleID) { throw FakeHealthFailure(message: "查询失败 \(cycleID.rawValue)") }
        return AppleDailyRecord(
            cycleID: cycleID, windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: 8_000, walkingSpeed: walkingSpeed, vo2Max: nil, standHours: 11,
            heartSampleCount: 140, fetchedAt: fetchStamp ?? window.upperBound, restingHeartRate: restingHeartRate,
            walkingHeartRateAverage: walkingHeartRateAverage, pushCount: pushCount
        )
    }

    func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        if locked { throw HealthSourceError.protectedDataUnavailable }
        return []
    }
}
