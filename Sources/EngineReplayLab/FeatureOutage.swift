import Foundation
import ModelEngine

/// 一个用户一种回放（生产引擎）里各特征 DLM 没有输出的天数：R-2-2 拒掉一步（非有限或水平方差为负）、状态回退到步前的日子。
/// 第 11.3 节「DLM 数值失效」的判定口径——某特征至少一天没有输出就算该用户该特征失效（`FreezeCapTally.isRHRIntact` 对睡眠 RHR
/// 是同一判据）。可跨用户相加：`users` 记失效用户数。控制者裁定 R4-5-2（`.regressionOnly` 改为限制增益的全矩阵 Joseph 形式）
/// 之前 2.7.0 的空跑里睡眠 RHR 有 35 / 120 人失效；这张计数表是修法在全人群上的验收口径。
public struct FeatureOutage: Sendable, Equatable {
    /// 引擎推进的天数（行数，含占位行）。
    public var engineDays = 0
    /// 各特征没有输出的天数（只收 > 0 的键）。
    public var daysWithoutOutput: [FeatureKey: Int] = [:]
    /// 各特征至少一天没有输出的用户数（单个用户为 0 或 1）。
    public var users: [FeatureKey: Int] = [:]

    public init() {}

    /// 一条回放轨迹的计数。
    public init(trace: UserRunTrace) {
        engineDays = trace.days.count
        for day in trace.days {
            for key in day.featuresWithoutOutput {
                daysWithoutOutput[key, default: 0] += 1
            }
        }
        for key in daysWithoutOutput.keys {
            users[key] = 1
        }
    }

    /// 某特征的失效用户数。
    public func failedUsers(_ key: FeatureKey) -> Int {
        users[key] ?? 0
    }

    /// 某特征没有输出的天数占引擎天数的比例；没有天数为 nil。
    public func outageFraction(_ key: FeatureKey) -> Double? {
        engineDays > 0 ? Double(daysWithoutOutput[key] ?? 0) / Double(engineDays) : nil
    }

    public static func + (lhs: FeatureOutage, rhs: FeatureOutage) -> FeatureOutage {
        var sum = lhs
        sum.engineDays += rhs.engineDays
        sum.daysWithoutOutput.merge(rhs.daysWithoutOutput, uniquingKeysWith: +)
        sum.users.merge(rhs.users, uniquingKeysWith: +)
        return sum
    }
}
