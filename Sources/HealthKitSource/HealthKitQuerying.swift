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

    /// 有样本的桶数（R-16-1）。
    ///
    /// `HKStatisticsOptions` 没有「计数」选项（已核对 iOS 26.2 SDK 的 HKStatistics.h：
    /// 只有 separateBySource / discreteAverage / discreteMin / discreteMax / cumulativeSum /
    /// mostRecent / duration），所以用 `HKStatisticsCollectionQuery(.discreteAverage)` 按桶聚合，
    /// 再数 `averageQuantity()` 非 nil 的桶——空桶的均值是 nil，这正是「有样本的桶」的定义。
    /// 规格 4.5：所有日间心率派生量都走这条桶聚合路径，不用 `HKSampleQuery` 全量拉取
    /// （Series 12 每天约 1.7 万条）。
    ///
    /// 桶从 `from` 起对齐（`anchorDate: from`）；最后一个桶可能不足 `bucketLength`，有样本照样计。
    /// 区间内没有匹配样本时 HealthKit 可能回调 `HKError.errorNoData`，归为 0 个桶；其它错误照抛。
    public func occupiedBucketCount(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> Int {
        // 桶长按整分钟交给 DateComponents；不是整分钟属于编程错误。
        precondition(
            bucketLength >= 60 && bucketLength.truncatingRemainder(dividingBy: 60) == 0,
            "桶长必须是整分钟"
        )
        guard let type = Self.quantityType(quantity) else { return 0 }
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])
        var interval = DateComponents()
        interval.minute = Int(bucketLength / 60)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: combined,
                options: .discreteAverage,
                anchorDate: from,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let error {
                    if let healthError = error as? HKError, healthError.code == .errorNoData {
                        continuation.resume(returning: 0)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                var occupied = 0
                collection?.enumerateStatistics(from: from, to: to) { statistics, _ in
                    if statistics.averageQuantity() != nil {
                        occupied += 1
                    }
                }
                continuation.resume(returning: occupied)
            }
            store.execute(query)
        }
    }

    /// 有样本的桶的统计值（阶段 3 Task 12，规格 10.4 五分钟桶）。
    ///
    /// 累计量走 `.cumulativeSum`，离散量走 `.discreteAverage`——`HKStatisticsCollectionQuery` 对累计量请求均值会抛
    /// NSException（见 `average` 的注释），所以选项按量分派，调用方不用知道哪种量能求什么。
    /// 桶从 `from` 起对齐（`anchorDate: from`）；`enumerateStatistics` 给出的空桶（`sumQuantity()` / `averageQuantity()` 为 nil）
    /// 不进结果。区间内没有任何匹配样本时 HealthKit 可能回调 `HKError.errorNoData`，归空字典；其它错误照抛。
    public func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        precondition(
            bucketLength >= 60 && bucketLength.truncatingRemainder(dividingBy: 60) == 0,
            "桶长必须是整分钟"
        )
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return [:] }
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])
        var interval = DateComponents()
        interval.minute = Int(bucketLength / 60)
        let isCumulative = Self.isCumulative(quantity)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: combined,
                options: isCumulative ? .cumulativeSum : .discreteAverage,
                anchorDate: from,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let error {
                    if let healthError = error as? HKError, healthError.code == .errorNoData {
                        continuation.resume(returning: [:])
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                var result: [Date: Double] = [:]
                collection?.enumerateStatistics(from: from, to: to) { statistics, _ in
                    let quantity = isCumulative ? statistics.sumQuantity() : statistics.averageQuantity()
                    if let quantity {
                        result[statistics.startDate] = quantity.doubleValue(for: unit)
                    }
                }
                continuation.resume(returning: result)
            }
            store.execute(query)
        }
    }

    /// 离散量的算术平均。
    ///
    /// 实机行为：区间内没有匹配样本时，`HKStatisticsQuery` 的回调给的是
    /// `HKError.errorNoData`（code 11），不是空的 statistics。这不是故障，是「没有数据」，
    /// 归为 nil；其它错误（未授权等）照常抛出。
    public func average(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return nil }
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type, quantitySamplePredicate: combined, options: .discreteAverage
            ) { _, statistics, error in
                if let error {
                    if let healthError = error as? HKError, healthError.code == .errorNoData {
                        continuation.resume(returning: nil)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                continuation.resume(returning: statistics?.averageQuantity()?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    /// 某类别最新一条样本的 `endDate`，只看 `allowedSources`。区间内没有匹配样本时 HealthKit 可能回调
    /// `HKError.errorNoData`，归 nil；其它错误照抛。
    public func latestSampleEnd(category: HealthCategory, allowedSources: [SourceDescriptor]) async throws -> Date? {
        let type = Self.categoryType(category)
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: sourcePredicate, limit: 1,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.endDate, ascending: false)]
            ) { _, samples, error in
                if let error {
                    if let healthError = error as? HKError, healthError.code == .errorNoData {
                        continuation.resume(returning: nil)
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }
                continuation.resume(returning: samples?.first?.endDate)
            }
            store.execute(query)
        }
    }

    /// 逐条离散样本。回调里只把 `(startDate, value)` 带出来：`HKSample` 不保证 Sendable。
    public func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] {
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return [] }
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: combined, limit: HKObjectQueryNoLimit,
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
                let pairs = (samples as? [HKQuantitySample] ?? []).map {
                    (date: $0.startDate, value: $0.quantity.doubleValue(for: unit))
                }
                continuation.resume(returning: pairs)
            }
            store.execute(query)
        }
    }

    /// 流量非 `.none` 的月经样本覆盖到的当地日。样本按 `[startDate, endDate]` 逐日展开（健康 app 一天一条，
    /// 第三方经期 app 可能一条跨几天），再按 `calendar` 归到零点、去重、升序。
    public func menstrualFlowDays(from: Date, to: Date) async throws -> [Date] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to)
        // 回调里只把 (start, end, value) 带出来：`HKSample` 不保证 Sendable。
        let spans: [(start: Date, end: Date, value: Int)] = try await withCheckedThrowingContinuation { continuation in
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
                let categories = (samples as? [HKCategorySample]) ?? []
                continuation.resume(returning: categories.map { ($0.startDate, $0.endDate, $0.value) })
            }
            store.execute(query)
        }
        return Self.flowDays(spans: spans, calendar: calendar, upTo: to)
    }

    // MARK: - 纯函数（可单测）

    /// 把 (start, end, value) 展开成流量非 `.none` 的当地日零点集合，升序。`end` 之后与 `upTo` 之后的日子不计。
    /// 值枚举用 iOS 18 起的 `HKCategoryValueVaginalBleeding`（`HKCategoryValueMenstrualFlow` 已废弃，原始值相同：none = 5）。
    static func flowDays(spans: [(start: Date, end: Date, value: Int)], calendar: Calendar, upTo: Date) -> [Date] {
        var days: Set<Date> = []
        for span in spans where span.value != HKCategoryValueVaginalBleeding.none.rawValue {
            var day = calendar.startOfDay(for: span.start)
            let last = calendar.startOfDay(for: max(span.start, span.end))
            while day <= last, day < upTo {
                days.insert(day)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        return days.sorted()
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

    /// 累计量（求和才有意义）还是离散量（均值才有意义）。HealthKit 的 `HKQuantityType.aggregationStyle` 也能回答，
    /// 但按枚举写死让 macOS 上的单测与文档都不依赖 HealthKit 对象。
    private static func isCumulative(_ quantity: HealthQuantity) -> Bool {
        switch quantity {
        case .stepCount, .appleStandTime: true
        case .walkingSpeed, .vo2Max, .restingHeartRate, .heartRate: false
        }
    }

    private static func categoryType(_ category: HealthCategory) -> HKCategoryType {
        switch category {
        case .sleepAnalysis: HKCategoryType(.sleepAnalysis)
        }
    }

    private static func quantityType(_ quantity: HealthQuantity) -> HKQuantityType? {
        switch quantity {
        case .stepCount: HKQuantityType(.stepCount)
        case .appleStandTime: HKQuantityType(.appleStandTime)
        case .walkingSpeed: HKQuantityType(.walkingSpeed)
        case .vo2Max: HKQuantityType(.vo2Max)
        case .restingHeartRate: HKQuantityType(.restingHeartRate)
        case .heartRate: HKQuantityType(.heartRate)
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
        case .heartRate: HKUnit.count().unitDivided(by: .minute())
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
    /// `WorkoutRecord.sport` 的字符串。阶段 3 Task 12 加了断续活动的各项（高尔夫、网球、球类），
    /// 名字与 `SceneConstants.Activity.intermittentSports` 逐一对应——活动识别的 `isIntermittentWorkout`
    ///（规格 10.4「断续 = HealthKit 锻炼类型为 golf / tennis / 球类」）靠这里的名字对照，映成 "other" 就认不出来。
    var name: String {
        switch self {
        case .running: "running"
        case .walking: "walking"
        case .hiking: "hiking"
        case .cycling: "cycling"
        case .traditionalStrengthTraining, .functionalStrengthTraining: "strength"
        case .golf: "golf"
        case .tennis: "tennis"
        case .badminton: "badminton"
        case .squash: "squash"
        case .racquetball: "racquetball"
        case .tableTennis: "tableTennis"
        case .basketball: "basketball"
        case .soccer: "soccer"
        case .americanFootball: "americanFootball"
        case .baseball: "baseball"
        case .softball: "softball"
        case .volleyball: "volleyball"
        case .handball: "handball"
        case .cricket: "cricket"
        case .rugby: "rugby"
        case .hockey: "hockey"
        case .lacrosse: "lacrosse"
        default: "other"
        }
    }
}
#endif
