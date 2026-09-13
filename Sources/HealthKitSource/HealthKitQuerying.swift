#if canImport(HealthKit)
import Foundation
import HealthKit
import os
import VitalsCore

/// 真实的 HealthKit 实现。薄封装，逻辑都在 `HealthKitSource` 里。
public struct HealthKitQuerying: HealthQuerying {
    private let store: HKHealthStore
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "healthkit-query")

    public init(store: HKHealthStore = HKHealthStore(), calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
    }

    public func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        guard let type = Self.quantityType(quantity) else { return [] }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSourceQuery(sampleType: type, samplePredicate: nil) { _, sources, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let descriptors = (sources ?? []).map {
                    SourceDescriptor(bundleIdentifier: $0.bundleIdentifier, name: $0.name)
                }
                continuation.resume(returning: descriptors)
            }
            store.execute(query)
        }
    }

    public func dailySums(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return [:] }

        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let timePredicate = HKQuery.predicateForSamples(withStart: from, end: to)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            timePredicate, sourcePredicate,
        ])

        let anchor = calendar.startOfDay(for: from)
        var interval = DateComponents()
        interval.day = 1

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: combined,
                options: .cumulativeSum,
                anchorDate: anchor,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                var result: [Date: Double] = [:]
                collection?.enumerateStatistics(from: from, to: to) { statistics, _ in
                    if let sum = statistics.sumQuantity() {
                        result[statistics.startDate] = sum.doubleValue(for: unit)
                    }
                }
                continuation.resume(returning: result)
            }
            store.execute(query)
        }
    }

    public func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return nil }

        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: combined, limit: 1,
                // HKSampleQuery 要的是 NSSortDescriptor，不是 Swift 的 SortDescriptor。
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let value = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    public func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord] {
        let sourcePredicate = try await predicate(for: .workoutType(), allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: .workoutType(), predicate: combined,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: true)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let records = (samples as? [HKWorkout] ?? []).map(Self.record(from:))
                continuation.resume(returning: records)
            }
            store.execute(query)
        }
    }

    // MARK: - 私有

    /// 只放行白名单里的来源。没有匹配到任何来源时用一个恒假谓词，
    /// 避免退化成"不过滤"。
    private func predicate(
        for type: HKSampleType, allowing allowed: [SourceDescriptor]
    ) async throws -> NSPredicate {
        let identifiers = Set(allowed.map(\.bundleIdentifier))
        let live: [HKSource] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSourceQuery(sampleType: type, samplePredicate: nil) { _, sources, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: Array(sources ?? []))
                }
            }
            store.execute(query)
        }
        let matched = live.filter { identifiers.contains($0.bundleIdentifier) }
        guard !matched.isEmpty else { return NSPredicate(value: false) }
        return HKQuery.predicateForObjects(from: Set(matched))
    }

    private static func quantityType(_ quantity: HealthQuantity) -> HKQuantityType? {
        switch quantity {
        case .stepCount: HKQuantityType(.stepCount)
        case .appleStandTime: HKQuantityType(.appleStandTime)
        case .walkingSpeed: HKQuantityType(.walkingSpeed)
        case .vo2Max: HKQuantityType(.vo2Max)
        case .restingHeartRate: HKQuantityType(.restingHeartRate)
        }
    }

    private static func unit(_ quantity: HealthQuantity) -> HKUnit? {
        switch quantity {
        case .stepCount: .count()
        case .appleStandTime: .minute()
        case .walkingSpeed: HKUnit.meter().unitDivided(by: .second())
        case .vo2Max: HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        case .restingHeartRate: HKUnit.count().unitDivided(by: .minute())
        }
    }

    private static func record(from workout: HKWorkout) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("apple:\(workout.uuid.uuidString)"),
            start: workout.startDate,
            end: workout.endDate,
            sport: workout.workoutActivityType.name,
            strain: nil,
            zoneDurations: zoneDurations(from: workout),
            source: .appleWatch
        )
    }

    /// iOS 27 起 `HKWorkout.zoneGroupsByType` 应该能直接给出各心率区间的时长。
    ///
    /// 过渡期改动：当前工具链（Xcode 26.3，SDK 只到 26.2）里 `zoneGroupsByType` /
    /// `HKWorkoutZoneGroup` 这两个符号在 HealthKit.framework 头文件里根本不存在
    /// （已用 `grep` 核实 iOS 与 macOS 26.2 SDK 均无该符号），不是"版本可用性"问题，
    /// 而是"符号缺失"问题 —— `#available(iOS 27, ...)` 门控本身就编译不过，
    /// 因为守卫里引用的类型/属性尚未被 SDK 声明。因此这里直接返回空数组：
    /// 动作 D 的采纳信号会按规格 8.2 回退到 WHOOP 的 `zone_durations`，
    /// 这本来就是设计好的回退路径，行为等价、不影响判据。
    /// 等 Xcode 27（SDK 含 zoneGroupsByType）到位后，按 Task 0 Step 4 用原简报里的
    /// `#available(iOS 27, watchOS 27, *)` 版本恢复真实区间读取逻辑。
    private static func zoneDurations(from workout: HKWorkout) -> [TimeInterval] {
        []
    }
}

extension HKWorkoutActivityType {
    var name: String {
        switch self {
        case .running: "running"
        case .walking: "walking"
        case .hiking: "hiking"
        case .cycling: "cycling"
        case .traditionalStrengthTraining, .functionalStrengthTraining: "strength"
        default: "other"
        }
    }
}
#endif
