import Foundation
import ModelEngine

/// AD 表（阶段 7 Task 2 的模型部分；Task 18 加引擎部分：空跑发现率与检出）：步行平均心率与心率恢复的有值天数、差分噪声 √(Var(Δx)/2)
///（校准清单第 64 条的口径），以及慢变化注入（VO2 max 大幅度下降同一时点）保持段里两通道相对成对空跑的变化。可相加。
public struct CardioTally: Sendable, Equatable {
    public var users = 0
    public var days = 0
    public var walkingDays = 0
    public var recoveryDays = 0
    /// 相邻两个有值日之差的平方和与个数。
    public var walkingDifferenceSquares = 0.0
    public var walkingDifferences = 0
    public var recoveryDifferenceSquares = 0.0
    public var recoveryDifferences = 0
    /// 保持段（开始后第 56–111 夜）里注入 − 成对空跑的均值（每个注入用户一个）。
    public var walkingInjectionDeltas: [Double] = []
    public var recoveryInjectionDeltas: [Double] = []
    /// 阶段 7 Task 18（引擎部分）：空跑的长期层激活天与两个通道的 8 周发现数（两个方向合计）。
    public var nullLongTermDays = 0
    public var walkingNullFindings = 0
    public var recoveryNullFindings = 0
    /// 慢变化（VO2 大幅度下降）注入窗（开始后 112 夜）内报出同方向（变差）发现的注入，与注入总数。
    public var walkingDetections = DetectionTally()
    public var recoveryDetections = DetectionTally()

    public init() {}

    /// `nullTrace` / `slowTrace`：生产引擎的空跑与慢变化（大幅度）轨迹；给了才数 T18 的发现率与检出（模型部分照旧只看 `CardioChannels`）。
    public init(
        user: SyntheticUser, largeSlowEffects: [InjectedEffect]?, nullTrace: UserRunTrace? = nil, slowTrace: UserRunTrace? = nil
    ) {
        self.init(modelPartFor: user, largeSlowEffects: largeSlowEffects)
        if let nullTrace {
            for day in nullTrace.days {
                if day.layers.longTerm { nullLongTermDays += 1 }
                for finding in day.longTermFindings where !finding.isYearOverYear {
                    if finding.key == .walkingHeartRate { walkingNullFindings += 1 }
                    if finding.key == .heartRateRecovery { recoveryNullFindings += 1 }
                }
            }
        }
        if let slowTrace {
            for effect in slowTrace.effects {
                guard case .slow(let change) = effect, change.kind == .vo2MaxDecline else { continue }
                let window = EffectEvaluator.window(of: effect)
                func events(_ key: FeatureKey) -> [Int] {
                    slowTrace.days.filter { day in
                        day.longTermFindings.contains { $0.key == key && !$0.isImprovement && !$0.isYearOverYear }
                    }.map(\.night)
                }
                walkingDetections.record(
                    delay: EffectEvaluator.delay(eventNights: events(.walkingHeartRate), window: window), backgroundHit: false
                )
                recoveryDetections.record(
                    delay: EffectEvaluator.delay(eventNights: events(.heartRateRecovery), window: window), backgroundHit: false
                )
            }
        }
    }

    /// 模型部分（阶段 7 Task 2，只看 `CardioChannels`）。
    private init(modelPartFor user: SyntheticUser, largeSlowEffects: [InjectedEffect]?) {
        let observations = PhysiologyModel.observe(user: user, effects: [])
        let daytime = DaytimeHeartModel.generate(user: user, effects: [])
        let null = CardioChannels.generate(user: user, observations: observations, effects: [], daytime: daytime)
        users = 1
        days = null.walkingHeartRate.count
        walkingDays = null.walkingHeartRate.compactMap { $0 }.count
        recoveryDays = null.heartRateRecovery.compactMap { $0 }.count
        (walkingDifferenceSquares, walkingDifferences) = Self.differences(null.walkingHeartRate)
        (recoveryDifferenceSquares, recoveryDifferences) = Self.differences(null.heartRateRecovery)
        guard let largeSlowEffects,
              let change = largeSlowEffects.compactMap({ effect -> SlowChange? in
                  guard case .slow(let change) = effect, change.kind == .vo2MaxDecline else { return nil }
                  return change
              }).first
        else { return }
        let injectedObservations = PhysiologyModel.observe(user: user, effects: largeSlowEffects)
        let injectedDaytime = DaytimeHeartModel.generate(user: user, effects: largeSlowEffects)
        let injected = CardioChannels.generate(
            user: user, observations: injectedObservations, effects: largeSlowEffects, daytime: injectedDaytime
        )
        let hold = (change.startNight + change.rampDays)..<(change.startNight + EffectEvaluator.slowWindowNights)
        func delta(_ a: [Double?], _ b: [Double?]) -> Double? {
            let pairs = hold.filter { a.indices.contains($0) && b.indices.contains($0) }.compactMap { day -> Double? in
                guard let x = a[day], let y = b[day] else { return nil }
                return x - y
            }
            return pairs.isEmpty ? nil : pairs.reduce(0, +) / Double(pairs.count)
        }
        if let walking = delta(injected.walkingHeartRate, null.walkingHeartRate) { walkingInjectionDeltas = [walking] }
        if let recovery = delta(injected.heartRateRecovery, null.heartRateRecovery) { recoveryInjectionDeltas = [recovery] }
    }

    /// 相邻两个有值日之差的平方和与个数。
    static func differences(_ values: [Double?]) -> (Double, Int) {
        let present = values.compactMap { $0 }
        var squares = 0.0
        for (a, b) in zip(present, present.dropFirst()) {
            squares += (b - a) * (b - a)
        }
        return (squares, max(0, present.count - 1))
    }

    /// 差分噪声 √(Var(Δx)/2)（均值为 0 的差分）。
    public static func differenceNoise(squares: Double, count: Int) -> Double? {
        count > 0 ? (squares / Double(count) / 2).squareRoot() : nil
    }

    public static func + (lhs: CardioTally, rhs: CardioTally) -> CardioTally {
        var sum = lhs
        sum.users += rhs.users
        sum.days += rhs.days
        sum.walkingDays += rhs.walkingDays
        sum.recoveryDays += rhs.recoveryDays
        sum.walkingDifferenceSquares += rhs.walkingDifferenceSquares
        sum.walkingDifferences += rhs.walkingDifferences
        sum.recoveryDifferenceSquares += rhs.recoveryDifferenceSquares
        sum.recoveryDifferences += rhs.recoveryDifferences
        sum.walkingInjectionDeltas += rhs.walkingInjectionDeltas
        sum.recoveryInjectionDeltas += rhs.recoveryInjectionDeltas
        sum.nullLongTermDays += rhs.nullLongTermDays
        sum.walkingNullFindings += rhs.walkingNullFindings
        sum.recoveryNullFindings += rhs.recoveryNullFindings
        sum.walkingDetections = sum.walkingDetections + rhs.walkingDetections
        sum.recoveryDetections = sum.recoveryDetections + rhs.recoveryDetections
        return sum
    }
}

extension CardioTally {
    /// T18 的预注册验收（计划 T18「预注册验收（AD 表）」）：每个通道空跑发现 ≤ 0.2 / 长期层激活人年。长期层合计 ≤ 2 与推送 ≤ 6.0 在全表
    ///（第 16 / 18 节的长期与推送列，这两键已在其中）上看，这里只判本通道的一条。
    public static let nullFindingBudget = 0.2

    public var walkingNullRate: Double? { NullTally.rate(walkingNullFindings, perDays: nullLongTermDays) }
    public var recoveryNullRate: Double? { NullTally.rate(recoveryNullFindings, perDays: nullLongTermDays) }
}
