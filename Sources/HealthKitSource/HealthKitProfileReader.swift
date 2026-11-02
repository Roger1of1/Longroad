#if canImport(HealthKit)
import Foundation
import HealthKit
import ModelEngine
import VitalsCore

/// `HealthProfileReading` 的真实实现。薄封装：HealthKit 只负责给数，映射与中位数是纯函数、可单测。
public struct HealthKitProfileReader: HealthProfileReading {
    private let store: HKHealthStore
    private let now: @Sendable () -> Date
    private let calendar: Calendar

    /// - `now` / `calendar`：经期回看窗口的锚点与「同一天」的定义。默认系统时钟与当前日历——
    ///   这是 HealthKit 边界，不是引擎包，允许读系统时钟；测试可注入。
    public init(
        store: HKHealthStore,
        now: @escaping @Sendable () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.store = store
        self.now = now
        self.calendar = calendar
    }

    /// The device's time zone changed (30 October 2026): the menstrual look-back window and the local days of the cycle starts
    /// follow `calendar` (the composition root replaces its reader with this one).
    public func adopting(calendar: Calendar) -> any HealthProfileReading {
        HealthKitProfileReader(store: store, now: now, calendar: calendar)
    }

    // 读权限不在这里申请：授权页的全部读项在 `HealthReadItem`（阶段 7 Task 4，裁定 R-P7-G1），app 的授权器一次申请。
    // HealthKit 对特征类型不隐藏「拒绝」——之后读性别 / 生日会抛授权错误，组合根把它当「档案缺失」处理。
    // A read that meets the locked store (`HKError.errorDatabaseInaccessible`) throws `HealthSourceError.protectedDataUnavailable`
    // instead, as every query in `HealthKitQuerying` does (research HK-1, 1 November 2026): the composition root keeps the last
    // readings and reads again after the unlock, never taking the lock for a missing profile.

    public func biologicalSex() throws -> Sex? {
        Self.sex(from: try Self.normalizingLock { try store.biologicalSex() }.biologicalSex)
    }

    public func wheelchairUse() throws -> Bool? {
        Self.usesWheelchair(from: try Self.normalizingLock { try store.wheelchairUse() }.wheelchairUse)
    }

    /// 未填生日时 HealthKit 抛 `HKError.errorNoData`，归 nil；授权错误等其它错误照抛（锁屏归一，见上）。
    public func dateOfBirthComponents() throws -> DateComponents? {
        try Self.dateOfBirthOutcome { try store.dateOfBirthComponents() }
    }

    /// 回看 `lookbackDays` 天内带 `HKMetadataKeyMenstrualCycleStart == true` 的月经样本，
    /// 取起点日之间相邻间隔的中位数。区间内没有样本时 HealthKit 可能回调 `errorNoData`，归 nil。
    /// The locked store throws `HealthSourceError.protectedDataUnavailable`, never nil.
    public func menstrualCycleLengthDays(lookbackDays: Int) async throws -> Double? {
        let end = now()
        guard lookbackDays > 0,
              let start = calendar.date(byAdding: .day, value: -lookbackDays, to: end) else { return nil }
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end),
            HKQuery.predicateForObjects(
                withMetadataKey: HKMetadataKeyMenstrualCycleStart, allowedValues: [NSNumber(value: true)]
            ),
        ])
        // 回调里只把 `startDate` 带出来：`HKSample` 不保证 Sendable，`Date` 是。
        let cycleStarts: [Date] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKCategoryType(.menstrualFlow), predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: true)]
            ) { _, samples, error in
                // `errorNoData` is no samples; the locked store throws `protectedDataUnavailable` (`HealthKitQuerying.outcome`).
                continuation.resume(with: HealthKitQuerying.outcome(error: error, empty: []) { (samples ?? []).map(\.startDate) })
            }
            store.execute(query)
        }
        return Self.medianCycleLengthDays(cycleStarts: cycleStarts, calendar: calendar)
    }

    // MARK: - 纯函数（可单测）

    /// A characteristic read (sex, wheelchair use) with the locked store's error normalized (`HealthKitQuerying.normalized`):
    /// `HealthSourceError.protectedDataUnavailable`, every other error as it is.
    static func normalizingLock<Value>(_ read: () throws -> Value) throws -> Value {
        do {
            return try read()
        } catch {
            throw HealthKitQuerying.normalized(error)
        }
    }

    /// The date-of-birth read: no date entered (`HKError.errorNoData`) is nil; the locked store throws
    /// `HealthSourceError.protectedDataUnavailable`; other errors (not authorized) as they are.
    static func dateOfBirthOutcome(_ read: () throws -> DateComponents) throws -> DateComponents? {
        do {
            return try read()
        } catch let error as HKError where error.code == .errorNoData {
            return nil
        } catch {
            throw HealthKitQuerying.normalized(error)
        }
    }

    /// HealthKit 的四值性别 → 引擎的二值性别。`.notSet` / `.other` 都是 nil：先验表只有两列（规格 5.6），
    /// 猜一列比让用户去健康 app 填更糟。
    static func sex(from value: HKBiologicalSex) -> Sex? {
        switch value {
        case .female: .female
        case .male: .male
        case .notSet, .other: nil
        @unknown default: nil
        }
    }

    /// HealthKit 的三值轮椅使用 → 可选布尔。`.notSet` 是 nil（没填不等于不用轮椅；怎么解读由 `UserProfileBuilder.usesWheelchair` 定）。
    static func usesWheelchair(from value: HKWheelchairUse) -> Bool? {
        switch value {
        case .yes: true
        case .no: false
        case .notSet: nil
        @unknown default: nil
        }
    }

    /// 起点按 `calendar` 归到当地日并去重（两个来源在同一天各写一条时不产生 0 天间隔），
    /// 相邻间隔取中位数；偶数个间隔取中间两个的平均。起点不足两个 → nil。
    static func medianCycleLengthDays(cycleStarts: [Date], calendar: Calendar) -> Double? {
        let days = Set(cycleStarts.map { calendar.startOfDay(for: $0) }).sorted()
        guard days.count >= 2 else { return nil }
        var intervals: [Double] = []
        for (previous, next) in zip(days, days.dropFirst()) {
            guard let delta = calendar.dateComponents([.day], from: previous, to: next).day else { continue }
            intervals.append(Double(delta))
        }
        return DeterministicStats.median(intervals)
    }
}
#endif
