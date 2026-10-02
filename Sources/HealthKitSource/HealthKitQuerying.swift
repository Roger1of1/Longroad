#if canImport(HealthKit)
import Foundation
import HealthKit
import os
import VitalsCore

/// 真实的 HealthKit 实现。薄封装，逻辑都在 `HealthKitSource` 里。
public struct HealthKitQuerying: HealthQuerying {
    private let store: HKHealthStore
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "healthkit-query")
    /// 各样本类型（键为 `HKObjectType.identifier`）的 `HKSource` 对象，供来源谓词复用。
    ///
    /// 来源谓词要的是 `HKSource` 对象而不是 bundle id，原先每条数据查询前都先跑一次 `HKSourceQuery` 换对象，
    /// 全 app 的 HealthKit 往返因此翻倍；来源集合在一次启动内几乎不变，缓存下来即可。`sources(forQuantity:)`
    ///（`HealthKitSource.refreshSourceCache()` 逐量调用）顺带回填，所以刷新来源缓存就是刷新这一层。
    /// `HKSource` 是 NS_SWIFT_SENDABLE 的不可变对象；锁是引用语义，结构体的各个副本共享同一份状态。
    private let liveSources = OSAllocatedUnfairLock<[String: [HKSource]]>(initialState: [:])
    /// Apple 设备来源（`com.apple.health.<UUID>`）的设备，按 bundle id：一个这样的来源就是一台设备，型号不会变，探到一次就一直用
    ///（实地核对 1，`SourceDescriptor` 的类型注释）。只存探到的；探不到的下次刷新来源时再探。
    private let deviceSources = OSAllocatedUnfairLock<[String: SourceDescriptor]>(initialState: [:])

    public init(store: HKHealthStore = HKHealthStore(), calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
    }

    /// 写过该量样本的全部来源；Apple 设备来源带上设备（`productType` / `deviceModel`，探该来源最近的一条样本），其余来源不探。
    public func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        let type = Self.quantityType(quantity)
        let sources = try await querySources(for: type)
        liveSources.withLock { $0[type.identifier] = sources }
        var descriptors: [SourceDescriptor] = []
        for source in sources {
            guard SourceAllowlist.isAppleDeviceBundle(source.bundleIdentifier) else {
                descriptors.append(SourceDescriptor(bundleIdentifier: source.bundleIdentifier, name: source.name))
                continue
            }
            descriptors.append(try await deviceSource(source, type: type))
        }
        return descriptors
    }

    /// Apple 设备来源的描述：缓存里有就用；没有就取它在 `type` 上最近的一条样本读 `sourceRevision.productType` 与 `device?.model`。
    /// 探不到样本（`errorNoData` 或空）两个字段为 nil、不缓存（`SourceAllowlist` 判为认不出的设备，不进任何量）；其余错误照抛。
    private func deviceSource(_ source: HKSource, type: HKSampleType) async throws -> SourceDescriptor {
        if let cached = deviceSources.withLock({ $0[source.bundleIdentifier] }) { return cached }
        let predicate = HKQuery.predicateForObjects(from: [source])
        let probe: (productType: String?, deviceModel: String?)? = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: predicate, limit: 1,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.endDate, ascending: false)]
            ) { _, samples, error in
                continuation.resume(with: Self.outcome(error: error, empty: nil) {
                    samples?.first.map { (productType: $0.sourceRevision.productType, deviceModel: $0.device?.model) }
                })
            }
            store.execute(query)
        }
        let descriptor = SourceDescriptor(
            bundleIdentifier: source.bundleIdentifier, name: source.name,
            productType: probe?.productType, deviceModel: probe?.deviceModel
        )
        if descriptor.productType != nil || descriptor.deviceModel != nil {
            deviceSources.withLock { $0[source.bundleIdentifier] = descriptor }
        }
        return descriptor
    }

    public func sum(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        let type = Self.quantityType(quantity)
        let unit = Self.unit(quantity)
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type, quantitySamplePredicate: combined, options: .cumulativeSum
            ) { _, statistics, error in
                continuation.resume(with: Self.sumOutcome(statistics, error: error, unit: unit))
            }
            store.execute(query)
        }
    }

    public func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        let type = Self.quantityType(quantity)
        let unit = Self.unit(quantity)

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
                continuation.resume(with: Self.latestSampleOutcome(samples, error: error, unit: unit))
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
                    continuation.resume(throwing: Self.normalized(error))
                    return
                }
                let records = (samples as? [HKWorkout] ?? []).map(Self.record(from:))
                continuation.resume(returning: records)
            }
            store.execute(query)
        }
    }

    /// 有样本的桶的统计值（阶段 3 Task 12，规格 10.4 五分钟桶；R-16-1 的心率桶数 = 结果的 `count`）。
    ///
    /// 累计量走 `.cumulativeSum`，离散量走 `.discreteAverage`——`HKStatisticsCollectionQuery` 对累计量请求均值会抛
    /// NSException（见 `average` 的注释），所以选项按量分派，调用方不用知道哪种量能求什么。
    /// `HKStatisticsOptions` 没有「计数」选项（已核对 iOS 26.2 SDK 的 HKStatistics.h），所以「有样本的心率桶数」
    /// 就是这里 `averageQuantity()` 非 nil 的桶数——空桶的均值是 nil。
    /// 桶从 `from` 起对齐（`anchorDate: from`），最后一个桶可能不足 `bucketLength`，有样本照样出现；
    /// `enumerateStatistics` 给出的空桶（`sumQuantity()` / `averageQuantity()` 为 nil）不进结果。
    /// 区间内没有任何匹配样本时 HealthKit 可能回调 `HKError.errorNoData`，归空字典；其它错误照抛。
    public func bucketStatistics(
        quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval,
        allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        precondition(
            bucketLength >= 60 && bucketLength.truncatingRemainder(dividingBy: 60) == 0,
            "桶长必须是整分钟"
        )
        let type = Self.quantityType(quantity)
        let unit = Self.unit(quantity)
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
                continuation.resume(with: Self.outcome(error: error, empty: [:]) {
                    var result: [Date: Double] = [:]
                    collection?.enumerateStatistics(from: from, to: to) { statistics, _ in
                        let quantity = isCumulative ? statistics.sumQuantity() : statistics.averageQuantity()
                        if let quantity {
                            result[statistics.startDate] = quantity.doubleValue(for: unit)
                        }
                    }
                    return result
                })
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
        let type = Self.quantityType(quantity)
        let unit = Self.unit(quantity)
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type, quantitySamplePredicate: combined, options: .discreteAverage
            ) { _, statistics, error in
                continuation.resume(with: Self.outcome(error: error, empty: nil) {
                    statistics?.averageQuantity()?.doubleValue(for: unit)
                })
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
                continuation.resume(with: Self.outcome(error: error, empty: nil) { samples?.first?.endDate })
            }
            store.execute(query)
        }
    }

    /// 逐条离散样本。回调里只把 `(startDate, value)` 带出来：`HKSample` 不保证 Sendable。
    public func samples(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [(date: Date, value: Double)] {
        let type = Self.quantityType(quantity)
        let unit = Self.unit(quantity)
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: combined, limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: true)]
            ) { _, samples, error in
                continuation.resume(with: Self.outcome(error: error, empty: []) {
                    (samples as? [HKQuantitySample] ?? []).map {
                        (date: $0.startDate, value: $0.quantity.doubleValue(for: unit))
                    }
                })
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
                continuation.resume(with: Self.outcome(error: error, empty: []) {
                    ((samples as? [HKCategorySample]) ?? []).map { (start: $0.startDate, end: $0.endDate, value: $0.value) }
                })
            }
            store.execute(query)
        }
        return Self.flowDays(spans: spans, calendar: calendar, upTo: to)
    }

    // MARK: - 生殖健康（阶段 7 Task 34）

    /// 三类各查一次（`HKSampleQuery` 一次只查一个类型），合起来按开始时刻升序。谓词不带 `strictStartDate`：跨 `from` 开始的进行中区间也要。
    public func reproductiveStatusSamples(from: Date, to: Date) async throws -> [ReproductiveStatusSample] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to)
        var samples: [ReproductiveStatusSample] = []
        for category in [HealthCategory.contraceptive, .pregnancy, .lactation] {
            // 回调里只把 (start, end, value) 带出来：`HKSample` 不保证 Sendable。
            let spans: [(start: Date, end: Date, value: Int)] = try await withCheckedThrowingContinuation { continuation in
                let query = HKSampleQuery(
                    sampleType: Self.categoryType(category), predicate: predicate,
                    limit: HKObjectQueryNoLimit,
                    sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: true)]
                ) { _, results, error in
                    continuation.resume(with: Self.outcome(error: error, empty: []) {
                        ((results as? [HKCategorySample]) ?? []).map { (start: $0.startDate, end: $0.endDate, value: $0.value) }
                    })
                }
                store.execute(query)
            }
            samples += spans.map { ReproductiveStatusSample(category: category, start: $0.start, end: $0.end, value: $0.value) }
        }
        return samples.sorted { $0.start < $1.start }
    }

    // MARK: - Apple 夜间来源（阶段 7 车道 I Task 30）

    /// 写过某类别样本的全部来源；Apple 设备来源带设备（同 `sources(forQuantity:)`）。
    public func sources(forCategory category: HealthCategory) async throws -> [SourceDescriptor] {
        let type = Self.categoryType(category)
        let sources = try await querySources(for: type)
        liveSources.withLock { $0[type.identifier] = sources }
        var descriptors: [SourceDescriptor] = []
        for source in sources {
            guard SourceAllowlist.isAppleDeviceBundle(source.bundleIdentifier) else {
                descriptors.append(SourceDescriptor(bundleIdentifier: source.bundleIdentifier, name: source.name))
                continue
            }
            descriptors.append(try await deviceSource(source, type: type))
        }
        return descriptors
    }

    /// 睡眠分期样本。回调里只带出 (值, 起止, 时区名, 设备型号)：`HKSample` 不保证 Sendable。
    public func sleepStageSamples(from: Date, to: Date, allowedSources: [SourceDescriptor]) async throws -> [SleepStageSample] {
        let type = Self.categoryType(.sleepAnalysis)
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])
        let rows: [(value: Int, start: Date, end: Date, zone: String?, product: String?)] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: combined, limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: true)]
            ) { _, samples, error in
                continuation.resume(with: Self.outcome(error: error, empty: []) {
                    ((samples as? [HKCategorySample]) ?? []).map {
                        (
                            value: $0.value, start: $0.startDate, end: $0.endDate,
                            zone: $0.metadata?[HKMetadataKeyTimeZone] as? String, product: $0.sourceRevision.productType
                        )
                    }
                })
            }
            store.execute(query)
        }
        return rows.compactMap { row in
            guard let stage = Self.sleepStage(rawValue: row.value) else { return nil }
            let zone = row.zone.flatMap(TimeZone.init(identifier:)) ?? calendar.timeZone
            return SleepStageSample(
                stage: stage, start: row.start, end: row.end,
                timezoneOffset: TimeInterval(zone.secondsFromGMT(for: row.start)), sourceProductType: row.product
            )
        }
    }

    /// RMSSD 的原始标识符（iOS 27；当前 SDK 没有符号，裁定 R-P7-I12）。字符串按 HealthKit 的命名惯例拼，实机第 36 项核实。
    static let rmssdIdentifier = HKQuantityTypeIdentifier(rawValue: "HKQuantityTypeIdentifierHeartRateVariabilityRMSSD")

    /// 本系统有 RMSSD 类型时的类型对象；没有为 nil（`quantityType(forIdentifier:)` 对未知标识符返回 nil，不崩溃）。
    static var rmssdType: HKQuantityType? {
        HKObjectType.quantityType(forIdentifier: rmssdIdentifier)
    }

    /// Apple Watch 写的 RMSSD：先枚举该类型的来源、只留手表，再按区间取样本（毫秒）。
    public func rmssdSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)]? {
        guard let type = Self.rmssdType else { return nil }
        let sources = try await querySources(for: type)
        liveSources.withLock { $0[type.identifier] = sources }
        var watches: [SourceDescriptor] = []
        for source in sources where SourceAllowlist.isAppleDeviceBundle(source.bundleIdentifier) {
            let descriptor = try await deviceSource(source, type: type)
            if SourceAllowlist.classify(descriptor) == .appleWatch { watches.append(descriptor) }
        }
        guard !watches.isEmpty else { return [] }
        let sourcePredicate = try await predicate(for: type, allowing: watches)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])
        let unit = HKUnit.secondUnit(with: .milli)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: combined, limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(keyPath: \HKSample.startDate, ascending: true)]
            ) { _, samples, error in
                continuation.resume(with: Self.outcome(error: error, empty: []) {
                    (samples as? [HKQuantitySample] ?? []).map { (date: $0.startDate, value: $0.quantity.doubleValue(for: unit)) }
                })
            }
            store.execute(query)
        }
    }

    /// `HKCategoryValueSleepAnalysis` 的原始值 → 分期；认不出的值（以后新增的）丢弃。
    static func sleepStage(rawValue: Int) -> SleepStageSample.Stage? {
        guard let value = HKCategoryValueSleepAnalysis(rawValue: rawValue) else { return nil }
        switch value {
        case .inBed: return .inBed
        case .asleepUnspecified: return .asleepUnspecified
        case .awake: return .awake
        case .asleepCore: return .asleepCore
        case .asleepDeep: return .asleepDeep
        case .asleepREM: return .asleepREM
        @unknown default: return nil
        }
    }

    // MARK: - 纯函数（可单测）

    /// 查询回调的统一分流：没有错误时读结果；`HKError.errorNoData`（区间内没有匹配样本——实机上 `HKStatisticsQuery`
    /// 无样本时就这样回调，code 11）不是故障，归 `empty`；其它错误照抛，锁屏归一见 `normalized(_:)`。
    static func outcome<Value>(
        error: (any Error)?, empty: Value, value: () -> Value
    ) -> Result<Value, any Error> {
        guard let error else { return .success(value()) }
        if let healthError = error as? HKError, healthError.code == .errorNoData { return .success(empty) }
        return .failure(normalized(error))
    }

    /// 抛给调用方之前的错误归一：`HKError.errorDatabaseInaccessible`（受保护数据不可读——设备锁定，code 6）→
    /// `HealthSourceError.protectedDataUnavailable`，其余原样。场景服务据此把「刷新开头还解锁、读到一半才锁上」的竞态
    /// 归到锁屏静默退出，不当成「读不到」去画线稿、落 degraded。所有回调的出错路径都经这里。
    static func normalized(_ error: any Error) -> any Error {
        if let healthError = error as? HKError, healthError.code == .errorDatabaseInaccessible {
            return HealthSourceError.protectedDataUnavailable
        }
        return error
    }

    /// `sum` 的回调结果：窗口总和；没有样本（statistics 为空或 `errorNoData`）为 nil。
    ///
    /// 修复（第二波 D 组）：原先的日桶求和路径把 `errorNoData` 直接抛出，没戴表的白天（站立零样本）会让整条
    /// `AppleDailyRecord` 抛错、五个量一起丢；`appleDaily` 的契约是各量独立缺失。
    static func sumOutcome(
        _ statistics: HKStatistics?, error: (any Error)?, unit: HKUnit
    ) -> Result<Double?, any Error> {
        outcome(error: error, empty: nil) { statistics?.sumQuantity()?.doubleValue(for: unit) }
    }

    /// `latestSample` 的回调结果：按 `startDate` 降序取到的第一条的值；没有样本（空数组或 `errorNoData`）为 nil。
    ///
    /// 修复（第二波 D 组）：原先 `errorNoData` 直接抛出，当天没有 VO2 max 估计就会让整条 `AppleDailyRecord` 抛错。
    static func latestSampleOutcome(
        _ samples: [HKSample]?, error: (any Error)?, unit: HKUnit
    ) -> Result<Double?, any Error> {
        outcome(error: error, empty: nil) { (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit) }
    }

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
        let live = try await sources(for: type, covering: identifiers)
        let matched = live.filter { identifiers.contains($0.bundleIdentifier) }
        guard !matched.isEmpty else { return NSPredicate(value: false) }
        return HKQuery.predicateForObjects(from: Set(matched))
    }

    /// `type` 的来源对象：缓存里的来源覆盖了全部 `identifiers` 才算命中，否则现查一次 `HKSourceQuery` 并回填。
    ///
    /// 「覆盖」这一条让缓存不会比白名单旧：白名单来自 `refreshSourceCache()` 的枚举，那次枚举已经回填了各个量；
    /// 锻炼 / 睡眠这类不在枚举里的类型首次查询、或白名单里出现缓存里没有的来源（新配对的手表）时照旧现查，
    /// 与缓存之前逐次现查的结果一致。
    private func sources(for type: HKSampleType, covering identifiers: Set<String>) async throws -> [HKSource] {
        let key = type.identifier
        if let cached = liveSources.withLock({ $0[key] }),
           identifiers.isSubset(of: Set(cached.map(\.bundleIdentifier))) {
            return cached
        }
        let fresh = try await querySources(for: type)
        liveSources.withLock { $0[key] = fresh }
        return fresh
    }

    /// 一次 `HKSourceQuery`：写过 `type` 样本的全部来源。
    private func querySources(for type: HKSampleType) async throws -> [HKSource] {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKSourceQuery(sampleType: type, samplePredicate: nil) { _, sources, error in
                if let error {
                    continuation.resume(throwing: Self.normalized(error))
                } else {
                    continuation.resume(returning: Array(sources ?? []))
                }
            }
            store.execute(query)
        }
    }

    /// 累计量（求和才有意义）还是离散量（均值才有意义）。HealthKit 的 `HKQuantityType.aggregationStyle` 也能回答，
    /// 但按枚举写死让 macOS 上的单测与文档都不依赖 HealthKit 对象（`HealthKitQueryingMappingTests` 对照 `aggregationStyle` 核过）。
    static func isCumulative(_ quantity: HealthQuantity) -> Bool {
        switch quantity {
        case .stepCount, .appleStandTime, .pushCount, .activeEnergyBurned: true
        case .walkingSpeed, .vo2Max, .restingHeartRate, .heartRate, .walkingHeartRateAverage, .heartRateRecoveryOneMinute,
             .heartRateVariabilitySDNN, .respiratoryRate, .oxygenSaturation, .appleSleepingWristTemperature, .physicalEffort: false
        }
    }

    /// 查询层的类别 → HealthKit 类型（授权页的读项表 `HealthReadItem.objectType` 也用它）。
    static func categoryType(_ category: HealthCategory) -> HKCategoryType {
        switch category {
        case .sleepAnalysis: HKCategoryType(.sleepAnalysis)
        case .contraceptive: HKCategoryType(.contraceptive)
        case .pregnancy: HKCategoryType(.pregnancy)
        case .lactation: HKCategoryType(.lactation)
        }
    }

    /// 查询层的量 → HealthKit 类型（授权页的读项表 `HealthReadItem.objectType` 也用它）。
    static func quantityType(_ quantity: HealthQuantity) -> HKQuantityType {
        switch quantity {
        case .stepCount: HKQuantityType(.stepCount)
        case .appleStandTime: HKQuantityType(.appleStandTime)
        case .walkingSpeed: HKQuantityType(.walkingSpeed)
        case .vo2Max: HKQuantityType(.vo2Max)
        case .restingHeartRate: HKQuantityType(.restingHeartRate)
        case .heartRate: HKQuantityType(.heartRate)
        case .walkingHeartRateAverage: HKQuantityType(.walkingHeartRateAverage)
        case .heartRateRecoveryOneMinute: HKQuantityType(.heartRateRecoveryOneMinute)
        case .pushCount: HKQuantityType(.pushCount)
        case .heartRateVariabilitySDNN: HKQuantityType(.heartRateVariabilitySDNN)
        case .respiratoryRate: HKQuantityType(.respiratoryRate)
        case .oxygenSaturation: HKQuantityType(.oxygenSaturation)
        case .appleSleepingWristTemperature: HKQuantityType(.appleSleepingWristTemperature)
        case .activeEnergyBurned: HKQuantityType(.activeEnergyBurned)
        case .physicalEffort: HKQuantityType(.physicalEffort)
        }
    }

    static func unit(_ quantity: HealthQuantity) -> HKUnit {
        switch quantity {
        case .stepCount: .count()
        case .appleStandTime: .minute()
        case .walkingSpeed: HKUnit.meter().unitDivided(by: .second())
        case .vo2Max: HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        case .restingHeartRate, .heartRate, .walkingHeartRateAverage, .heartRateRecoveryOneMinute:
            HKUnit.count().unitDivided(by: .minute())
        case .pushCount: .count()
        case .heartRateVariabilitySDNN: HKUnit.secondUnit(with: .milli)
        case .respiratoryRate: HKUnit.count().unitDivided(by: .minute())
        case .oxygenSaturation: .percent()
        case .appleSleepingWristTemperature: .degreeCelsius()
        case .activeEnergyBurned: .kilocalorie()
        case .physicalEffort: metsUnit
        }
    }

    /// 阶段 7 Task 4 起带上元数据：活动类别（`WorkoutActivityKindTable`）、平均 METs、气温（°C）、活动能量。都只读出来，不进引擎。
    private static func record(from workout: HKWorkout) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("apple:\(workout.uuid.uuidString)"),
            start: workout.startDate,
            end: workout.endDate,
            sport: workout.workoutActivityType.name,
            strain: nil,
            zoneDurations: zoneDurations(from: workout),
            source: .appleWatch,
            activityKind: WorkoutActivityKindTable.kind(of: workout.workoutActivityType),
            averageMETs: averageMETs(metadata: workout.metadata),
            weatherTemperatureCelsius: weatherTemperatureCelsius(metadata: workout.metadata),
            activeEnergyKilocalories: workout.statistics(for: HKQuantityType(.activeEnergyBurned))?
                .sumQuantity()?.doubleValue(for: .kilocalorie())
        )
    }

    /// `HKMetadataKeyAverageMETs` 的单位：kcal/(kg·h)（HealthKit 文档的写法；1 MET 的定义量）。
    static var metsUnit: HKUnit {
        HKUnit.kilocalorie().unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .hour()))
    }

    /// 锻炼元数据里的平均 METs；没有这个键、值不是 `HKQuantity` 或单位对不上（第三方写错）时 nil——`doubleValue(for:)`
    /// 遇到不相容的单位会抛 Objective-C 异常，必须先问 `is(compatibleWith:)`。
    static func averageMETs(metadata: [String: Any]?) -> Double? {
        guard let quantity = metadata?[HKMetadataKeyAverageMETs] as? HKQuantity, quantity.is(compatibleWith: metsUnit) else {
            return nil
        }
        return quantity.doubleValue(for: metsUnit)
    }

    /// 锻炼元数据里的气温换算成 °C。手表按用户的地区写 °F 或 °C；换算交给 HealthKit 的单位系统（不自己写 (F − 32) × 5 / 9），
    /// 不相容的单位同上归 nil。
    static func weatherTemperatureCelsius(metadata: [String: Any]?) -> Double? {
        guard let quantity = metadata?[HKMetadataKeyWeatherTemperature] as? HKQuantity,
              quantity.is(compatibleWith: .degreeCelsius()) else {
            return nil
        }
        return quantity.doubleValue(for: .degreeCelsius())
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
