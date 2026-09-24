import Foundation
import VitalsCore

/// 规格 5.2 TRAVEL 的倒计时：按引擎的行序逐行推进。`ContextLabelSequencer`（给真实周期打标签、喂引擎）与
/// `PlaceholderTravel`（实验周分析判占位行是否在旅行里，裁定 R4-C-4）共用这一份，两边同一口径、逐位相同。
///
/// - 真实周期：本行的生效旅行天数 = max(上一行留下的剩余, 新旅行天数)。新旅行天数 = `ContextLabeler.travelDurationDays`，
///   偏移差对着**最近的真实周期**算（跨过占位行到达也能识别）；还没有真实周期时按 0。本行带 TRAVEL ⇔ 生效天数 > 0
///  （`ContextLabeler` 另看 `previousCycle` 的偏移差，那只是同一件事在前一行是真实周期时的写法）。此后剩余 = max(生效 − 1, 0)。
/// - 占位行：没有观测也没有标签，但同样消耗一天：剩余 = max(剩余 − 1, 0)。这一行仍在倒计时里 ⇔ 推进前剩余 > 0——与真实周期
///   「生效天数 > 0」同一个判据（占位行不可能开始一次新旅行：它的时区沿用前一真实周期）。
public struct TravelCountdown: Sendable, Equatable {
    /// 上一行处理完之后还剩的旅行天数。
    public private(set) var daysRemaining: Double = 0
    /// 最近一个真实周期的时区偏移（秒）；还没有真实周期时为 nil。
    public private(set) var lastRealOffset: TimeInterval?

    public init() {}

    /// 推进一个真实周期行，返回本行的生效旅行天数（`LabelInputs.activeTravelDaysRemaining`）。
    public mutating func advanceRealRow(timezoneOffset: TimeInterval) -> Double {
        let offsetChange = lastRealOffset.map { timezoneOffset - $0 } ?? 0
        let active = max(daysRemaining, ContextLabeler.travelDurationDays(offsetChangeSeconds: offsetChange))
        daysRemaining = max(active - 1, 0)
        lastRealOffset = timezoneOffset
        return active
    }

    /// 推进一个占位行，返回这一行是否仍在旅行倒计时里（推进前剩余 > 0）。
    @discardableResult
    public mutating func advancePlaceholderRow() -> Bool {
        let active = daysRemaining > 0
        daysRemaining = max(daysRemaining - 1, 0)
        return active
    }
}
