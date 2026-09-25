import Foundation

/// 一个比例 x / n（阶段 7 Task 8 的有效性门：按臂的完成率与应答率）。
public struct Proportion: Sendable, Equatable, Codable {
    /// 成功数 x（完成 / 应答）。
    public let successes: Int
    /// 试次 n（开始的读段 / 被提示的单元）。
    public let trials: Int

    /// `0 ≤ successes ≤ trials`（违反是调用方编程错误）。
    public init(successes: Int, trials: Int) {
        precondition(successes >= 0 && successes <= trials, "比例的成功数必须在 [0, 试次]")
        self.successes = successes
        self.trials = trials
    }

    /// x / n；没有试次为 nil。
    public var rate: Double? {
        trials > 0 ? Double(successes) / Double(trials) : nil
    }
}
