import Foundation
import SceneEngine
import SwiftUI

/// app 满屏取语义参数的时刻表（阶段 6 裁定 R-P6-6，美术接缝）：屏幕只在这些时刻重取 `SceneParameters`——
/// 快照的全部转换时刻（`SceneTimelineBuilder.entries`：天气转换、会话读 / 走交替、20:00 晚间条目、年龄行收回）∪ 每分钟一次
///（`SceneRenderingConstants.Animation.parameterRefreshInterval`，从时刻表开始的那一刻起算）。
///
///     TimelineView(SceneSchedule(snapshot: snapshot)) { context in
///         SceneView(parameters: model.parameters(at: context.date), context: .appScreen(focusTimer: timer))
///     }
///
/// 肢体动画与走动段的连续位移不在这里：`context.animatesLimbs` 为真时由渲染器自己驱动（占位渲染器用 `TimelineView(.animation)` +
/// `LimbClock`；以后的渲染器自带时钟）。屏幕不再逐帧重算参数，换渲染器屏幕一行不改。
///
/// 没有快照（还没结算过、锁定时不画上次的场景）只有每分钟一次。
public struct SceneSchedule: TimelineSchedule, Sendable {
    private let snapshot: SceneSnapshot?

    public init(snapshot: SceneSnapshot?) {
        self.snapshot = snapshot
    }

    /// 从 `startDate` 起：先是 `startDate` 本身，之后按时间顺序合并快照的转换时刻与每分钟的时刻（同一时刻只给一次）；无尽序列。
    public func entries(from startDate: Date, mode: TimelineScheduleMode) -> Entries {
        Entries(
            start: startDate,
            transitions: Self.transitions(of: snapshot, after: startDate),
            interval: SceneRenderingConstants.Animation.parameterRefreshInterval
        )
    }

    /// 快照在 `start` 之后（不含）的全部转换时刻，升序：与组件的时间线条目同一组时刻（相邻两条画面相同的已被去掉）。
    static func transitions(of snapshot: SceneSnapshot?, after start: Date) -> [Date] {
        guard let snapshot else { return [] }
        return SceneTimelineBuilder.entries(snapshot: snapshot, from: start, until: .distantFuture)
            .map { $0.date }
            .filter { $0 > start }
    }
}
