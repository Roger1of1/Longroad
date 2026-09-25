import Foundation
import VitalsCore

/// 急性层「激活」过的夜（阶段 7 Task 10，裁定 R-P7-12）：Qn 干净窗不收黄夜、也不收未被 R3 撤销的红事件期（红夜及其后 6 夜）。
/// 黄与红是引擎的输出、不在 `rows` 里，所以记进快照（`EngineSnapshot.acuteActivity`，只在 `AcuteTuning` 用 Qn 刻度时写），
/// 全量重放、逐日推进、检查点续跑逐位相同。是历史事实：两种重置与硬件更换都不清它（与 `relabels` 同）。
///
/// 当天第 4 步置黄、第 5 步报红之后才记，所以当天的滞后基线（窗止于 t−7）看不到它；「撤销」在读的时候按当时的改标判
///（红夜被改标 TRANSIENT_IMMUNE = R3 撤销了它所在的簇）。
public struct AcuteActivityRecord: Sendable, Equatable, Codable {
    /// 置黄（R2 候选）的行下标，升序。
    public var yellowDays: [Int]
    /// 确认层报红的行下标，升序。
    public var redDays: [Int]

    public init(yellowDays: [Int] = [], redDays: [Int] = []) {
        self.yellowDays = yellowDays
        self.redDays = redDays
    }

    /// 记一天。
    mutating func record(day: Int, isYellow: Bool, isRed: Bool) {
        if isYellow { yellowDays.append(day) }
        if isRed { redDays.append(day) }
    }

    /// 急性激活的行下标：全部黄夜，加上每个未撤销红夜 r 的 r…r + 6。
    public func activeDays(relabels: [Int: ContextLabel]) -> Set<Int> {
        var days = Set(yellowDays)
        let span = EngineParameters.AcuteScale.redActivityNights
        for red in redDays where relabels[red] != .transientImmune {
            for day in red..<(red + span) {
                days.insert(day)
            }
        }
        return days
    }
}
