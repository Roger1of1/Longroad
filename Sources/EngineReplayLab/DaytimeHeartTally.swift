import Foundation
import ModelEngine
import VitalsCore

/// X 表的白天零步心率行（阶段 7 Task 2；C3 = T13 的现行基线）。可相加。跨源 RHR 的行在 `CrossSourceTally`（阶段 7 Task 5）。
///
/// 白天零步心率（`DaytimeHeartModel`）：有值天数占比；空跑里对自己的滞后基线（第 d−21…d−7 天的中位与 1.4826 × MAD，≥ 8 个值，
/// 与夜间 `RobustBaseline` 同一窗形）的 z；感染簇首夜前 1–2 天 z ≥ 2 的比例（急性注入）对照饮酒次日与其余天（空跑）。
public struct DaytimeHeartTally: Sendable, Equatable {
    public var users = 0
    public var nonRecordingUsers = 0
    public var offsets: [Double] = []
    public var days = 0
    public var validDays = 0
    /// 空跑零步心率对滞后基线的 z（上升为恶化）。
    public var z = ZMoments()
    public var infectionClusters = 0
    public var prodromeHits = 0
    public var drinkingDays = 0
    public var drinkingHits = 0
    public var otherDays = 0
    public var otherHits = 0

    public init() {}

    static let baselineWindow = EngineParameters.Baseline.lagEndDays...EngineParameters.Baseline.lagStartDays
    static let minimumBaselineValues = 8

    public init(user: SyntheticUser, acuteTrace: UserRunTrace?) {
        let null = DaytimeHeartModel.generate(user: user, effects: [])
        users = 1
        nonRecordingUsers = null.recordsHeartRate ? 0 : 1
        offsets = [null.offset]
        days = null.zeroStep.count
        validDays = null.zeroStep.compactMap { $0 }.count
        let nullZ = Self.laggedZ(null.zeroStep)
        for (day, value) in nullZ.enumerated() {
            guard let value else { continue }
            z.add(value, worseningIsNegative: false)
            if user.nights[day].drinks > 0 {
                drinkingDays += 1
                if value >= 2 { drinkingHits += 1 }
            } else {
                otherDays += 1
                if value >= 2 { otherHits += 1 }
            }
        }
        if let acuteTrace {
            let acute = DaytimeHeartModel.generate(user: user, effects: acuteTrace.effects)
            let acuteZ = Self.laggedZ(acute.zeroStep)
            for effect in acuteTrace.effects {
                guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
                infectionClusters += 1
                let before = [cluster.startNight - 1, cluster.startNight - 2].filter(acuteZ.indices.contains)
                if before.contains(where: { (acuteZ[$0] ?? -.infinity) >= 2 }) { prodromeHits += 1 }
            }
        }
    }

    public static func + (lhs: DaytimeHeartTally, rhs: DaytimeHeartTally) -> DaytimeHeartTally {
        var sum = lhs
        sum.users += rhs.users
        sum.nonRecordingUsers += rhs.nonRecordingUsers
        sum.offsets += rhs.offsets
        sum.days += rhs.days
        sum.validDays += rhs.validDays
        sum.z = sum.z + rhs.z
        sum.infectionClusters += rhs.infectionClusters
        sum.prodromeHits += rhs.prodromeHits
        sum.drinkingDays += rhs.drinkingDays
        sum.drinkingHits += rhs.drinkingHits
        sum.otherDays += rhs.otherDays
        sum.otherHits += rhs.otherHits
        return sum
    }

    // MARK: - 计算

    /// 逐日对滞后基线的 z：第 d−21…d−7 天的有值者 ≥ 8 个才算，刻度 1.4826 × MAD（MAD 为 0 时 nil）。
    public static func laggedZ(_ values: [Double?]) -> [Double?] {
        values.indices.map { day in
            guard let value = values[day] else { return nil }
            let window = (day - baselineWindow.upperBound)...(day - baselineWindow.lowerBound)
            let history = window.filter(values.indices.contains).compactMap { values[$0] }
            guard history.count >= minimumBaselineValues, let center = median(history) else { return nil }
            guard let mad = median(history.map { abs($0 - center) }), mad > 0 else { return nil }
            return (value - center) / (EngineParameters.Baseline.madToSigma * mad)
        }
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
}
