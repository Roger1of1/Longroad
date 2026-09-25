import Foundation
import ModelEngine

/// 心肺通道（阶段 7 Task 2，计划「心肺通道」；C4 的 T18 用，AD 表）：逐日的步行平均心率与一分钟心率恢复。第 d 天同 `DaytimeHeartModel`。
///
/// 模型（区间逐人均匀抽，**弱**，量级取 Apple「步行平均心率」与运动后一分钟恢复的常见范围）：
/// - 步行平均心率：当天步数 ≥ 3000 且手表记了白天心率才有；每人均值 U(95, 115)、日 SD U(3, 5)；热天 +U(2, 4)；
///   随慢变化注入的 VO2 max 下降同步上升（系数 1 bpm / (mL/kg/min)：大幅度 −4 → +4，中等 −2 → +2；计划第 6.1 节 AD 表的「8 周 +4」）。
/// - 心率恢复：训练日的 50% 有（手表记了心率时）；每人均值 U(20, 40)、SD U(4, 7)；随 VO2 max 下降同步下降（同一系数，−4 → −4）。
///
/// 取数：`ReplaySeed.Stream.cardio` 一条流：先 5 个个人参数，再每天恰好 3 个数。与注入什么效应无关（空跑与注入跑逐日成对）。
public struct CardioChannels: Sendable, Equatable {
    public let walkingHeartRate: [Double?]
    public let heartRateRecovery: [Double?]
    /// 个人均值（步行心率、心率恢复），bpm。
    public let walkingMean: Double
    public let recoveryMean: Double

    public init(walkingHeartRate: [Double?], heartRateRecovery: [Double?], walkingMean: Double, recoveryMean: Double) {
        self.walkingHeartRate = walkingHeartRate
        self.heartRateRecovery = heartRateRecovery
        self.walkingMean = walkingMean
        self.recoveryMean = recoveryMean
    }

    public static let minimumSteps = 3_000.0
    /// VO2 max 每下降 1 mL/kg/min，步行心率 +1、心率恢复 −1（bpm）。
    public static let vo2Coupling = 1.0
    static let walkingMeanRange = 95.0..<115.0
    static let walkingSDRange = 3.0..<5.0
    static let hotRiseRange = 2.0..<4.0
    static let recoveryMeanRange = 20.0..<40.0
    static let recoverySDRange = 4.0..<7.0
    static let recoveryShare = 0.5

    /// `observations` 给步数（与注入同一场景），`daytime` 给当天有没有白天心率。
    public static func generate(
        user: SyntheticUser, observations: [NightObservation], effects: [InjectedEffect], daytime: DaytimeHeartModel
    ) -> CardioChannels {
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .cardio
        ))
        let walkingMean = g.uniform(walkingMeanRange.lowerBound, walkingMeanRange.upperBound)
        let walkingSD = g.uniform(walkingSDRange.lowerBound, walkingSDRange.upperBound)
        let hotRise = g.uniform(hotRiseRange.lowerBound, hotRiseRange.upperBound)
        let recoveryMean = g.uniform(recoveryMeanRange.lowerBound, recoveryMeanRange.upperBound)
        let recoverySD = g.uniform(recoverySDRange.lowerBound, recoverySDRange.upperBound)
        let nights = user.nights
        var walking: [Double?] = []
        var recovery: [Double?] = []
        walking.reserveCapacity(nights.count)
        recovery.reserveCapacity(nights.count)
        for day in nights.indices {
            let zWalking = g.nextGaussian()
            let uRecovery = g.nextUnitOpen()
            let zRecovery = g.nextGaussian()
            let vo2Change = EffectLoad(effects: effects, night: day).vo2Max
            let hasHeart = daytime.hasHeartRate(day: day)
            let steps = observations.indices.contains(day) ? observations[day].steps ?? 0 : 0
            let hot = day + 1 < nights.count && nights[day + 1].isHotNight ? hotRise : 0
            walking.append(
                hasHeart && steps >= minimumSteps
                    ? walkingMean + walkingSD * zWalking + hot - vo2Coupling * vo2Change
                    : nil
            )
            recovery.append(
                hasHeart && nights[day].daytimeTrains && uRecovery < recoveryShare
                    ? recoveryMean + recoverySD * zRecovery + vo2Coupling * vo2Change
                    : nil
            )
        }
        return CardioChannels(
            walkingHeartRate: walking, heartRateRecovery: recovery, walkingMean: walkingMean, recoveryMean: recoveryMean
        )
    }
}
