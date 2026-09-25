import Foundation

/// 一个月经周期（或激素避孕的一次撤退性出血间隔）：第 start 夜是经期第一天，长 length 天。
///
/// - `follicularDays`：卵泡期长度（天），排卵夜 = start + follicularDays，黄体效应从这一夜起到下次开始前止（阶段 7 Task 1，Bull 2019）。
///   nil = 阶段 6 人群的旧口径：排卵固定在经期前 14 天（`length − 14`）。
/// - `isOvulatory`：有排卵才有黄体生理。无排卵周期（Bull 2019 约 5%；激素宫内节育器约一半）与激素避孕的撤退性出血间隔为 false。
/// - `logDelayDays`：有经期记录的用户在经期开始后第几天登记（0 = 当天）；nil = 没登记（漏登，或用户根本不记）。
///   阶段 6 人群不看它（全知锚点）。
public struct MenstrualCycle: Sendable, Equatable {
    public let start: Int
    public let length: Int
    public let follicularDays: Int?
    public let isOvulatory: Bool
    public let logDelayDays: Int?

    public init(start: Int, length: Int, follicularDays: Int? = nil, isOvulatory: Bool = true, logDelayDays: Int? = 0) {
        self.start = start
        self.length = length
        self.follicularDays = follicularDays
        self.isOvulatory = isOvulatory
        self.logDelayDays = logDelayDays
    }

    /// 排卵夜相对经期首夜的天数（黄体效应的第一夜）。旧口径 = `length − 14`。
    public var ovulationDay: Int { follicularDays ?? (length - 14) }

    /// 黄体期长度（天）：有排卵时 = length − 排卵日；无排卵为 0。
    public var lutealDays: Int { isOvulatory ? length - ovulationDay : 0 }

    /// 下一次经期首夜。
    public var nextStart: Int { start + length }

    /// 第 `night` 夜在这个周期里（start ≤ night < 下次开始）。
    public func contains(night: Int) -> Bool {
        night >= start && night < nextStart
    }
}
