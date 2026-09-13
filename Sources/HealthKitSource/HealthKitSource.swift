import Foundation
import os
import VitalsCore

/// HealthKit 侧的唯一入口。所有查询都带来源谓词。
public actor HealthKitSource {
    private let querying: any HealthQuerying
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "healthkit")
    private var sourceCache: [HealthQuantity: [SourceDescriptor]] = [:]
    private var workoutSourceCache: [SourceDescriptor]?
    /// 步数这一个量、白名单过滤前的原始来源列表。
    ///
    /// 修复轮次 1：`hasWhoopStepWrites()` 曾经用跨全部五个量的并集
    /// （`allSourcesSeen`）判断，导致 WHOOP 只要在任意一个被跟踪的量里出现
    /// 就会被判定成"在写步数"——而规格 4.5 说 WHOOP 本来就每天写一条睡眠期
    /// 静息心率，这会让用户被反复提示去关一个他根本没开的步数写入权限。
    /// 这里必须存"过滤前"的原始列表，因为 WHOOP 恰恰是会被步数白名单
    /// （`SourceAllowlist.isAllowed(_:for: .stepCount)`）过滤掉的那个来源。
    private var rawStepSources: [SourceDescriptor] = []

    public init(querying: any HealthQuerying) {
        self.querying = querying
    }

    /// 枚举每个量的来源并缓存。app 启动时调用一次。
    public func refreshSourceCache() async throws {
        var cache: [HealthQuantity: [SourceDescriptor]] = [:]
        var seen: Set<SourceDescriptor> = []
        var stepSources: [SourceDescriptor] = []
        for quantity in HealthQuantity.allCases {
            let sources = try await querying.sources(forQuantity: quantity)
            seen.formUnion(sources)
            cache[quantity] = SourceAllowlist.filter(sources, for: quantity)
            if quantity == .stepCount {
                stepSources = sources
            }
        }
        sourceCache = cache
        workoutSourceCache = SourceAllowlist.workoutSources(Array(seen))
        rawStepSources = stepSources
        logger.info("来源缓存刷新完成，共 \(seen.count) 个来源")
    }

    /// WHOOP 是否在往 Health 写步数。规格 4.4：存在则在长期页提示用户关闭。
    ///
    /// 只看步数这一个量的原始来源，不看其它量——否则 WHOOP 写的睡眠期静息
    /// 心率会被误判成步数写入（修复轮次 1，详见 `rawStepSources` 的注释）。
    public func hasWhoopStepWrites() throws -> Bool {
        guard !sourceCache.isEmpty else { throw HealthSourceError.sourceCacheNotReady }
        return rawStepSources.contains {
            SourceAllowlist.classify($0.bundleIdentifier) == .whoop
        }
    }

    public func dailySteps(from: Date, to: Date) async throws -> [Date: Double] {
        try await dailySums(.stepCount, from: from, to: to)
    }

    public func dailyStandHours(from: Date, to: Date) async throws -> [Date: Double] {
        try await dailySums(.appleStandTime, from: from, to: to)
    }

    public func latestWalkingSpeed(on day: Date) async throws -> Double? {
        let allowed = try allowedSources(for: .walkingSpeed)
        guard !allowed.isEmpty else { return nil }
        return try await querying.latestSample(
            quantity: .walkingSpeed, on: day, allowedSources: allowed
        )
    }

    public func appleWorkouts(from: Date, to: Date) async throws -> [WorkoutRecord] {
        guard let allowed = workoutSourceCache else {
            throw HealthSourceError.sourceCacheNotReady
        }
        guard !allowed.isEmpty else { return [] }
        return try await querying.workouts(from: from, to: to, allowedSources: allowed)
    }

    // MARK: - 私有

    private func allowedSources(for quantity: HealthQuantity) throws -> [SourceDescriptor] {
        guard let allowed = sourceCache[quantity] else {
            throw HealthSourceError.sourceCacheNotReady
        }
        return allowed
    }

    private func dailySums(
        _ quantity: HealthQuantity, from: Date, to: Date
    ) async throws -> [Date: Double] {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else {
            logger.notice("\(quantity.rawValue, privacy: .public) 没有可用来源，返回空")
            return [:]
        }
        return try await querying.dailySums(
            quantity: quantity, from: from, to: to, allowedSources: allowed
        )
    }
}
