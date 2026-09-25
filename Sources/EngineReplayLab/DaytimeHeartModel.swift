import Foundation
import ModelEngine

/// 白天零步心率与 Apple 日间 RHR（阶段 7 Task 2，计划「白天零步心率」；C3 与 A5 用）。第 d 天 = 夜 d 醒来之后的那个白天
///（`NightPlan` 的「醒来之后那个白天」，Apple 窗的那一天）。
///
/// 模型（区间逐人均匀抽，出处与证据强度）：
/// - 零步心率 = 睡眠 RHR 的个人基线（均值 + 季节 + 月尺度慢波动，与夜间同一套）+ 个人偏移 ~ N(+9, 3) bpm（Fenland 研究：坐位 − 睡眠
///   ≈ +10.7 bpm；审计建议 N(+9, 3)，中）+ 日噪声 AR(1)（SD ~ U(1.5, 3.0)、φ ~ U(0.2, 0.5)，裁定值，弱）+ 效应。
/// - 效应：感染簇首夜前 U{1, 2} 天起 +U(2, 6) bpm、此后随簇形（前驱日取首夜的簇形 0.6；Mishra 2020 的前驱，弱）；饮酒夜的**次日**
///   白天 +U(2, 5) × √(杯 / 2)（宿醉心动过速，推断）；大强度训练的次日 +U(0, 2)；热天（当天傍晚是热夜）+U(0.5, 2)。
/// - Apple 日间 RHR = 零步心率 − U(1, 3)（Apple 的日间静息估计取低位段，推断）。
/// - 缺失：20% 的用户手表基本不记白天心率，60–90% 的天没有（实地核对 1：78 / 88 天为 0）；其余按生活计划的手表缺失（1–6%）。
///
/// 取数：`ReplaySeed.Stream.daytimeHeart` 一条流：先 9 个个人参数，再每天恰好 2 个数，最后每个感染簇 2 个数（簇数随场景变，
/// 放在最后不牵动前面的逐日噪声——空跑与注入跑逐日成对）。
public struct DaytimeHeartModel: Sendable, Equatable {
    /// 个人偏移（零步心率 − 睡眠 RHR 基线），bpm。
    public let offset: Double
    /// 零步心率 − Apple 日间 RHR，bpm。
    public let appleDelta: Double
    /// 手表记白天心率（false = 那 20%「基本不记」的人）。
    public let recordsHeartRate: Bool
    /// 逐日零步心率（nil = 当天没有白天心率）。
    public let zeroStep: [Double?]
    /// 逐日的饮酒效应（bpm；测试核对「只让次日白天升」用）。
    public let drinkEffect: [Double]

    public init(offset: Double, appleDelta: Double, recordsHeartRate: Bool, zeroStep: [Double?], drinkEffect: [Double]) {
        self.offset = offset
        self.appleDelta = appleDelta
        self.recordsHeartRate = recordsHeartRate
        self.zeroStep = zeroStep
        self.drinkEffect = drinkEffect
    }

    public func zeroStepHeartRate(day: Int) -> Double? {
        zeroStep.indices.contains(day) ? zeroStep[day] : nil
    }

    public func appleRestingHeartRate(day: Int) -> Double? {
        zeroStepHeartRate(day: day).map { $0 - appleDelta }
    }

    /// 当天有白天心率（手表记了）。
    public func hasHeartRate(day: Int) -> Bool {
        zeroStepHeartRate(day: day) != nil
    }

    public static let offsetMean = 9.0
    public static let offsetSD = 3.0
    public static let nonRecordingShare = 0.2
    static let nonRecordingMissing = 0.6..<0.9
    static let noiseSD = 1.5..<3.0
    static let noisePhi = 0.2..<0.5
    static let appleDeltaRange = 1.0..<3.0
    static let drinkAmplitude = 2.0..<5.0
    static let trainingAmplitude = 0.0..<2.0
    static let hotAmplitude = 0.5..<2.0
    static let prodromeLeadDays: ClosedRange<Int> = 1...2
    static let infectionPeak = 2.0..<6.0

    public static func generate(
        user: SyntheticUser, effects: [InjectedEffect], data: ReplayScenario.DataVariant = .production
    ) -> DaytimeHeartModel {
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .daytimeHeart
        ))
        let offset = g.normal(mean: offsetMean, sd: offsetSD)
        let sd = g.uniform(noiseSD.lowerBound, noiseSD.upperBound)
        let phi = g.uniform(noisePhi.lowerBound, noisePhi.upperBound)
        let appleDelta = g.uniform(appleDeltaRange.lowerBound, appleDeltaRange.upperBound)
        let nonRecording = g.bernoulli(nonRecordingShare)
        let missingShare = g.uniform(nonRecordingMissing.lowerBound, nonRecordingMissing.upperBound)
        let drinkAmp = g.uniform(drinkAmplitude.lowerBound, drinkAmplitude.upperBound)
        let trainingAmp = g.uniform(trainingAmplitude.lowerBound, trainingAmplitude.upperBound)
        let hotAmp = g.uniform(hotAmplitude.lowerBound, hotAmplitude.upperBound)

        let nights = user.nights
        let count = nights.count
        var innovations: [Double] = []
        var missingDraws: [Double] = []
        innovations.reserveCapacity(count)
        missingDraws.reserveCapacity(count)
        for _ in 0..<count {
            innovations.append(g.nextGaussian())
            missingDraws.append(g.nextUnitOpen())
        }
        let noise = LifePlanner.ar1(innovations, phi: phi)

        // 感染簇的前驱：每簇 2 个数（放在最后）。
        var prodrome = [Double](repeating: 0, count: count)
        for effect in effects {
            guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
            let lead = g.integer(prodromeLeadDays.lowerBound, prodromeLeadDays.upperBound)
            let peak = g.uniform(infectionPeak.lowerBound, infectionPeak.upperBound)
            let firstNightShape = cluster.shape(atNight: cluster.startNight)
            for day in (cluster.startNight - lead)..<cluster.startNight where prodrome.indices.contains(day) {
                prodrome[day] = max(prodrome[day], peak * firstNightShape)
            }
            for day in cluster.startNight...cluster.lastNight where prodrome.indices.contains(day) {
                prodrome[day] = max(prodrome[day], peak * cluster.shape(atNight: day))
            }
        }

        let physiologyOn: Double = data == .noiseOnly ? 0 : 1
        let p = user.traits.physiology
        let seasonal = user.traits.seasonal
        let wander = user.traits.wander
        var values: [Double?] = []
        var drinks: [Double] = []
        values.reserveCapacity(count)
        drinks.reserveCapacity(count)
        for day in 0..<count {
            let plan = nights[day]
            let drink = plan.drinks > 0 ? drinkAmp * (Double(plan.drinks) / 2).squareRoot() : 0
            let training = day >= 1 && nights[day - 1].daytimeHeavy ? trainingAmp : 0
            let hot = day + 1 < count && nights[day + 1].isHotNight ? hotAmp : 0
            let value = p.rhrMean
                + physiologyOn * (plan.seasonal * seasonal.rhr + wander.rhr * plan.noise.wanderRHR)
                + offset
                + sd * noise[day]
                + physiologyOn * (drink + training + hot)
                + prodrome[day]
            let missing = data == .noiseOnly
                ? false
                : (nonRecording && missingDraws[day] < missingShare) || plan.isWatchMissing
            values.append(missing ? nil : value)
            drinks.append(physiologyOn * drink)
        }
        return DaytimeHeartModel(
            offset: offset, appleDelta: appleDelta, recordsHeartRate: !nonRecording, zeroStep: values, drinkEffect: drinks
        )
    }
}
