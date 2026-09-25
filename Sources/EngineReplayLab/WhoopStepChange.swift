import Foundation
import ModelEngine

/// WHOOP 睡眠 RHR 读数的阶跃（阶段 7 Task 2 的 `.whoopStep` 场景，计划「WHOOP 阶跃」，A5 用）：从 `startNight` 起 WHOOP 的
/// `resting_heart_rate` 读数 +6 bpm（传感器 / 固件的系统差），生理与 Apple 的日间 RHR 都不变。量跨源一致性检查能不能认出、
/// 认出前有多少红色会被当成真的推出去（X 表）。开始夜 300 ± 30（`ReplaySeed.Stream.whoopStep` 的第一个数）；
/// 回放放不下「开始 + 112 夜」就不注入。
public struct WhoopStepChange: Sendable, Equatable {
    public let startNight: Int
    public let bpm: Double

    public init(startNight: Int, bpm: Double) {
        self.startNight = startNight
        self.bpm = bpm
    }

    public static let nominalStartNight = 300
    public static let jitterNights = 30
    public static let stepBPM = 6.0
    static let tailNights = 112

    /// 第 `night` 夜 WHOOP 读数的附加量。
    public func offset(atNight night: Int) -> Double {
        night >= startNight ? bpm : 0
    }

    public static func change(for user: SyntheticUser) -> WhoopStepChange? {
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .whoopStep
        ))
        let start = nominalStartNight + g.integer(-jitterNights, jitterNights)
        guard start + tailNights < user.nights.count else { return nil }
        return WhoopStepChange(startNight: start, bpm: stepBPM)
    }
}
