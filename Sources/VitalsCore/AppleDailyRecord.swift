import Foundation

/// 一个生理周期的 Apple 白天聚合（规格 4.2 来源表、4.3 日边界、4.4 回退规则）。
///
/// 窗口 `[windowStart, windowEnd)` 是该周期自己的白天 = [主睡眠 end, min(cycle.end, 主睡眠 end + 18 h))
/// （`DayBoundary.daytimeWindow`，规格 4.3 的 WHOOP 模型；18 h 上限 2026-09-24 起）。清晨结算进行中周期 N 时，
/// N 的白天还没发生，编排器聚合的是 N−1 的白天——「昨天的行为」。
///
/// 六个量各自独立缺失：缺失即 nil，绝不插值、绝不用 0 冒充（规格 4.4）。
///
/// 阶段 7 Task 4 另加五个**补充字段**（`zeroStepHeartRate` 起）：同一个白天窗、同样各自独立缺失；T7、T13、T18 才消费。
/// 它们读失败只让自己为 nil，不让原有六个量失败（裁定 R-P7-G3）。其中三个后来进了引擎行（`engineFieldsMatch`）：零步心率（T13，
/// 下一行的夜前白天字段）、步行平均心率与心率恢复（T18，长期层）；Task 18 另加第六个补充字段 `maxWorkoutTemperatureCelsius`（高温日剔除），
/// 车道 I T33b 加第七个 `daytimeLoad`（Apple 夜间来源的周期填进行的 strain 槽，裁定 R-P7-I24）；2026-10-08 加第八个 `daytimeRMSSD`
/// （与它的样本数，规格 4.2「日间 HRV … 第一版不入模，只记录」，不进引擎）。
///
/// `heartSampleCount` 是佩戴时长的代理。阶段 2 计划 R-16-1：它的语义是**窗口内有 Apple Watch
/// 心率样本的 5 分钟桶数**（规格 4.5 的桶聚合），不是样本条数——Series 12 每 5 秒一条心率，
/// 规格 4.4 原来的「600 条」只对应 50 分钟；佩戴充分阈值 ≥ 120 桶（= 10 小时）。字段名按契约保留。
/// 它的 nil 与 0 是两回事：nil 是「读不到」（没有 Apple Watch 来源），0 是「读到了但一个桶都没有」
/// （没戴或没同步）。承接清单第二节隐患 1 要求把这两者分开。
///
/// HealthKit 的聚合没有来源版本戳，`fetchedAt` 是唯一的时间戳；内容是否变化用
/// `hasSameMeasurements(as:)` 判断，而不是比较 `fetchedAt`。
public struct AppleDailyRecord: Sendable, Equatable, Codable {
    public let cycleID: CycleID
    public let windowStart: Date
    public let windowEnd: Date
    /// 窗口内步数总和，Apple Watch 与 iPhone 来源（HealthKit 已合并去重）。
    public let steps: Double?
    /// 窗口内步速均值，m/s，仅 iPhone 来源（规格 4.2：由手机而非手表产生）。
    public let walkingSpeed: Double?
    /// 窗口起点那一天最新一条 VO2 max 估计，mL/kg/min，仅 Apple Watch 来源；当日没有新估计则 nil。
    public let vo2Max: Double?
    /// 窗口内站立时长，小时的连续值（R-16-2：HealthKit `appleStandTime` 以分钟计，÷ 60）。
    public let standHours: Double?
    /// 窗口内有 Apple Watch 心率样本的 5 分钟桶数（R-16-1）。
    public let heartSampleCount: Int?
    public let fetchedAt: Date
    /// 窗口起点（主睡眠 end）所在当地日 D 的 Apple Watch 日间静息心率**终值**，bpm（规格 4.2 / 4.4；阶段 4 Task 6）：
    /// `RestingHeartRateReader.finalValue`——`fetchedAt` 早于 D+1 04:00 时 Apple 还可能替换估计，为 nil；之后取 D 当日最晚一条。
    /// 只进跨源一致性检查（`CrossSourceRHRCheck`），不进任何基线、引擎与年龄换算（规格 4.2「删除的来源」）。
    /// 阶段 4 之前落库的记录没有这个键：合成的 `Decodable` 对可选属性走 `decodeIfPresent`，解出 nil。
    public let restingHeartRate: Double?

    // MARK: 补充字段（阶段 7 Task 4 起；进引擎行的几项见 `engineFieldsMatch`）

    /// 白天窗内「零步桶」的 Apple Watch 心率中位数，bpm（规格 4.2 的白天心率佐证，审计第 11 项；T13 才消费）。
    /// 零步桶 = 有手表心率均值、且同一个 5 分钟桶里没有步数或步数和为 0 的桶（裁定 R-P7-G2）；这样的桶
    /// < `ZeroStepHeartRate.minimumBuckets`（24 个 = 2 h）时为 nil。没有手表心率来源或没有步数来源时也是 nil。
    public let zeroStepHeartRate: Double?
    /// 上面那类零步桶的个数（不足 24 个也照记，中位数才为 nil）；nil = 读不到（没有手表心率来源、没有步数来源或查询失败）。
    public let zeroStepBucketCount: Int?
    /// 窗内 Apple Watch 的「步行平均心率」样本（`walkingHeartRateAverage`，Apple 每天一条左右）的均值，bpm；只收手表来源。
    public let walkingHeartRateAverage: Double?
    /// 窗内 Apple Watch 的「一分钟心率恢复」样本（`heartRateRecoveryOneMinute`，锻炼后写入）的均值，次/分；只收手表来源。
    public let heartRateRecovery: Double?
    /// 窗内轮椅推动次数的总和（`pushCount`，手表开了轮椅模式才写）；只收手表来源。
    public let pushCount: Double?
    /// 窗内（按开始时刻）Apple 锻炼的最高气温元数据（`HKMetadataKeyWeatherTemperature`），°C（阶段 7 Task 18）：≥ 30 °C 的日子步行心率
    /// 不入滤波（`FeatureRowBuilder`）。没有锻炼、锻炼没带气温或读不到为 nil（nil = 不剔除）。
    public let maxWorkoutTemperatureCelsius: Double?
    /// 窗内 Apple Watch 来源的活动能量（`activeEnergyBurned`）总和，千卡（车道 I T33b，裁定 R-P7-I24）：只戴 Apple Watch 时它是白天负荷——
    /// `FeatureRowBuilder` 把它填进 Apple 夜间来源（`aw-`）那一行的 strain 槽（按设置），WHOOP 周期不读。读不到、没有手表来源为 nil。
    public let daytimeLoad: Double?
    /// 窗内 Apple Watch 写的心率变异性 RMSSD（`heartRateVariabilityRMSSD`，iOS 27 起白天约每 5 分钟一个）样本的中位数，毫秒（规格 4.2
    /// 「日间 HRV … 第一版不入模，只记录；第二版作为协变量候选」，2026-10-08 接上）。本系统没有这个类型（早于 iOS 27）、读不到或窗内
    /// 没有样本为 nil。不进引擎、不进任何判定。
    public let daytimeRMSSD: Double?
    /// 上面那个中位数用了几个样本（有这个类型、窗内没有样本时为 0）；本系统没有这个类型或读不到为 nil。
    public let daytimeRMSSDSampleCount: Int?

    /// 后加的参数都放在最后且缺省 nil：旧调用点（测试夹具、回放实验室）不必改。
    public init(
        cycleID: CycleID, windowStart: Date, windowEnd: Date,
        steps: Double?, walkingSpeed: Double?, vo2Max: Double?, standHours: Double?,
        heartSampleCount: Int?, fetchedAt: Date, restingHeartRate: Double? = nil,
        zeroStepHeartRate: Double? = nil, zeroStepBucketCount: Int? = nil,
        walkingHeartRateAverage: Double? = nil, heartRateRecovery: Double? = nil, pushCount: Double? = nil,
        maxWorkoutTemperatureCelsius: Double? = nil, daytimeLoad: Double? = nil,
        daytimeRMSSD: Double? = nil, daytimeRMSSDSampleCount: Int? = nil
    ) {
        self.cycleID = cycleID
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.steps = steps
        self.walkingSpeed = walkingSpeed
        self.vo2Max = vo2Max
        self.standHours = standHours
        self.heartSampleCount = heartSampleCount
        self.fetchedAt = fetchedAt
        self.restingHeartRate = restingHeartRate
        self.zeroStepHeartRate = zeroStepHeartRate
        self.zeroStepBucketCount = zeroStepBucketCount
        self.walkingHeartRateAverage = walkingHeartRateAverage
        self.heartRateRecovery = heartRateRecovery
        self.pushCount = pushCount
        self.maxWorkoutTemperatureCelsius = maxWorkoutTemperatureCelsius
        self.daytimeLoad = daytimeLoad
        self.daytimeRMSSD = daytimeRMSSD
        self.daytimeRMSSDSampleCount = daytimeRMSSDSampleCount
    }

    /// 窗长不超过 `DayBoundary.maximumDaytimeLength`：只含一个清醒日。2026-09-24 之前的口径落库的窗可以跨两三个白天
    ///（没戴 WHOOP 的夜让周期延长），这样的记录按窗累加的步数、站立不代表一天，建行时按缺失（`FeatureRowBuilder`）；
    /// 回填的日聚合一步会按现行窗重拉它们（`BackfillPlanner.dailyTargets`）。
    public var coversSingleWakingDay: Bool {
        windowEnd.timeIntervalSince(windowStart) <= DayBoundary.maximumDaytimeLength
    }

    /// 除 `fetchedAt` 之外的全部字段是否相同。
    ///
    /// 存储层用它判断「重拉一次、内容没变」：HealthKit 没有 `updated_at`，若拿 `fetchedAt`
    /// 当版本戳，每一次触发重拉都会被判成「来源更新」、白白触发一次引擎重放。
    /// `restingHeartRate` 纳入比较：次日 04:00 之前读到 nil、之后重拉拿到终值，必须落库（`.replaced`）。
    /// 补充字段同样纳入（裁定 R-P7-G4）：否则回填的补充字段重读（`BackfillPlanner.appleFieldsRevision`）读到了也落不了库。
    /// 只有补充字段变了的重拉因此也是 `.replaced`，日常结算据此要求一次重放——引擎行不读它们、`FeatureRowDigest` 不变，
    /// 那次重放从检查点续跑，与手表晚同步补齐步数是同一种代价。
    public func hasSameMeasurements(as other: AppleDailyRecord) -> Bool {
        cycleID == other.cycleID
            && windowStart == other.windowStart
            && windowEnd == other.windowEnd
            && steps == other.steps
            && walkingSpeed == other.walkingSpeed
            && vo2Max == other.vo2Max
            && standHours == other.standHours
            && heartSampleCount == other.heartSampleCount
            && restingHeartRate == other.restingHeartRate
            && zeroStepHeartRate == other.zeroStepHeartRate
            && zeroStepBucketCount == other.zeroStepBucketCount
            && walkingHeartRateAverage == other.walkingHeartRateAverage
            && heartRateRecovery == other.heartRateRecovery
            && pushCount == other.pushCount
            && maxWorkoutTemperatureCelsius == other.maxWorkoutTemperatureCelsius
            && daytimeLoad == other.daytimeLoad
            && daytimeRMSSD == other.daytimeRMSSD
            && daytimeRMSSDSampleCount == other.daytimeRMSSDSampleCount
    }

    /// 进引擎行的补充字段是否相同（阶段 7 Task 13 的零步心率、Task 18 的步行心率、心率恢复与决定剔除的锻炼气温、车道 I T33b 的白天负荷）。回填的补充字段重读
    ///（`withSupplementaryFields`）在它们变了时要求重放——引擎行变了（`BackfillService.refetch`）。
    public func engineFieldsMatch(_ other: AppleDailyRecord) -> Bool {
        zeroStepHeartRate == other.zeroStepHeartRate
            && walkingHeartRateAverage == other.walkingHeartRateAverage
            && heartRateRecovery == other.heartRateRecovery
            && maxWorkoutTemperatureCelsius == other.maxWorkoutTemperatureCelsius
            && daytimeLoad == other.daytimeLoad
    }

    /// 这一天是否高温日（阶段 7 Task 18）：窗内锻炼的最高气温 ≥ `threshold`（°C）。
    public func isHot(threshold: Double) -> Bool {
        (maxWorkoutTemperatureCelsius ?? -.infinity) >= threshold
    }

    /// 本条的周期、窗口与原有六个量不动，只把补充字段（八个，白天 RMSSD 连同它的样本数）换成 `fresh` 的（`fetchedAt` 也取 `fresh` 的：
    /// 它是内容的版本戳）。
    ///
    /// 回填的补充字段重读（`BackfillPlanner.appleFieldsRevision`，裁定 R-P7-G5）用它：按原窗口重读的记录里原有的量可能与库里
    /// 不同（手表晚同步），但这一项只补新字段——原有的量不变；进引擎行的补充字段（`engineFieldsMatch`）变了时调用方另要求重放。
    /// `fresh` 是别的周期或别的窗口时原样返回本条（不拼接两个白天）。
    public func withSupplementaryFields(from fresh: AppleDailyRecord) -> AppleDailyRecord {
        guard fresh.cycleID == cycleID, fresh.windowStart == windowStart, fresh.windowEnd == windowEnd else { return self }
        return AppleDailyRecord(
            cycleID: cycleID, windowStart: windowStart, windowEnd: windowEnd,
            steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            heartSampleCount: heartSampleCount, fetchedAt: fresh.fetchedAt, restingHeartRate: restingHeartRate,
            zeroStepHeartRate: fresh.zeroStepHeartRate, zeroStepBucketCount: fresh.zeroStepBucketCount,
            walkingHeartRateAverage: fresh.walkingHeartRateAverage, heartRateRecovery: fresh.heartRateRecovery,
            pushCount: fresh.pushCount, maxWorkoutTemperatureCelsius: fresh.maxWorkoutTemperatureCelsius,
            daytimeLoad: fresh.daytimeLoad, daytimeRMSSD: fresh.daytimeRMSSD, daytimeRMSSDSampleCount: fresh.daytimeRMSSDSampleCount
        )
    }
}
