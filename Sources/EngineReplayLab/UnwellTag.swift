import Foundation

/// 一次「身体不适」标签（阶段 7 Task 2 的真值，T15 / T21 用）：用户从第 `firstNight` 夜标到第 `lastNight` 夜。
/// `followsInfection`：跟着一次感染簇标的（急性注入里）；否则是空跑里「只是觉得不舒服」、没有任何生理效应的标签。
public struct UnwellTag: Sendable, Equatable {
    public let firstNight: Int
    public let lastNight: Int
    public let followsInfection: Bool

    public init(firstNight: Int, lastNight: Int, followsInfection: Bool) {
        self.firstNight = firstNight
        self.lastNight = lastNight
        self.followsInfection = followsInfection
    }

    public var nights: ClosedRange<Int> { firstNight...lastNight }
}
