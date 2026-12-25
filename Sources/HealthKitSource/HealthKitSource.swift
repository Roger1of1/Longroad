import Foundation
import os
import SceneEngine
import VitalsCore

/// HealthKit 侧的唯一入口。所有查询都带来源谓词。
public actor HealthKitSource {
    /// 规格 4.5：所有日间心率派生量用 `HKStatisticsCollectionQuery` 按 **5 分钟桶**聚合（`VitalsCore.HealthBuckets.length`）。
    /// R-16-1：`AppleDailyRecord.heartSampleCount` = 窗口内有心率样本的桶数；
    /// `DataQualityAssessor.minimumHeartBuckets`（120）× 本值 = 10 小时。
    public static let heartRateBucketLength: TimeInterval = HealthBuckets.length

    /// R-16-2：`appleStandTime` 在 `HealthKitQuerying.unit(_:)` 里以分钟计，
    /// `AppleDailyRecord.standHours` 以小时的连续值计。
    private static let minutesPerHour = 60.0

    private let querying: any HealthQuerying
    /// 日间静息心率「窗起点所在当地日」与次日 04:00 定稿时刻用的日历（`finalRestingHeartRate(on:now:)`）。
    /// 生产传 app 的日历，与 `HealthKitQuerying` 取 VO2 max「窗口起点那一天」的是同一个。Replaced when the device's time zone
    /// changes (`adopt(calendar:)`).
    private var calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "healthkit")
    private var sourceCache: [HealthQuantity: [SourceDescriptor]] = [:]
    private var workoutSourceCache: [SourceDescriptor]?
    /// 每个量白名单过滤前的原始来源列表（来源诊断 `sourceReport` 与 `hasWhoopStepWrites()` 用）。
    ///
    /// 修复轮次 1：`hasWhoopStepWrites()` 曾经用跨全部五个量的并集
    /// （`allSourcesSeen`）判断，导致 WHOOP 只要在任意一个被跟踪的量里出现
    /// 就会被判定成"在写步数"——而规格 4.5 说 WHOOP 本来就每天写一条睡眠期
    /// 静息心率，这会让用户被反复提示去关一个他根本没开的步数写入权限。
    /// 所以它只看步数那一个量，而且必须是"过滤前"的原始列表，因为 WHOOP 恰恰是会被步数白名单
    /// （`SourceAllowlist.isAllowed(_:for: .stepCount)`）过滤掉的那个来源。
    private var rawSources: [HealthQuantity: [SourceDescriptor]] = [:]
    /// The refresh in flight: concurrent callers (a settlement and a backfill of the same trigger) share it.
    private var sourceRefresh: Task<Bool, any Error>?
    /// How often the lists were forgotten (`forgetSources()`): a refresh that began before writes nothing.
    private var sourceEpoch = 0

    /// - `calendar`：见同名属性。缺省 `.current` 与 `HealthKitQuerying.init` 的缺省一致；测试传固定时区的日历。
    public init(querying: any HealthQuerying, calendar: Calendar = .current) {
        self.querying = querying
        self.calendar = calendar
    }

    /// The device's time zone changed (29 October 2026): the composition root swaps the calendar while no pipeline runs
    /// (`AppEnvironment`), so later reads take local days from `calendar`, here and in the query layer.
    public func adopt(calendar: Calendar) {
        self.calendar = calendar
        querying.adopt(calendar: calendar)
    }

    /// 枚举每个量的来源并缓存。app 启动时调用一次。
    ///
    /// 认不出设备的 Apple 设备来源（`SourceCategory.otherAppleDevice`）照常被白名单挡掉，但记一条 notice——实地核对 1 之前步速来源
    /// 就是这样无声消失的。DEBUG 构建另把每个量的来源分类逐条记下（`HealthSourceReportRow.logLine`，不含健康数值与设备 UUID），
    /// 供实机核对 `docs/field-validation.md` 第 5b 项。
    ///
    /// 阶段 7 Task 4 的补充量（`HealthQuantity.isSupplementary`）枚举来源出错时按「没有来源」处理、记一条 notice，不让整次刷新失败
    ///（裁定 R-P7-G3：升级后还没弹过新读项的授权页、或用户没允许，原有的量照常）；锁屏照抛。
    ///
    /// Also before every settlement and backfill read (29 October 2026, `TriggerHub`): a Watch paired while the process lives is
    /// otherwise missing from every quantity's list until relaunch, while `appleNights` lists sleep sources afresh, so its nights came
    /// in without heart rate, HRV, SpO₂, respiratory rate and temperature. A failed refresh keeps the old lists: a throw changes
    /// nothing, and a tolerated failure of one quantity keeps that quantity's last list (none before the first refresh). Concurrent
    /// calls share one refresh. Returns whether an allowed list changed since the last refresh (false on the first).
    @discardableResult
    public func refreshSourceCache() async throws -> Bool {
        if let sourceRefresh { return try await sourceRefresh.value }
        let refresh = Task { try await self.enumerateAllSources() }
        sourceRefresh = refresh
        defer {
            if sourceRefresh == refresh { sourceRefresh = nil }
        }
        return try await refresh.value
    }

    /// The lists as before the first refresh; one in flight ends in `sourceCacheNotReady` and writes nothing (25 December 2026, D-UI-25).
    /// After "Delete all data" and "Look around first": the buckets, the workouts and the day's figures are read through these lists by
    /// whoever asks, a focus session begun from the widget included, and without them every such read throws `sourceCacheNotReady`.
    public func forgetSources() {
        sourceEpoch += 1
        sourceRefresh = nil
        sourceCache = [:]
        rawSources = [:]
        workoutSourceCache = nil
    }

    /// One refresh (`refreshSourceCache()`).
    private func enumerateAllSources() async throws -> Bool {
        let signposter = HealthKitSignposts.healthKit
        let interval = signposter.beginInterval("sourceRefresh", id: signposter.makeSignpostID())
        defer { signposter.endInterval("sourceRefresh", interval) }
        let epoch = sourceEpoch
        var cache: [HealthQuantity: [SourceDescriptor]] = [:]
        var raw: [HealthQuantity: [SourceDescriptor]] = [:]
        var seen: Set<SourceDescriptor> = []
        for quantity in HealthQuantity.allCases {
            let sources = try await enumerateSources(quantity) ?? rawSources[quantity] ?? []
            seen.formUnion(sources)
            raw[quantity] = sources
            cache[quantity] = SourceAllowlist.filter(sources, for: quantity)
        }
        guard epoch == sourceEpoch else { throw HealthSourceError.sourceCacheNotReady }
        let changed = !sourceCache.isEmpty && cache != sourceCache
        if changed {
            let quantities = HealthQuantity.allCases.filter { cache[$0] != sourceCache[$0] }.map(\.rawValue).joined(separator: ", ")
            logger.notice("Allowed HealthKit sources changed for \(quantities, privacy: .public)")
        }
        sourceCache = cache
        rawSources = raw
        workoutSourceCache = SourceAllowlist.workoutSources(Array(seen))
        let unidentified = seen.filter { SourceAllowlist.classify($0) == .otherAppleDevice }.count
        if unidentified > 0 {
            logger.notice("有 \(unidentified, privacy: .public) 个 Apple 设备来源认不出是 iPhone 还是手表，不进任何量")
        }
        logger.info("来源缓存刷新完成，共 \(seen.count) 个来源")
        #if DEBUG
        for row in Self.reportRows(rawSources: raw, daysWithSamples: [:]) {
            logger.debug("来源：\(row.logLine, privacy: .public)")
        }
        #endif
        return changed
    }

    /// 一个量的原始来源。补充量出错（锁屏除外）为 nil：the caller keeps the last list (none before the first refresh), see
    /// `refreshSourceCache()`.
    private func enumerateSources(_ quantity: HealthQuantity) async throws -> [SourceDescriptor]? {
        guard quantity.toleratesSourceErrors else { return try await querying.sources(forQuantity: quantity) }
        do {
            return try await querying.sources(forQuantity: quantity)
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice(
                "\(quantity.rawValue, privacy: .public) 的来源枚举失败，按没有来源处理（只影响这个补充量）：\(String(describing: error), privacy: .public)"
            )
            return nil
        }
    }

    /// WHOOP 是否在往 Health 写步数。规格 4.4：存在则在长期页提示用户关闭。
    ///
    /// 只看步数这一个量的原始来源，不看其它量——否则 WHOOP 写的睡眠期静息
    /// 心率会被误判成步数写入（修复轮次 1，详见 `rawSources` 的注释）。
    public func hasWhoopStepWrites() throws -> Bool {
        guard !sourceCache.isEmpty else { throw HealthSourceError.sourceCacheNotReady }
        return (rawSources[.stepCount] ?? []).contains { SourceAllowlist.classify($0) == .whoop }
    }

    // MARK: - 来源诊断（实地核对 1）

    /// 每个量的每个原始来源一行：分类、是否进白名单、设备字段，以及近 `days` 个当地日里有样本的天数（按该来源单独查一张日桶统计表，
    /// 只数有样本的桶，不读数值）。只给计数，不含健康数值；来源写法经 `SourceAllowlist.redactedBundle`（没有设备 UUID、没有第三方 app 名）。
    /// 用户主动分享的诊断报告（`DiagnosticsReportBuilder` 的「HealthKit sources」一节）用它核对第 5b 项（哪台设备写了哪个量）与「手表是不是每天都在记心率」。
    /// 来源缓存未就绪照抛；某个来源的日桶查询抛错时该行的天数为 nil，其余照常（诊断不能因为一个量失败）。
    public func sourceReport(now: Date, days: Int = 7) async throws -> [HealthSourceReportRow] {
        guard !sourceCache.isEmpty else { throw HealthSourceError.sourceCacheNotReady }
        let today = calendar.startOfDay(for: now)
        guard days > 0, let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) else {
            return Self.reportRows(rawSources: rawSources, daysWithSamples: [:])
        }
        var counts: [HealthSourceReportRow.Key: Int] = [:]
        for quantity in HealthQuantity.allCases {
            for source in rawSources[quantity] ?? [] {
                let buckets = try? await querying.bucketStatistics(
                    quantity: quantity, from: start, to: now, bucketLength: Self.dayBucketLength, allowedSources: [source]
                )
                if let buckets {
                    counts[HealthSourceReportRow.Key(quantity: quantity, bundleIdentifier: source.bundleIdentifier)] = buckets.count
                }
            }
        }
        return Self.reportRows(rawSources: rawSources, daysWithSamples: counts)
    }

    /// 来源诊断的日桶长（秒）。按 `from` 起的 24 小时切，跨夏令时那天差一小时，对「有没有样本」无碍。
    static let dayBucketLength: TimeInterval = 86_400

    /// 纯函数：原始来源 → 诊断行，按 `HealthQuantity.allCases` 的顺序，同一量内按来源的原始顺序。
    static func reportRows(
        rawSources: [HealthQuantity: [SourceDescriptor]], daysWithSamples: [HealthSourceReportRow.Key: Int]
    ) -> [HealthSourceReportRow] {
        HealthQuantity.allCases.flatMap { quantity in
            (rawSources[quantity] ?? []).map { source in
                let category = SourceAllowlist.classify(source)
                return HealthSourceReportRow(
                    quantity: quantity,
                    source: SourceAllowlist.redactedBundle(source.bundleIdentifier),
                    category: category,
                    isAllowed: SourceAllowlist.isAllowed(category, for: quantity),
                    productType: source.productType,
                    deviceModel: source.deviceModel,
                    daysWithSamples: daysWithSamples[HealthSourceReportRow.Key(quantity: quantity, bundleIdentifier: source.bundleIdentifier)]
                )
            }
        }
    }

    /// 阶段 7 Task 4 起每条带元数据（活动类别、平均 METs、气温、活动能量；只读出来，不进引擎）。DEBUG 构建逐条记下哪几项读到了
    ///（只写有 / 无与类别，不写数值），供实机核对 `docs/field-validation.md` 第 5d 项。
    public func appleWorkouts(from: Date, to: Date) async throws -> [WorkoutRecord] {
        guard let allowed = workoutSourceCache else {
            throw HealthSourceError.sourceCacheNotReady
        }
        guard !allowed.isEmpty else { return [] }
        let records = try await querying.workouts(from: from, to: to, allowedSources: allowed)
        #if DEBUG
        for record in records {
            logger.debug(
                "锻炼元数据：\(record.sport ?? "—", privacy: .public) → \(record.activityKind?.rawValue ?? "—", privacy: .public)，METs \(record.averageMETs == nil ? "无" : "有", privacy: .public)、气温 \(record.weatherTemperatureCelsius == nil ? "无" : "有", privacy: .public)、活动能量 \(record.activeEnergyKilocalories == nil ? "无" : "有", privacy: .public)"
            )
        }
        #endif
        return records
    }

    // MARK: - Apple 日聚合（规格 4.2 / 4.3 / 4.4）

    /// 一个周期白天窗口 `[window.lowerBound, window.upperBound)` 内的 Apple 聚合。
    ///
    /// 六个量各自独立缺失（规格 4.4：缺失不插值）：某个量没有白名单内的来源、或区间内
    /// 没有样本，该字段就是 nil，其余字段照常。`fetchedAt` 由调用方注入（编排器持有 `now`），
    /// 这里不读系统时钟。任何一个查询抛错（未授权、缓存未就绪）整体抛出，不吞——
    /// 「读不到」要让编排器落 degraded 事件。
    ///
    /// 六个查询互不依赖，并发发出（每个都是一次 healthd 往返，串行只是把延迟相加）；结果按原先的
    /// 串行顺序（步数、站立、步速、VO2 max、心率桶，阶段 4 加的日间 RHR 排最后）逐个取，几个同时抛错时浮出的仍是排在最前的那个。
    ///
    /// - `steps` / `standHours`：窗口 `[lowerBound, upperBound)` 内的总和，一条 `.cumulativeSum` 统计查询。
    /// - `walkingSpeed`：窗口内均值（契约 `FeatureRow.walkingSpeed` 是当日均值，不是末次样本）。
    /// - `vo2Max`：窗口起点所在日历日的最新一条估计。VO2 max 由户外走跑徒步产生（规格 4.2），
    ///   不会出现在午夜后到入睡前的那一小段里，按日历日取足够。
    /// - `heartSampleCount`：见 `heartRateBucketTable(from:to:)`。
    /// - `restingHeartRate`：窗口起点所在当地日的日间静息心率终值，`fetchedAt` 当定稿判断的「现在」，见 `finalRestingHeartRate(on:now:)`。
    ///
    /// 阶段 7 Task 4 的五个补充字段（只落库，不进引擎）与上面六个一起并发发出、排在它们之后取：
    /// - `zeroStepHeartRate` / `zeroStepBucketCount`：**复用**心率桶数的那张 5 分钟心率桶表（不再多查一次心率），另查一张同栅格的
    ///   步数桶表，交 `ZeroStepHeartRate.aggregate`。没有手表心率来源时不查步数桶、两者都是 nil。
    /// - `walkingHeartRateAverage` / `heartRateRecovery`：窗内手表样本的均值；`pushCount`：窗内手表推动次数的总和。
    /// - `maxWorkoutTemperatureCelsius`（阶段 7 Task 18）：窗内 Apple 锻炼的最高气温元数据（步行心率的高温日剔除）。
    /// - `daytimeLoad`（车道 I T33b，裁定 R-P7-I24）：窗内手表来源的活动能量总和（千卡）。它是 Apple 夜间读项（只在夜间来源为 Apple Watch
    ///   时申请），WHOOP 用户没有授权、没有来源 → nil、不发查询。
    /// - `daytimeRMSSD` / `daytimeRMSSDSampleCount`（2026-10-08，规格 4.2「日间 HRV 只记录」）：窗内手表写的 RMSSD 样本的中位数与个数；
    ///   本系统没有 RMSSD 类型（早于 iOS 27）→ 两者都 nil、不发查询。
    /// 补充字段的查询出错只让它自己为 nil（记 notice），不让整条记录抛错（裁定 R-P7-G3）；锁屏照抛，整条留到下次。
    ///
    /// 有限历史（iOS 27，裁定 R-P7-I17）：窗起点早于本人授权读取的最早时刻 → 不发查询、抛 `HealthSourceError.beforeAuthorizedHistory`。
    /// 那样的窗读到的是半截（界之后的那一段）或空的，落库就把「不知道」写成了「没有」，回填与修订重读时还会盖掉库里已有的真数据。
    public func appleDaily(
        for cycleID: CycleID, window: Range<Date>, fetchedAt: Date
    ) async throws -> AppleDailyRecord {
        let signposter = HealthKitSignposts.healthKit
        let interval = signposter.beginInterval("dailyRead", id: signposter.makeSignpostID())
        defer { signposter.endInterval("dailyRead", interval) }
        try await requireAuthorizedHistory(from: window.lowerBound)
        async let stepsTotal = windowTotal(.stepCount, window: window)
        async let standTotal = windowTotal(.appleStandTime, window: window)
        async let speedAverage = windowAverage(.walkingSpeed, window: window)
        async let vo2Latest = latestSample(.vo2Max, on: window.lowerBound)
        async let heartTable = heartRateBucketTable(from: window.lowerBound, to: window.upperBound)
        async let restingFinal = finalRestingHeartRate(on: window.lowerBound, now: fetchedAt)
        async let zeroStepSteps = zeroStepStepTable(window: window)
        async let walkingHeartRate = supplementary(.walkingHeartRateAverage, window: window, summing: false)
        async let recovery = supplementary(.heartRateRecoveryOneMinute, window: window, summing: false)
        async let pushes = supplementary(.pushCount, window: window, summing: true)
        async let workoutHeat = maxWorkoutTemperature(window: window)
        async let activeEnergy = supplementary(.activeEnergyBurned, window: window, summing: true)
        async let daytimeHRV = daytimeRMSSD(window: window)
        let (steps, standMinutes, walkingSpeed, vo2Max, heartBuckets, restingHeartRate) = try await (
            stepsTotal, standTotal, speedAverage, vo2Latest, heartTable, restingFinal
        )
        let (stepBuckets, walkingHeartRateAverage, heartRateRecovery, pushCount, maxWorkoutTemperature, daytimeLoad) = try await (
            zeroStepSteps, walkingHeartRate, recovery, pushes, workoutHeat, activeEnergy
        )
        let hrv = try await daytimeHRV
        let zeroStep = heartBuckets.flatMap { heart in
            stepBuckets.map { ZeroStepHeartRate.aggregate(heartRate: heart, steps: $0, window: window) }
        }
        return AppleDailyRecord(
            cycleID: cycleID,
            windowStart: window.lowerBound, windowEnd: window.upperBound,
            steps: steps,
            walkingSpeed: walkingSpeed,
            vo2Max: vo2Max,
            standHours: standMinutes.map { $0 / Self.minutesPerHour },
            heartSampleCount: heartBuckets?.count,
            fetchedAt: fetchedAt,
            restingHeartRate: restingHeartRate,
            zeroStepHeartRate: zeroStep?.heartRate,
            zeroStepBucketCount: zeroStep?.bucketCount,
            walkingHeartRateAverage: walkingHeartRateAverage,
            heartRateRecovery: heartRateRecovery,
            pushCount: pushCount,
            maxWorkoutTemperatureCelsius: maxWorkoutTemperature,
            daytimeLoad: daytimeLoad,
            daytimeRMSSD: hrv?.median,
            daytimeRMSSDSampleCount: hrv?.count
        )
    }

    /// 白天 RMSSD（规格 4.2「日间 HRV … 只记录」）：窗内手表写的 RMSSD 样本（`HealthQuerying.rmssdSamples`，先枚举来源只留手表）的
    /// 中位数与个数。本系统没有这个类型为 nil；出错同补充字段归 nil（记 notice），锁屏照抛。
    private func daytimeRMSSD(window: Range<Date>) async throws -> (median: Double?, count: Int)? {
        do {
            guard let samples = try await querying.rmssdSamples(from: window.lowerBound, to: window.upperBound) else { return nil }
            let values = samples.map(\.value).filter(\.isFinite)
            return (median: DeterministicStats.median(values), count: values.count)
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("白天 RMSSD 查询失败，这个补充字段按缺失：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 阶段 7 Task 18：窗内（按开始时刻）Apple 锻炼的最高气温元数据，°C——步行心率的高温日剔除用。锻炼来源缓存未就绪、没有锻炼来源、
    /// 没有锻炼或都没带气温为 nil（nil = 不剔除）；出错同补充字段归 nil，锁屏照抛。
    private func maxWorkoutTemperature(window: Range<Date>) async throws -> Double? {
        guard let allowed = workoutSourceCache, !allowed.isEmpty else { return nil }
        do {
            let records = try await querying.workouts(from: window.lowerBound, to: window.upperBound, allowedSources: allowed)
            return records.filter { window.contains($0.start) }.compactMap(\.weatherTemperatureCelsius).filter(\.isFinite).max()
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("锻炼气温查询失败，高温日按不剔除：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 零步心率要的步数桶表（与心率桶同一栅格：锚在窗起点、5 分钟）。没有手表心率来源（零步心率本来就算不出，不白查）或没有步数来源
    ///（分不出零步与没数据）时 nil。它是补充字段的输入：出错同 `supplementary` 归 nil，锁屏照抛。
    private func zeroStepStepTable(window: Range<Date>) async throws -> [Date: Double]? {
        guard try !allowedSources(for: .heartRate).isEmpty else { return nil }
        let allowed = try allowedSources(for: .stepCount)
        guard !allowed.isEmpty else { return nil }
        do {
            return try await querying.bucketStatistics(
                quantity: .stepCount, from: window.lowerBound, to: window.upperBound,
                bucketLength: Self.heartRateBucketLength, allowedSources: allowed
            )
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("零步心率的步数桶查询失败，零步心率按缺失：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 补充量（`HealthQuantity.isSupplementary`；另有车道 I T33b 的活动能量）在窗内的一次统计：`summing` 为真取总和（累计量：推动次数），否则取均值（离散量）。
    /// 没有白名单内的来源时 nil、不发查询（不记 notice：多数人没有推动次数，每天记一条只是噪声）；查询出错记 notice、归 nil；
    /// 锁屏照抛（裁定 R-P7-G3）。
    private func supplementary(_ quantity: HealthQuantity, window: Range<Date>, summing: Bool) async throws -> Double? {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else { return nil }
        do {
            return summing
                ? try await querying.sum(quantity: quantity, from: window.lowerBound, to: window.upperBound, allowedSources: allowed)
                : try await querying.average(quantity: quantity, from: window.lowerBound, to: window.upperBound, allowedSources: allowed)
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("\(quantity.rawValue, privacy: .public) 查询失败，这个补充字段按缺失：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// `day` 所在当地日 D（`calendar`）的 Apple Watch 日间静息心率终值（规格 4.2 / 4.4；阶段 4 Task 6）。
    ///
    /// 取法走 `RestingHeartRateReader.finalValue`：`now` 早于 D+1 04:00 为 nil（Apple 会在当天与前一天内删掉早期估计、换上更好的），
    /// 之后取 D 当日最晚一条。**不用锚定查询**：规格 4.2 要 `HKAnchoredObjectQuery` 是为增量同步时处理 `deletedObjects`；
    /// 这里是定稿之后的一次性样本查询，被替换的估计 HealthKit 已经删掉、不会出现在结果里，`deleted` 传空集即可。
    /// 来源只要 Apple Watch（`SourceAllowlist`：WHOOP 每天写一条睡眠期 RHR，是另一个生理量）；没有手表来源时 nil、不发查询。
    /// 查询抛错原样抛出（`appleDaily` 整体抛，同其余五个量）。
    private func finalRestingHeartRate(on day: Date, now: Date) async throws -> Double? {
        let allowed = try allowedSources(for: .restingHeartRate)
        guard !allowed.isEmpty else {
            logger.notice("restingHeartRate 没有可用来源，日间静息心率不可用")
            return nil
        }
        let dayStart = calendar.startOfDay(for: day)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
        let samples = try await querying.samples(
            quantity: .restingHeartRate, from: dayStart, to: nextDay, allowedSources: allowed
        )
        return RestingHeartRateReader.finalValue(
            for: day,
            samples: samples.enumerated().map { index, sample in
                RestingHeartRateSample(value: sample.value, startDate: sample.date, uuid: Self.sampleUUID(index))
            },
            deleted: [], now: now, calendar: calendar
        )
    }

    /// 查询层只带回 `(startDate, value)`，不带 HealthKit 的 UUID；删除集为空，`RestingHeartRateSample.uuid` 不参与判定，
    /// 这里按下标给一个确定的占位值（不用 `UUID()`：同一输入每次构造出同一组样本）。
    private static func sampleUUID(_ index: Int) -> UUID {
        let bits = UInt64(truncatingIfNeeded: index)
        return UUID(uuid: (
            0, 0, 0, 0, 0, 0, 0, 0,
            UInt8(truncatingIfNeeded: bits >> 56), UInt8(truncatingIfNeeded: bits >> 48),
            UInt8(truncatingIfNeeded: bits >> 40), UInt8(truncatingIfNeeded: bits >> 32),
            UInt8(truncatingIfNeeded: bits >> 24), UInt8(truncatingIfNeeded: bits >> 16),
            UInt8(truncatingIfNeeded: bits >> 8), UInt8(truncatingIfNeeded: bits)
        ))
    }

    /// `[from, to)` 内 Apple Watch 心率的 5 分钟桶均值表（只含有样本的桶，`HealthQuerying.bucketStatistics`）。
    /// 它的条数就是佩戴时长代理 `heartSampleCount`（规格 4.4，R-16-1）；阶段 7 Task 4 起同一张表还给零步心率用，不再多查一次。
    ///
    /// 没有白名单内的手表来源时返回 nil（读不到），有来源但区间内一个桶都没有时返回空表（桶数 0：没戴或没同步）——
    /// 两者必须分开，否则「根本读不到」会被记成「佩戴不足」（承接清单第一节第 3 条、第二节隐患 1）。
    private func heartRateBucketTable(from: Date, to: Date) async throws -> [Date: Double]? {
        let allowed = try allowedSources(for: .heartRate)
        guard !allowed.isEmpty else {
            logger.notice("heartRate 没有可用来源，桶数不可用")
            return nil
        }
        return try await querying.bucketStatistics(
            quantity: .heartRate, from: from, to: to,
            bucketLength: Self.heartRateBucketLength, allowedSources: allowed
        )
    }

    // MARK: - 睡眠观察者过滤（规格 11.4 触发 1；阶段 3 Task 11，承接清单第一节第 7 条）

    /// WHOOP app（`com.whoop.iphone`）是否在最近 `within` 秒内往 Health 写过睡眠：
    /// 存在来源为 WHOOP 的 `sleepAnalysis` 样本且它的 `endDate ≥ now − within`。
    ///
    /// 两道过滤各在一处：来源进查询谓词（只问 WHOOP 写的样本，Apple Watch 下午写的小睡根本不进来）；
    /// 时刻在这里判（恢复备份时 WHOOP 批量补写的旧睡眠 endDate 早于 12 小时，不算）。Task 12 的
    /// `TriggerHub` 在 `sleepAnalysis` 观察者回调里先问它，false 则不结算、只 `completionHandler`。
    /// 不走 `sourceCache` 白名单：类别类型不在 `refreshSourceCache` 的枚举里，来源谓词直接按 WHOOP 的 bundle id 匹配
    ///（查询层的 `HKSource` 缓存在 WHOOP 还没写过睡眠时每次都现查，写过之后复用）。
    public func hasRecentWhoopSleepWrite(within: TimeInterval, now: Date) async throws -> Bool {
        let whoop = [SourceDescriptor(bundleIdentifier: SourceAllowlist.whoopBundle, name: "WHOOP")]
        guard let end = try await querying.latestSampleEnd(category: .sleepAnalysis, allowedSources: whoop) else {
            return false
        }
        return end >= now.addingTimeInterval(-within)
    }

    /// 夜间来源最近 `within` 秒内写过睡眠（阶段 7 车道 I Task 32）：WHOOP 来源同 `hasRecentWhoopSleepWrite`；Apple Watch 来源 =
    /// 手表自己写的 `sleepAnalysis` 样本里最晚的 `endDate ≥ now − within`（WHOOP 与第三方写的不算）。
    public func hasRecentSleepWrite(nightSource: NightSource, within: TimeInterval, now: Date) async throws -> Bool {
        let signposter = HealthKitSignposts.healthKit
        let interval = signposter.beginInterval("sleepWriteCheck", id: signposter.makeSignpostID())
        defer { signposter.endInterval("sleepWriteCheck", interval) }
        switch nightSource {
        case .whoop:
            return try await hasRecentWhoopSleepWrite(within: within, now: now)
        case .appleWatch:
            let watches = try await querying.sources(forCategory: .sleepAnalysis).filter { SourceAllowlist.classify($0) == .appleWatch }
            guard !watches.isEmpty,
                  let end = try await querying.latestSampleEnd(category: .sleepAnalysis, allowedSources: watches) else {
                return false
            }
            return end >= now.addingTimeInterval(-within)
        }
    }

    // MARK: - 年龄引擎的输入（阶段 3 Task 11）

    /// `[from, to)` 内 Apple Watch 的逐条 VO2 max 估计（mL/kg/min），按时刻升序；没有手表来源时空数组。
    /// 规格 6.3：VO2 max 取 60 日均值，`AgeInputsBuilder` 在这上面算均值、样本数与是否过期。
    public func vo2MaxSamples(from: Date, to: Date) async throws -> [(date: Date, value: Double)] {
        let allowed = try allowedSources(for: .vo2Max)
        guard !allowed.isEmpty else {
            logger.notice("vo2Max 没有可用来源，样本为空")
            return []
        }
        return try await querying.samples(quantity: .vo2Max, from: from, to: to, allowedSources: allowed)
    }

    /// `end ∈ (date, now]` 的 Apple Watch 锻炼，按结束时刻升序——只给**已结束**的锻炼（Task 6 传下：预报只收 `lastWorkoutEnd`）。
    public func workoutsEndedAfter(_ date: Date, until now: Date) async throws -> [WorkoutRecord] {
        try await appleWorkouts(from: date, to: now)
            .filter { $0.end > date && $0.end <= now }
            .sorted { ($0.end, $0.workoutID.rawValue) < ($1.end, $1.workoutID.rawValue) }
    }

    // MARK: - 日内桶（阶段 3 Task 12；规格 10.4「输入」）

    /// `[from, to)` 按 `bucketLength`（默认 5 min，`heartRateBucketLength`）切成等长桶：步数桶求和（Apple Watch + iPhone 来源，
    /// HealthKit 自己去重）+ 心率桶均值（只要手表来源）。返回**完整栅格**——没样本的桶也在，`steps` / `heartRate` 为 nil
    ///（`ActivityRecognizer` 靠「最近 15 分钟无心率样本」判未知，空桶必须出现在序列里）。按桶起点升序。
    ///
    /// 某个量没有白名单内的来源时该量整列 nil（不抛）：没手表的用户步数照常、心率全空 → 识别恒为未知，与规格 10.4「未知」一致。
    /// 来源缓存未就绪照抛（`HealthSourceError.sourceCacheNotReady`）。`to ≤ from` 或桶长非正给空数组。
    /// 只要心率时用 `heartRateBuckets(from:to:bucketLength:)`，不陪着拉步数。
    public func intradayBuckets(
        from: Date, to: Date, bucketLength: TimeInterval = HealthKitSource.heartRateBucketLength
    ) async throws -> [ActivityBucket] {
        guard to > from, bucketLength > 0 else { return [] }
        let signposter = HealthKitSignposts.healthKit
        let interval = signposter.beginInterval("intradayBuckets", id: signposter.makeSignpostID())
        defer { signposter.endInterval("intradayBuckets", interval) }
        // 两个量互不依赖，并发发出；按步数、心率的顺序取结果（同时抛错时浮出步数那个，与串行时一致）。
        async let stepColumn = bucketStatistics(.stepCount, from: from, to: to, bucketLength: bucketLength)
        async let heartRateColumn = bucketStatistics(.heartRate, from: from, to: to, bucketLength: bucketLength)
        let (steps, heartRate) = try await (stepColumn, heartRateColumn)
        return Self.assembleBuckets(from: from, to: to, bucketLength: bucketLength, steps: steps, heartRate: heartRate)
    }

    /// `[from, to)` 的心率桶均值（只要手表来源），**只查心率一列**：成本四量（规格 10.5）只要心率，不必陪着拉一列步数。
    ///
    /// 栅格与 `intradayBuckets` 相同——锚在 `from`、完整栅格、按桶起点升序，没样本的桶 `meanHR` 为 nil——同一区间逐桶等于
    /// 它的 `heartRate` 列（两者共用 `gridStarts` 与 `heartRateBySlot`）。没有手表来源时整列 nil（不抛）；来源缓存未就绪照抛；
    /// `to ≤ from` 或桶长非正给空数组。
    public func heartRateBuckets(
        from: Date, to: Date, bucketLength: TimeInterval = HealthKitSource.heartRateBucketLength
    ) async throws -> [HeartRateBucket] {
        guard to > from, bucketLength > 0 else { return [] }
        let signposter = HealthKitSignposts.healthKit
        let interval = signposter.beginInterval("heartRateBuckets", id: signposter.makeSignpostID())
        defer { signposter.endInterval("heartRateBuckets", interval) }
        let heartRate = try await bucketStatistics(.heartRate, from: from, to: to, bucketLength: bucketLength)
        return Self.assembleHeartRateBuckets(from: from, to: to, bucketLength: bucketLength, heartRate: heartRate)
    }

    /// 纯函数：把两张「桶起点 → 值」表铺到 `[from, to)` 的完整栅格上（`gridStarts`）。步数同格多条相加，心率见 `heartRateBySlot`。
    static func assembleBuckets(
        from: Date, to: Date, bucketLength: TimeInterval, steps: [Date: Double], heartRate: [Date: Double]
    ) -> [ActivityBucket] {
        var stepsBySlot: [Int: Double] = [:]
        for (start, value) in steps {
            stepsBySlot[slot(of: start, from: from, bucketLength: bucketLength), default: 0] += value
        }
        let heartRates = heartRateBySlot(heartRate, from: from, bucketLength: bucketLength)
        return gridStarts(from: from, to: to, bucketLength: bucketLength).enumerated().map { index, start in
            ActivityBucket(start: start, steps: stepsBySlot[index], heartRate: heartRates[index])
        }
    }

    /// 纯函数：心率一张表铺到 `[from, to)` 的完整栅格上，与 `assembleBuckets` 的心率列同一栅格、同一归桶。
    static func assembleHeartRateBuckets(
        from: Date, to: Date, bucketLength: TimeInterval, heartRate: [Date: Double]
    ) -> [HeartRateBucket] {
        let heartRates = heartRateBySlot(heartRate, from: from, bucketLength: bucketLength)
        return gridStarts(from: from, to: to, bucketLength: bucketLength).enumerated().map { index, start in
            HeartRateBucket(start: start, meanHR: heartRates[index])
        }
    }

    /// 栅格：第 k 桶起点 = from + k·bucketLength，k ∈ [0, ⌈(to − from) / bucketLength⌉)，与 HealthKit `anchorDate: from` 的对齐一致。
    private static func gridStarts(from: Date, to: Date, bucketLength: TimeInterval) -> [Date] {
        let count = Int((to.timeIntervalSince(from) / bucketLength).rounded(.up))
        return (0..<count).map { from.addingTimeInterval(Double($0) * bucketLength) }
    }

    /// 统计表里的桶起点 → 栅格下标：按同一栅格向下取整（防止 HealthKit 返回的起点有亚秒抖动）。
    private static func slot(of date: Date, from: Date, bucketLength: TimeInterval) -> Int {
        Int((date.timeIntervalSince(from) / bucketLength).rounded(.down))
    }

    /// 心率表按栅格下标归位。HealthKit 每格只回一条均值，只有起点抖动才会两条撞同一格，那时留下后遍历到的一条。
    private static func heartRateBySlot(_ heartRate: [Date: Double], from: Date, bucketLength: TimeInterval) -> [Int: Double] {
        var bySlot: [Int: Double] = [:]
        for (start, value) in heartRate {
            bySlot[slot(of: start, from: from, bucketLength: bucketLength)] = value
        }
        return bySlot
    }

    private func bucketStatistics(
        _ quantity: HealthQuantity, from: Date, to: Date, bucketLength: TimeInterval
    ) async throws -> [Date: Double] {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else {
            logger.notice("\(quantity.rawValue, privacy: .public) 没有可用来源，日内桶整列为空")
            return [:]
        }
        return try await querying.bucketStatistics(
            quantity: quantity, from: from, to: to, bucketLength: bucketLength, allowedSources: allowed
        )
    }

    // MARK: - 月经锚点（阶段 3 Task 2）

    /// 同一次经期的两个记录日最多相隔这么久（秒）；更近的记录日并成同一次经期。
    /// 裁定值，规格未给：简报写「连续日合并为一次经期」，连续日是 ≤ 1 天的特例；实际记录常漏一两天，
    /// 严格按连续日会把一次经期拆成两个起点、让相位在经期中途归零。7 天：`UserProfileBuilder.menstrualCycleLengthRange`
    /// 下限 20 天保证 7 天内不会出现两次真实经期；经期本身一般 3–7 天。（2026-09-18）
    public static let periodMergeGap: TimeInterval = 7 * 86_400

    /// `[from, to)` 内每次经期的首日（当地日零点，升序）：`menstrualFlow` 非 `.none` 的记录日，相隔 ≤ `periodMergeGap`
    /// 的合并为一次经期，取首日。没有记录返回空数组。不走来源缓存，`refreshSourceCache()` 之前也能调。
    public func menstrualPeriodStarts(from: Date, to: Date) async throws -> [Date] {
        let days = try await querying.menstrualFlowDays(from: from, to: to)
        return Self.periodStarts(flowDays: days)
    }

    /// 纯函数：记录日（任意顺序、可重复）→ 经期首日列表。相邻记录日相隔 > `periodMergeGap` 处切开。
    public static func periodStarts(flowDays: [Date]) -> [Date] {
        let sorted = Set(flowDays).sorted()
        var starts: [Date] = []
        var previous: Date?
        for day in sorted {
            defer { previous = day }
            if let previous, day.timeIntervalSince(previous) <= periodMergeGap { continue }   // 同一次经期
            starts.append(day)
        }
        return starts
    }

    // MARK: - 生殖健康（阶段 7 Task 34，裁定 R-P7-I4）

    /// 与 `[from, to)` 相交的避孕、妊娠、哺乳区间（`reproductiveIntervals(samples:upTo:)` 的口径：结束不早于 `to` 的算进行中）。
    /// 不走来源白名单与来源缓存（`refreshSourceCache()` 之前也能调），**不落库**：调用方只把它交给引擎的周期模型（R-P7-I4：只在本机、
    /// 不进导出与诊断）。没授权时 HealthKit 读出来是空的，与「没记过」分不开——「请求过没有」由组合根判（`ReproductiveStatusWiring`）。
    public func reproductiveStatus(from: Date, to: Date) async throws -> [ReproductiveStatusInterval] {
        let samples = try await querying.reproductiveStatusSamples(from: from, to: to)
        return Self.reproductiveIntervals(samples: samples, upTo: to)
    }

    // MARK: - Apple 夜间来源（阶段 7 车道 I Task 30）

    /// 分期样本往 `from` 之前多读这么久：跨 `from` 的那一段睡眠要整段读进来才分得对段。
    public static let appleNightLookback: TimeInterval = 18 * 3600
    /// 起床后这段时间内有手表心率 → 手表已同步到起床之后（`AppleNightRecord.isSyncedAfterWake`，裁定 R-P7-I15）。
    public static let syncProbeWindow: TimeInterval = 6 * 3600
    /// 腕温样本不一定落在主睡眠区间内（手表每夜写一个值），前后各放宽这么久。
    public static let wristTemperatureSlack: TimeInterval = 2 * 3600
    /// 有限历史（裁定 R-P7-I17）：入睡早于「界 + 这段」的夜不出（`appleNights`）。等于并段间隙（`SleepSessionBuilder.maximumGap`）：
    /// 界之前结束的样本若在这段之内，本该并进这一夜的主睡眠。
    public static let authorizedHistoryNightMargin: TimeInterval = SleepSessionBuilder.maximumGap

    /// `[from, to)` 内入睡、且在 `now` 之前已经醒来的 Apple 夜（主睡眠、小睡与夜间生理汇总），按入睡时刻升序。
    /// 只读 Apple Watch 自己写的睡眠（WHOOP 与第三方写的不进，全局约束「不混源」）；没有这样的来源返回空数组。
    /// 调用前要先 `refreshSourceCache()`（心率与各夜间量走来源缓存）。
    ///
    /// 有限历史（iOS 27，裁定 R-P7-I17）：入睡早于「界 + 并段间隙」（`authorizedHistoryNightMargin`）的夜不出。界之前结束的分期样本读不到，
    /// 跨界的那一夜只剩后半截（会被当成一夜短觉或一段小睡），入睡在界后间隙之内的夜还可能接着被挡掉的样本；那些是「不知道」。
    /// 入睡在这之后的夜每个样本都读得到，照出——「从现在起」授权的人当晚的夜就有（回填起点 = max(90 天前, 界)）。
    public func appleNights(from: Date, to: Date, now: Date) async throws -> [AppleNightRecord] {
        try await appleNightRead(from: from, to: to, now: now).nights
    }

    /// `appleNights(from:to:now:)` together with what the read covered (`AppleNightRead.Coverage`, 29 October 2026): the
    /// onsets it could see (the limited-history bound applied), how far the samples reach, every night the samples
    /// formed, and where HealthKit holds Watch heart rate in that span (one more bucket query, 31 October 2026). The reader
    /// deletes a stored night only when this coverage shows it gone (`AppleNightlyReader`). No coverage without an Apple
    /// Watch sleep source, when the limited-history bound could not be queried (the nights read as full history then could
    /// be missing only because the bound hides them), or for a window wholly before the bound.
    public func appleNightRead(from: Date, to: Date, now: Date) async throws -> AppleNightRead {
        let signposter = HealthKitSignposts.healthKit
        let interval = signposter.beginInterval("nightRead", id: signposter.makeSignpostID())
        defer { signposter.endInterval("nightRead", interval) }
        let sleepSources = try await querying.sources(forCategory: .sleepAnalysis)
            .filter { SourceAllowlist.classify($0) == .appleWatch }
        guard !sleepSources.isEmpty else { return AppleNightRead(nights: [], coverage: nil) }
        let bound = try await authorizedHistoryBound()
        let earliestOnset = bound.start.map {
            max(from, $0.addingTimeInterval(Self.authorizedHistoryNightMargin))
        } ?? from
        guard earliestOnset < to else { return AppleNightRead(nights: [], coverage: nil) }
        let samplesTo = min(to, now)
        let samples = try await querying.sleepStageSamples(
            from: from.addingTimeInterval(-Self.appleNightLookback), to: samplesTo, allowedSources: sleepSources
        )
        let formed = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: samples))
        let nights = formed.filter { $0.main.start >= earliestOnset && $0.main.start < to && $0.main.end <= now }
        var records: [AppleNightRecord] = []
        for night in nights {
            records.append(try await appleNight(night, samples: samples, now: now))
        }
        guard bound.known else { return AppleNightRead(nights: records, coverage: nil) }
        let coverage = AppleNightRead.Coverage(
            onsetsFrom: earliestOnset, onsetsTo: to, samplesTo: samplesTo,
            formedCycleIDs: Set(formed.map { AppleNightRecord.cycleID(anchorDay: $0.anchorDay) }),
            heartRateSpans: try await heartRateSpans(from: earliestOnset, to: samplesTo)
        )
        return AppleNightRead(nights: records, coverage: coverage)
    }

    /// Where HealthKit holds Apple Watch heart rate in `[from, to)` (`AppleNightRead.Coverage.heartRateSpans`): the 5-minute
    /// buckets with samples, joined. None without a Watch heart-rate source, so nothing then looks deleted.
    private func heartRateSpans(from: Date, to: Date) async throws -> [Range<Date>] {
        guard from < to, let buckets = try await heartRateBucketTable(from: from, to: to) else { return [] }
        return AppleNightRead.Coverage.spans(bucketStarts: buckets.keys, length: Self.heartRateBucketLength)
    }

    /// 一夜的汇总：主睡眠区间内的心率桶 → 睡眠 RHR；SDNN、RMSSD（有类型才有）、呼吸率、SpO2 取区间内样本，腕温前后放宽；
    /// 起床后 6 小时内有手表心率算已同步；设备型号取主睡眠内睡眠样本最多的那个。
    /// The night's quality (HK-4, 1 November 2026, `AppleNightQuality`) comes from what this already reads, with no further
    /// query: the heart-rate coverage from the same main-sleep buckets, the watchOS version from the same sleep samples, and
    /// (DQ-1's shadow input, 2 November 2026) the RMSSD over asleep stages from the same RMSSD samples, now read with their end
    /// dates (`rmssdSampleIntervals`). `hrvRMSSD` and `rmssdSampleCount` stay the whole main sleep's.
    private func appleNight(_ night: NightSessions, samples: [SleepStageSample], now: Date) async throws -> AppleNightRecord {
        let main = night.main
        let bucketTable = try await heartRateBucketTable(from: main.start, to: main.end)
        let buckets = bucketTable ?? [:]
        let sdnn = try await nightSamples(.heartRateVariabilitySDNN, from: main.start, to: main.end)
        let rmssdIntervals = try await querying.rmssdSampleIntervals(from: main.start, to: main.end) ?? []
        let rmssd = rmssdIntervals.map(\.value)
        let respiratory = try await nightSamples(.respiratoryRate, from: main.start, to: main.end)
        let temperature = try await nightSamples(
            .appleSleepingWristTemperature,
            from: main.start.addingTimeInterval(-Self.wristTemperatureSlack), to: main.end.addingTimeInterval(Self.wristTemperatureSlack)
        )
        let spo2 = try await nightSamples(.oxygenSaturation, from: main.start, to: main.end)
        let probeEnd = min(now, main.end.addingTimeInterval(Self.syncProbeWindow))
        var synced = false
        if probeEnd > main.end {
            let after = try await heartRateBucketTable(from: main.end, to: probeEnd) ?? [:]
            synced = !after.isEmpty
        }
        let asleep = samples.filter { $0.stage.isAsleep && $0.start >= main.start && $0.end <= main.end }
        let product = Self.mostCommon(asleep.compactMap(\.sourceProductType))
        let quality = AppleNightQuality(
            watchOSVersion: Self.watchOSVersion(asleep, product: product),
            heartRateCoverage: bucketTable.flatMap {
                AppleNightQuality.HeartRateCoverage(
                    bucketStarts: $0.keys, bucketLength: Self.heartRateBucketLength, start: main.start, end: main.end
                )
            },
            asleepRMSSD: AppleNightQuality.AsleepRMSSD(samples: rmssdIntervals, stages: asleep)
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: night.anchorDay), main: main, naps: night.naps,
            sleepRHR: AppleNightPhysiology.sleepRestingHeartRate(bucketMeans: buckets.keys.sorted().compactMap { buckets[$0] }),
            heartBucketCount: buckets.count,
            hrvRMSSD: AppleNightPhysiology.hrvMilliseconds(samples: rmssd), rmssdSampleCount: rmssd.count,
            hrvSDNN: AppleNightPhysiology.hrvMilliseconds(samples: sdnn), sdnnSampleCount: sdnn.count,
            respiratoryRate: AppleNightPhysiology.respiratoryRate(samples: respiratory),
            wristTemperatureCelsius: AppleNightPhysiology.wristTemperature(samples: temperature),
            spo2Percentage: AppleNightPhysiology.spo2Percentage(fractions: spo2),
            watchProductType: product,
            isSyncedAfterWake: synced, fetchedAt: now, quality: quality
        )
    }

    /// The most common system version among `asleep` samples written by the night's Watch (`product`; all of them when the
    /// samples name none), so the version and the product type describe the same Watch on a night two Watches wrote.
    static func watchOSVersion(_ asleep: [SleepStageSample], product: String?) -> String? {
        mostCommon(asleep.filter { product == nil || $0.sourceProductType == product }.compactMap(\.sourceOSVersion))
    }

    /// 一个 Apple 夜间量在区间内的逐条样本值；没有手表来源为空数组。
    private func nightSamples(_ quantity: HealthQuantity, from: Date, to: Date) async throws -> [Double] {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else { return [] }
        return try await querying.samples(quantity: quantity, from: from, to: to, allowedSources: allowed).map(\.value)
    }

    /// 出现最多的值；并列取字典序最小的（确定性）。空为 nil。
    static func mostCommon(_ values: [String]) -> String? {
        let counts = Dictionary(values.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.keys.sorted().max { (counts[$0] ?? 0) < (counts[$1] ?? 0) }
    }

    // MARK: - 有限历史（iOS 27，裁定 R-P7-I17）

    /// 本人只授权了「有限历史」时最早能读的时刻（`HealthQuerying.earliestAuthorizedDate()`）；完整历史为 nil。不走来源缓存。
    /// 查询失败照抛：回填据此分开「放开了」（nil）与「这次没查到」（抛错，沿用上次记下的界，`BackfillService`）。
    public func earliestAuthorizedDate() async throws -> Date? {
        try await querying.earliestAuthorizedDate()
    }

    /// 日聚合与夜读取用的界：锁屏照抛；别的错误记一条 notice、按完整历史读——这是 iOS 27 才有的查询，它出错不能让每一次
    /// 日聚合与夜都跟着读失败（读法退回接上之前的样子）。
    private func authorizedHistoryStart() async throws -> Date? {
        try await authorizedHistoryBound().start
    }

    /// `authorizedHistoryStart()` and whether the bound is known: false when the query failed and the read falls back to full
    /// history (`appleNightRead` then vouches for no absence).
    private func authorizedHistoryBound() async throws -> (start: Date?, known: Bool) {
        do {
            return (try await querying.earliestAuthorizedDate(), true)
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("查询有限历史的起点失败，按完整历史读：\(String(describing: error), privacy: .public)")
            return (nil, false)
        }
    }

    /// 窗起点早于有限历史的界 → 抛 `HealthSourceError.beforeAuthorizedHistory`（见那个 case 的注释）。
    private func requireAuthorizedHistory(from start: Date) async throws {
        if let since = try await authorizedHistoryStart(), start < since {
            throw HealthSourceError.beforeAuthorizedHistory
        }
    }

    // MARK: - 私有

    private func allowedSources(for quantity: HealthQuantity) throws -> [SourceDescriptor] {
        guard let allowed = sourceCache[quantity] else {
            throw HealthSourceError.sourceCacheNotReady
        }
        return allowed
    }

    private func latestSample(_ quantity: HealthQuantity, on day: Date) async throws -> Double? {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else { return nil }
        return try await querying.latestSample(
            quantity: quantity, on: day, allowedSources: allowed
        )
    }

    /// `[from, to)` 内一个累计量（步数、推动次数……）的总和，与日聚合里的总和同一查询与来源白名单（阶段 7 Task 7：身体年龄的非步数当量要扣去
    /// 锻炼窗内已计的步 / 推动）。没有白名单内的来源、或区间内没有样本时 nil；`to ≤ from` 为 nil、不发查询；出错照抛。
    public func total(_ quantity: HealthQuantity, from: Date, to: Date) async throws -> Double? {
        guard to > from else { return nil }
        return try await windowTotal(quantity, window: from..<to)
    }

    /// 窗口总和；没有样本时 nil（不是 0 —— HealthKit 分不出「0 步」与「没数据」，
    /// 而带着手机的一天不可能一步都没有，按缺失处理更接近事实）。
    ///
    /// 第二波 D 组：原先按当地日历日分桶（`HKStatisticsCollectionQuery`）再排序合计，现在一条
    /// `HKStatisticsQuery(.cumulativeSum)`。窗口只有一两天，谓词已把样本限定在窗口内，分桶再合是同一批样本；
    /// 唯一可能的差异是一条样本跨窗口**任一端**（`lowerBound` 起床、`upperBound` 入睡）时的计入方式：日桶把它整个包住，
    /// 单次统计可能按窗口边界分摊（裁定接受：首次遇到时触发一次重放，之后稳定；实机问题见 field-validation 第 11 项）。
    private func windowTotal(_ quantity: HealthQuantity, window: Range<Date>) async throws -> Double? {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else {
            logger.notice("\(quantity.rawValue, privacy: .public) 没有可用来源，总和不可用")
            return nil
        }
        return try await querying.sum(
            quantity: quantity, from: window.lowerBound, to: window.upperBound, allowedSources: allowed
        )
    }

    private func windowAverage(_ quantity: HealthQuantity, window: Range<Date>) async throws -> Double? {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else {
            logger.notice("\(quantity.rawValue, privacy: .public) 没有可用来源，均值不可用")
            return nil
        }
        return try await querying.average(
            quantity: quantity, from: window.lowerBound, to: window.upperBound, allowedSources: allowed
        )
    }
}
