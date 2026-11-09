import Foundation

/// 一夜的「生活计划」：日历、行为、佩戴与全部噪声抽样（阶段 A 的产物）。
///
/// 第 d 夜 = 当地日历日 `dayNumber` 晚上入睡的那一觉，加上它醒来之后的白天（WHOOP 周期模型，`FeatureRow` 的对齐图）。
/// 计划里没有任何观测值：观测值由 `PhysiologyModel` 按计划与注入效应确定地算出（阶段 B）。
/// 所以空跑与注入跑共享同一份计划、同一组噪声，差别只来自效应本身（成对比较）。
public struct NightPlan: Sendable, Equatable {
    /// 入睡那晚的当地日历日序号（1970-01-01 为 0）。
    public let dayNumber: Int
    /// 当夜所在时区的偏移，秒（家庭时区 + 夏令时 + 出行）。
    public let offsetSeconds: Int
    /// 入睡那晚的星期，0 = 周一 … 6 = 周日。
    public let nightWeekday: Int
    /// 季节相位：+1 = 隆冬、−1 = 盛夏（已按半球取向）。
    public let seasonal: Double
    public let isHoliday: Bool
    /// 出行期间相对家庭时区的偏移，小时；在家为 0。
    public let tripDeltaHours: Int
    public let isOnTrip: Bool
    /// 时差反应强度 0…1（跨 ≥2 时区的到达与返回后逐夜衰减）。
    public let jetlag: Double
    /// 时差造成的当地入睡推迟（东向为正），分钟。
    public let jetlagOnsetShift: Double

    /// 入睡前喝的杯数。
    public let drinks: Int
    /// 偶发晚睡的额外推迟，分钟（与周末无关）。
    public let randomLateMinutes: Double
    public let isHotNight: Bool
    /// 黄体期权重 0…1（月经周期后半段抬升，经期前两天回落）；男性恒 0。
    public let lutealWeight: Double

    /// 醒来之后那个白天的劳损（WHOOP strain 0–21）。
    public let daytimeStrain: Double
    public let daytimeTrains: Bool
    public let daytimeHeavy: Bool
    /// 白天有一次户外有氧，Apple 产出一次 VO2 max 估计。
    public let hasVO2MaxEstimate: Bool
    public let hasNap: Bool

    /// WHOOP 当夜记录到主睡眠（没戴则没有这个周期，前一周期延长）。
    public let isRecorded: Bool
    public let isRecoveryUnscored: Bool
    public let isSpO2Missing: Bool
    public let isSkinTempMissing: Bool
    public let isWatchMissing: Bool
    public let isWalkingSpeedMissing: Bool

    public let noise: NightNoise
    /// The night's raw production draws that the realism variants reuse (TS-6 preregistration, section 3.1 item 2): kept in
    /// the plan so that a variant can recompute a quantity from the same draws; production reads none of them.
    public let draws: NightRawDraws
}

/// Raw draws of one night as `NightDraws.draw` took them from `ReplaySeed.Stream.life` (no value is changed by keeping them):
/// the drinking uniform and the drink-count Gaussian, and the Gaussian innovations of the four nightly AR(1) residuals before
/// the recursion. `RealismModel` re-applies G6's drinking probability to `uDrink` and rebuilds the AR(1) series of G2 and G4 from
/// the innovations.
public struct NightRawDraws: Sendable, Equatable {
    public let uDrink: Double
    public let zDrinks: Double
    public let innovationRHR: Double
    public let innovationHRV: Double
    public let innovationRespiratory: Double
    public let innovationSkinTemp: Double
}

/// 一夜的全部噪声，单位方差。AR / OU 分量已按自相关递推好，调用方只乘振幅。
public struct NightNoise: Sendable, Equatable {
    // AR(1) 残差（夜间）
    public let rhr: Double
    public let lnRMSSD: Double
    public let respiratoryRate: Double
    public let skinTemp: Double
    public let spo2: Double
    // AR(1) 残差（白天）
    public let steps: Double
    public let walkingSpeed: Double
    // OU 慢波动
    public let wanderRHR: Double
    public let wanderVO2Max: Double
    public let wanderWalkingSpeed: Double
    public let wanderSteps: Double
    /// 所在周（周一起）的周级冲击。
    public let weekShock: Double
    // 独立同分布
    public let totalSleep: Double
    public let onset: Double
    public let rem: Double
    public let slowWave: Double
    public let awake: Double
    public let vo2MaxMeasurement: Double
    public let standHours: Double
    /// 作息不规律注入（`SlowChange.Kind.sleepIrregularity`）用的独立抽样；空跑里乘 0。
    public let irregularity: Double
}
