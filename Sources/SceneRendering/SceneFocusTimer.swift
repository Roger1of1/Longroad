import Foundation
import SceneEngine

/// 专注会话里此刻所在段的计时区间（规格 10.5「读书专注 = 岩台加走动」、10.6「组件里唯一能秒级连续动的是系统计时进度」）。
///
/// - `interval` 直接交给 `ProgressView(timerInterval:countsDown:)`：系统按时钟推进，不需要 app 醒来、不需要 reload。
/// - 读段 `countsDown = true`（倒计时：剩余的读书时间在缩短）；走动段 `false`（走过的路在变长）。
/// - 走动段另带 `travel`：小人沿坡线从 `from` 走到 `to`。组件里小人不动（条目切换时才跳），app 里连续移动。
/// - 运动会话不给计时：规格 10.5「小人换戴头巾骨架，位置不连续动」。
public struct SceneFocusTimer: Sendable, Equatable {

    public enum Kind: String, Sendable, Equatable, CaseIterable {
        case reading
        case walking
    }

    public let kind: Kind
    /// 本段的完整区间 `[段起点, 段终点]`。
    public let interval: ClosedRange<Date>
    /// 走动段的位移；读段为 nil。
    public let travel: Travel?

    public init(kind: Kind, interval: ClosedRange<Date>, travel: Travel?) {
        self.kind = kind
        self.interval = interval
        self.travel = travel
    }

    /// 交给 `ProgressView(timerInterval:countsDown:)` 的方向。
    public var countsDown: Bool { kind == .reading }

    /// 从快照的会话姿态时刻表里取 `date` 所在段（左闭右开）。读段 → 倒计时；走动段 → 计时 + 位移；其余（运动段、不在会话里）→ nil。
    ///
    /// 位移与 `SceneTimelineBuilder.parameters(at:snapshot:)` 逐点一致：时间线从 `max(段起点, 快照生成时刻)` 起才累积 Δu
    /// （会话中途写的快照里 base.u 已含之前走过的量），所以 `travel.interval` 从这一刻开始，`from` / `to` 取时间线在两端的位置。
    /// 小人线稿时时间线不累积 Δu，这里 `from == to`，小人原地不动。
    public static func current(in snapshot: SceneSnapshot, at date: Date) -> SceneFocusTimer? {
        let intervals = snapshot.postureTimeline.sorted { $0.start < $1.start }
        guard let segment = intervals.first(where: { $0.start <= date && date < $0.end }) else { return nil }
        let range = segment.start...segment.end
        switch segment.posture {
        case .reading:
            return SceneFocusTimer(kind: .reading, interval: range, travel: nil)
        case .walking:
            let travelStart = max(segment.start, snapshot.generatedAt)
            guard travelStart < segment.end else {
                return SceneFocusTimer(kind: .walking, interval: range, travel: nil)
            }
            let travel = Travel(
                interval: travelStart...segment.end,
                from: SceneTimelineBuilder.parameters(at: travelStart, snapshot: snapshot).position,
                to: SceneTimelineBuilder.parameters(at: segment.end, snapshot: snapshot).position
            )
            return SceneFocusTimer(kind: .walking, interval: range, travel: travel)
        case .running, .standing, .resting:
            return nil
        }
    }
}
