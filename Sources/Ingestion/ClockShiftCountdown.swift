import Foundation
import VitalsCore

/// CLOCK_SHIFT 的倒计时（阶段 7 Task 15，裁定 R-P7-24）：与 `TravelCountdown` 同一写法，按引擎的行序逐行推进。
///
/// - 真实周期：本行的生效夜数 = max(上一行留下的剩余, 偏移差恰为 ±1 小时时的 3)；偏移差对着**最近的真实周期**算（跨过占位行也认得出）。
///   本行带 CLOCK_SHIFT ⇔ 生效夜数 > 0 且不带 TRAVEL（`ContextLabeler` 判）。此后剩余 = max(生效 − 1, 0)。
/// - 占位行：同样消耗一夜。
public struct ClockShiftCountdown: Sendable, Equatable {
    public private(set) var nightsRemaining = 0
    public private(set) var lastRealOffset: TimeInterval?

    public init() {}

    /// 推进一个真实周期行，返回本行的生效夜数（`LabelInputs.activeClockShiftNightsRemaining`）。
    public mutating func advanceRealRow(timezoneOffset: TimeInterval) -> Int {
        let shifted = lastRealOffset.map { ContextLabeler.isClockShift(offsetChangeSeconds: timezoneOffset - $0) } ?? false
        let active = max(nightsRemaining, shifted ? ContextLabeler.clockShiftNights : 0)
        nightsRemaining = max(active - 1, 0)
        lastRealOffset = timezoneOffset
        return active
    }

    /// 推进一个占位行。
    public mutating func advancePlaceholderRow() {
        nightsRemaining = max(nightsRemaining - 1, 0)
    }
}
