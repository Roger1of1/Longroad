#if canImport(HealthKit)
import Foundation
import HealthKit
import ModelEngine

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

    /// 读档案三项要申请的读权限。特征类型（性别、生日）与月经记录都是只读。
    public static var readTypes: Set<HKObjectType> {
        [
            HKCharacteristicType(.biologicalSex),
            HKCharacteristicType(.dateOfBirth),
            HKCategoryType(.menstrualFlow),
        ]
    }

    /// 申请 `readTypes` 的读权限。HealthKit 对特征类型不隐藏「拒绝」——之后读性别 / 生日会抛授权错误，
    /// 组合根把它当「档案缺失」处理。
    public func requestAuthorization() async throws {
        try await store.requestAuthorization(toShare: [], read: Self.readTypes)
    }

    public func biologicalSex() throws -> Sex? {
        Self.sex(from: try store.biologicalSex().biologicalSex)
    }

    /// 未填生日时 HealthKit 抛 `HKError.errorNoData`，归 nil；授权错误等其它错误照抛。
    public func dateOfBirthComponents() throws -> DateComponents? {
        do {
            return try store.dateOfBirthComponents()
        } catch let error as HKError where error.code == .errorNoData {
            return nil
        }
    }

    /// 回看 `lookbackDays` 天内带 `HKMetadataKeyMenstrualCycleStart == true` 的月经样本，
    /// 取起点日之间相邻间隔的中位数。区间内没有样本时 HealthKit 可能回调 `errorNoData`，归 nil。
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
                if let error {
                    if let healthError = error as? HKError, healthError.code == .errorNoData {
                        continuation.resume(returning: [])
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                continuation.resume(returning: (samples ?? []).map(\.startDate))
            }
            store.execute(query)
        }
        return Self.medianCycleLengthDays(cycleStarts: cycleStarts, calendar: calendar)
    }

    // MARK: - 纯函数（可单测）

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
        guard !intervals.isEmpty else { return nil }
        intervals.sort()
        let middle = intervals.count / 2
        if intervals.count.isMultiple(of: 2) {
            return (intervals[middle - 1] + intervals[middle]) / 2
        }
        return intervals[middle]
    }
}
#endif
