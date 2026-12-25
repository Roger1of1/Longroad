import FocusSession
import Foundation
import SceneEngine
import SceneRendering

/// 组件看到的进行中会话：种类、开始、兜底时刻与预排段表——按钮显示「开始」还是「结束」靠它（规格 10.5「组件按钮在会话中变为结束」），
/// 库里还没有场景快照时小人的姿态也靠它（`posture(at:)`）。
///
/// 来自 `ReadOnlyVitalsStore.activeFocusSession()`（`end == nil` 的最新一行）。会话行是按钮状态的真相，不看快照的姿态时刻表：
/// 会话开始时快照可能写不成（锁屏读不到 HealthKit、还没结算过），行却一定在——按快照判会让按钮停在「开始」，本人再也结束不了。
/// 过了兜底时刻而 app 还没醒来收尾的会话，组件在兜底时刻就把按钮换回「开始」（app 下次开会话前会先把它收尾）。
public struct SceneWidgetFocus: Sendable, Equatable {
    public let kind: FocusKind
    public let start: Date
    /// 预排段表（`FocusSessionCodec` 解会话行的 `segmentsPayload`）；解不开为空，姿态按种类。
    public let segments: [Segment]

    public init(kind: FocusKind, start: Date, segments: [Segment] = []) {
        self.kind = kind
        self.start = start
        self.segments = segments
    }

    /// 兜底时刻：读书 3 h、运动 4 h（`FocusKind.timeout`）。
    public var timeoutDate: Date {
        start.addingTimeInterval(kind.timeout)
    }

    /// `date` 时会话是否还在：开始之后、兜底之前（左闭右开）。
    public func isActive(at date: Date) -> Bool {
        date >= start && date < timeoutDate
    }

    /// `date` 时会话里的姿态：读段坐着读书、走动段走、运动跑（选段与 app 的 `FocusSessionMachine.phase` 同一规则）；
    /// 会话外站着看路。段表为空时读书按坐着读书、运动按跑。
    public func posture(at date: Date) -> Posture {
        guard isActive(at: date) else { return .standing }
        guard let index = FocusSessionMachine.plannedSegmentIndex(in: segments, at: date) else {
            return kind == .exercise ? SessionOverride.exercising.posture : SessionOverride.reading.posture
        }
        switch segments[index].kind {
        case .reading: return SessionOverride.reading.posture
        case .walking: return SessionOverride.walking.posture
        case .exercising: return SessionOverride.exercising.posture
        }
    }

    /// What the session has the person do at `date`, for the words over the picture (`SceneWidgetEntry.session`); nil: it does not run then.
    ///
    /// `timer` is the stretch the picture is in, with its end. Where the picture knows of none (it was made before the session began, or
    /// there is none yet) the words name the session and no end: the picture has no entry there that would take the end back.
    func session(at date: Date, timer: SceneFocusTimer?) -> WidgetFacts.Session? {
        guard isActive(at: date) else { return nil }
        guard let timer else { return kind == .exercise ? .exercising : .focusing(until: nil) }
        let end: Date = timer.interval.upperBound
        switch timer.kind {
        case .reading: return .focusing(until: end)
        case .walking: return .walking(until: end)
        }
    }

    /// `(from, 兜底)` 之间姿态会变的时刻：各段的起点（组件时间线在这些时刻放条目）。
    func postureChanges(after from: Date) -> [Date] {
        segments.map(\.start).filter { $0 > from && $0 < timeoutDate }
    }
}
