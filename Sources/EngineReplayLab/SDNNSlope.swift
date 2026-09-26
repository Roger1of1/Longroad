import Foundation
import ModelEngine
import VitalsCore

/// 车道 I T38（预注册见车道 I 计划 T38 节，先于回放提交）：只有 SDNN 的表的夜，ln SDNN **只进坡度**（SWC 带）的离线变体。
/// 一格 = 带宽下限 f × 样本数门 g：当夜 SDNN 样本 ≥ g 才算有值，把这一行的 ln rMSSD 换成 ln SDNN（只有 SDNN 的表 ln rMSSD 恒缺，
/// 不会覆盖真的 RMSSD），再用生产的 `SWCBand.step`（半宽下限 f）逐日重算带与持续带；档 = `StatusItem.tier`，急性黄 / 确认红取轨迹里的。
/// 主滤波、长期层、急性层与推送都不读它，所以只改档位。
public struct SDNNSlopeVariant: Sendable, Hashable, Comparable {
    /// 带的半宽下限（ln 单位）。
    public let floor: Double
    /// 当夜 SDNN 样本至少这么多条才算有值。
    public let minimumSamples: Int

    public init(floor: Double, minimumSamples: Int) {
        self.floor = floor
        self.minimumSamples = minimumSamples
    }

    /// 预注册的六格，按 (f, g) 升序。
    public static let grid: [SDNNSlopeVariant] = [0.10, 0.15, 0.20].flatMap { floor in
        [1, 3].map { SDNNSlopeVariant(floor: floor, minimumSamples: $0) }
    }

    public var label: String { String(format: "f %.2f · g %d", floor, minimumSamples) }

    public static func < (lhs: SDNNSlopeVariant, rhs: SDNNSlopeVariant) -> Bool {
        (lhs.floor, lhs.minimumSamples) < (rhs.floor, rhs.minimumSamples)
    }

    /// 这一格下每天的档（与 `trace.days` 一一对应）。
    public func tiers(trace: UserRunTrace) -> [StatusTier?] {
        trace.offlineSlopeTiers(floor: floor) { row, day in
            if let value = row.lnRMSSD { return value }
            guard let sdnn = day.lnSDNN, let count = day.sdnnSampleCount, count >= minimumSamples else { return nil }
            return sdnn
        }
    }
}

extension UserRunTrace {

    /// 离线重算 SWC 带与持续带、给出每天的档（车道 I T38）：与引擎第 7 步同一个函数（`SWCBand.step`）、同一条改标时间线
    ///（`DayTrace.relabelsChanged` 复原每一步 SWC 看到的 `EngineSnapshot.relabels`，判定夜的临时 EXOGENOUS 照引擎加上）、
    /// 同样在冷启动与换硬件的那一步把状态换成初值、层未激活时不推进。`value` 给每行进带的 HRV 值；取 `row.lnRMSSD`、下限取生产值时，
    /// 结果与引擎的生产档位逐日相同（`SDNNSlopeTests` 钉住）。
    func offlineSlopeTiers(floor: Double, value: (FeatureRow, DayTrace) -> Double?) -> [StatusTier?] {
        var rows = self.rows
        for day in days where rows.indices.contains(day.row) {
            rows[day.row] = rows[day.row].replacingLnRMSSD(value(rows[day.row], day))
        }
        var state = SWCState()
        var relabels: [Int: ContextLabel] = [:]
        return days.map { day -> StatusTier? in
            if let changed = day.relabelsChanged { relabels = changed }
            if day.swcStateReset { state = SWCState() }
            guard day.layers.swcBand, rows.indices.contains(day.row) else { return day.tier(band: .unavailable) }
            var overrides = relabels
            if day.acute == .exogenousSingleNight { overrides[day.row] = .exogenous }
            let step = SWCBand.step(&state, rows: rows, at: day.row, labelOverrides: overrides, minimumHalfWidth: floor)
            return day.tier(band: step.sustainedPosition)
        }
    }
}

extension FeatureRow {

    /// 换掉 ln rMSSD 的副本，其余字段逐一相同（实验室的离线坡度变体用）。`lnSDNN` 置 nil：变体自己决定这一夜进带的值，
    /// 带宽下限只按变体的 f（ModelEngine 2.16.0 起生产的 SDNN 下限不掺进来）。
    func replacingLnRMSSD(_ value: Double?) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: value, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: nil
        )
    }
}

/// AN 表的一组计数（一个用户或一群人合计）：Apple 口径空跑里某一种取档（现行或一格变体）对同一用户 WHOOP 口径生产档位的对照，
/// 与 Apple 口径三个 HRV 慢变化注入的爬坡痕迹。夜按生活计划夜（`DayTrace.night`）配对。
public struct SDNNSlopeCounts: Sendable, Equatable {
    /// WHOOP 口径空跑里有档的夜（目标的分母）。
    public var whoopTierNights = 0
    /// 这种取档与 WHOOP 同档的夜（目标的分子）。
    public var matchedNights = 0
    /// 两边都有档的夜，与其中一边 Go、另一边 Care 的夜（反向率）。
    public var bothTierNights = 0
    public var oppositeNights = 0
    /// 这种取档下 SWC 层激活的天、其中有档的天、Care 的天、翻档次数（跳过缺档日）。
    public var swcDays = 0
    public var tierDays = 0
    public var careDays = 0
    public var flips = 0
    /// Apple 口径三个注入（按 `SDNNSlopeTally.rampKinds` 的顺序，配置里有的才在）的爬坡痕迹。
    public var ramps: [TierRampOutcome] = []

    public init() {}

    public static func + (lhs: SDNNSlopeCounts, rhs: SDNNSlopeCounts) -> SDNNSlopeCounts {
        var sum = lhs
        sum.whoopTierNights += rhs.whoopTierNights
        sum.matchedNights += rhs.matchedNights
        sum.bothTierNights += rhs.bothTierNights
        sum.oppositeNights += rhs.oppositeNights
        sum.swcDays += rhs.swcDays
        sum.tierDays += rhs.tierDays
        sum.careDays += rhs.careDays
        sum.flips += rhs.flips
        sum.ramps += rhs.ramps
        return sum
    }

    /// 与 WHOOP 同档的覆盖（目标）。
    public var matchedCoverage: Double? { whoopTierNights > 0 ? Double(matchedNights) / Double(whoopTierNights) : nil }
    public var oppositeRate: Double? { bothTierNights > 0 ? Double(oppositeNights) / Double(bothTierNights) : nil }
    public var tierShare: Double? { swcDays > 0 ? Double(tierDays) / Double(swcDays) : nil }
    public var careShare: Double? { swcDays > 0 ? Double(careDays) / Double(swcDays) : nil }
    /// 翻档 / 激活人年（SWC 层激活的天 ÷ 365.25）。
    public var flipsPerActiveYear: Double? { swcDays > 0 ? Double(flips) / (Double(swcDays) / 365.25) : nil }

    /// 一条空跑轨迹在给定档位下的对照（`whoopTiers`：WHOOP 口径空跑按生活计划夜的生产档位；`whoopTierNights` 由调用方填）。
    init(days: [DayTrace], tiers: [StatusTier?], whoopTiers: [Int: StatusTier]) {
        var last: StatusTier?
        for (index, day) in days.enumerated() where day.layers.swcBand {
            swcDays += 1
            guard let tier = tiers[index] else { continue }
            tierDays += 1
            if tier == .care { careDays += 1 }
            if let previous = last, previous != tier { flips += 1 }
            last = tier
        }
        for (index, day) in days.enumerated() {
            guard let tier = tiers[index], let whoop = whoopTiers[day.night] else { continue }
            bothTierNights += 1
            if tier == whoop { matchedNights += 1 }
            if Set([tier, whoop]) == [.go, .care] { oppositeNights += 1 }
        }
    }
}

/// AN 表（车道 I T38）的一个用户：只有 SDNN 的机型的用户才有 WHOOP 参照、现行与六格；Series 12 的用户只记 Apple 生产档位对 WHOOP 的
/// 对照（「好到什么程度」的参照）。配置里没有 Apple 空跑时为空。
public struct SDNNSlopeTally: Sendable, Equatable {
    /// 只有 SDNN 的机型的用户数。
    public var sdnnUsers = 0
    /// WHOOP 口径自己（同一批人）：翻档、Care 占比与爬坡的参照；同档覆盖恒为 1。
    public var whoop = SDNNSlopeCounts()
    /// Apple 口径的生产档位：ModelEngine 2.16.0 之前是预注册的对照「现行」（只有 SDNN 的表没有坡度档）；2.16.0 起生产读 ln SDNN
    ///（T38 第二部分），与 f 0.20 · g 1 那一格逐位相同（`SDNNSlopeTests` 钉住）。
    public var current = SDNNSlopeCounts()
    public var variants: [SDNNSlopeVariant: SDNNSlopeCounts] = [:]
    /// Series 12 / Ultra 4 的用户：Apple 生产档位对 WHOOP。
    public var series12Users = 0
    public var series12 = SDNNSlopeCounts()
    /// 离线重算的自检：WHOOP 口径空跑用 ln rMSSD 与生产下限重算，与引擎生产档位逐日相同的天 / 全部天（应当全同）。
    public var reproducedDays = 0
    public var reproductionDays = 0

    public init() {}

    /// AN 表看的三个注入（与 Z 表同一组 HRV 慢变化）。
    public static let rampKinds: [ReplayScenario.Effects] = [.hrvDecline, .hrvFastDecline, .hrvRise]

    public static func + (lhs: SDNNSlopeTally, rhs: SDNNSlopeTally) -> SDNNSlopeTally {
        var sum = lhs
        sum.sdnnUsers += rhs.sdnnUsers
        sum.whoop = lhs.whoop + rhs.whoop
        sum.current = lhs.current + rhs.current
        for (variant, counts) in rhs.variants { sum.variants[variant] = (lhs.variants[variant] ?? SDNNSlopeCounts()) + counts }
        sum.series12Users += rhs.series12Users
        sum.series12 = lhs.series12 + rhs.series12
        sum.reproducedDays += rhs.reproducedDays
        sum.reproductionDays += rhs.reproductionDays
        return sum
    }

    /// 一个用户（`device` = 这个人 Apple 口径的手表档）。需要 WHOOP 与 Apple 两个空跑；注入跑有几个算几个。
    public init(traces: [ReplayScenario: UserRunTrace], device: AppleDeviceClass?) {
        guard let device, let whoopNull = traces[.null], let appleNull = traces[.appleNull] else { return }
        var whoopTiers: [Int: StatusTier] = [:]
        for day in whoopNull.days {
            if let tier = day.productionTier { whoopTiers[day.night] = tier }
        }
        let whoopTierNights = whoopNull.days.filter { $0.productionTier != nil }.count

        // 离线重算的自检（WHOOP 口径，ln rMSSD、生产下限）。
        let reproduced = whoopNull.offlineSlopeTiers(floor: EngineParameters.SWC.minimumHalfWidth) { row, _ in row.lnRMSSD }
        reproductionDays = whoopNull.days.count
        reproducedDays = zip(reproduced, whoopNull.days).filter { pair in pair.0 == pair.1.productionTier }.count

        func counts(_ tiersOf: (UserRunTrace) -> [StatusTier?], null: UserRunTrace, ramps: [UserRunTrace]) -> SDNNSlopeCounts {
            let nullTiers = tiersOf(null)
            var result = SDNNSlopeCounts(days: null.days, tiers: nullTiers, whoopTiers: whoopTiers)
            result.whoopTierNights = whoopTierNights
            result.ramps = ramps.flatMap { trace in
                TierRampOutcome.outcomes(trace: trace, tiers: tiersOf(trace), nullTrace: null, nullTiers: nullTiers)
            }
            return result
        }
        let production: (UserRunTrace) -> [StatusTier?] = { $0.days.map(\.productionTier) }
        let appleRamps = Self.rampKinds.compactMap { traces[ReplayScenario(effects: $0, data: .appleWatch)] }

        if device.hasRMSSD {
            series12Users = 1
            series12 = counts(production, null: appleNull, ramps: appleRamps)
            return
        }
        sdnnUsers = 1
        let whoopRamps = Self.rampKinds.compactMap { traces[ReplayScenario(effects: $0)] }
        whoop = counts(production, null: whoopNull, ramps: whoopRamps)
        current = counts(production, null: appleNull, ramps: appleRamps)
        for variant in SDNNSlopeVariant.grid {
            variants[variant] = counts(variant.tiers(trace:), null: appleNull, ramps: appleRamps)
        }
    }
}
