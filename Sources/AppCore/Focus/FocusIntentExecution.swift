import FocusSession
import Foundation

/// 专注 intent 在主 app 进程里的唯一执行入口：组件按钮、Live Activity 与快捷指令共用一套（拿组合根、冷启动准备、调会话服务）。
///
/// 谁调这里：
/// - `ToggleFocusIntent`（组件按钮、Live Activity）→ `toggle`：**按按钮上显示的动作执行**，状态已变只刷新（`FocusToggle` 的决策表）；
///   reload 走不计预算的按钮路径（规格 10.6）。
/// - `StartReadingFocusIntent` / `StartExerciseFocusIntent` / `EndFocusIntent`（快捷指令、Siri、操作按钮）→ `start` / `end`：
///   按种类开始、结束；reload 计预算；回一句给 Siri 的话（`FocusIntentReply`）。
/// - `RateFocusIntent`（Live Activity 收尾状态）→ `rate`, only for the session the button names.
/// - `RateSegmentIntent`（Live Activity 走动段的五个按钮，阶段 6 裁定 R-P6-11）→ `rateSegment`：按（会话号, 刚结束读段的终点）经
///   `SegmentRatingTarget` 解析读段序号，交实验单元服务（`segmentRated`，首击为准）。
///
/// **冷启动准备**：intent 都是 `LiveActivityIntent`，系统在 app 进程执行，可能把 app 从后台冷启动（没有 UI 场景、没走触发 2）。
/// 会话开始写的场景快照要读日内桶、收尾的成本四量要读心率桶，都要来源缓存——所以开始、结束、切换之前先 `prepare`
///（生产是 `AppEnvironment.prepareForIntent`：补齐依赖 HealthKit 的一半，不申请权限、不结算）。自评只写事件与会话行，不准备。
public struct FocusIntentExecution<Focus: FocusSessionControlling>: Sendable {

    /// 自评的结果。
    public enum RateOutcome: Sendable, Equatable {
        case rated
        /// 不在 1…5（`SelfRating`）：丢弃。
        case invalidValue
        /// 没有可评的会话（保留期已过，或会话还没结束）；按钮上的那一场不是当前会话（保留期已过、已换场），or the button names
        /// no session (one from a build before `RateFocusIntent.sessionID`).
        case noSession
        /// 分段自评：读段终点对不上当前会话的任何读段（±1 s，`SegmentRatingTarget.readingEndTolerance`）——不猜，丢弃。
        case noSegment
    }

    private let focus: Focus
    private let prepare: @Sendable () async -> Void
    private let now: @Sendable () -> Date
    private let segmentRated: @Sendable (_ sessionID: UUID, _ readingIndex: Int, _ rating: SelfRating, _ at: Date) async -> Void

    /// `segmentRated`：写读段 k 的分段自评（生产是 `ExperimentUnitService.segmentRated(sessionID:readingIndex:rating:at:)`，首击为准）。
    /// 没有缺省值：漏传会让 Live Activity 的分段自评静默丢失，宁可编译不过。
    public init(
        focus: Focus,
        prepare: @escaping @Sendable () async -> Void,
        now: @escaping @Sendable () -> Date,
        segmentRated: @escaping @Sendable (_ sessionID: UUID, _ readingIndex: Int, _ rating: SelfRating, _ at: Date) async -> Void
    ) {
        self.focus = focus
        self.prepare = prepare
        self.now = now
        self.segmentRated = segmentRated
    }

    /// 组件按钮 / Live Activity 的开始或结束：按按下那一刻按钮上的字执行（`FocusToggle`）。
    public func toggle(buttonShowsEnd: Bool) async throws -> FocusToggle.Action {
        await prepare()
        return try await FocusToggle.perform(buttonShowsEnd: buttonShowsEnd, on: focus, now: now())
    }

    /// 快捷指令「开始读书 / 运动专注」：已在专注中不开第二场。
    public func start(_ kind: FocusKind) async throws -> FocusIntentReply {
        await prepare()
        do {
            _ = try await focus.start(kind: kind, rhythm: nil, route: .budgeted)
            return .started(kind)
        } catch AppCoreError.sessionAlreadyActive {
            return .alreadyActive
        }
    }

    /// 快捷指令「结束专注」：结束当前会话，回结束句。
    public func end() async throws -> FocusIntentReply {
        await prepare()
        guard let ended = try await focus.end(reason: .user, route: .budgeted) else { return .noSession }
        return .ended(session: ended.state, cost: ended.cost)
    }

    /// 一次点击自评（1…5）for the session on the button (`sessionID`). The service compares the session inside its queue, so a
    /// session that starts or ends meanwhile cannot take the rating; nil (the button names no session) is dropped without asking it.
    public func rate(_ value: Int, sessionID: UUID?) async throws -> RateOutcome {
        guard let rating = SelfRating(rawValue: value) else { return .invalidValue }
        guard let sessionID else { return .noSession }
        do {
            try await focus.rate(rating, sessionID: sessionID)
            return .rated
        } catch AppCoreError.noSession {
            return .noSession
        }
    }

    /// Live Activity 走动段的一键自评（1…5）：对象是按钮上那一场（`sessionID`）里终点为 `readingEnd` 的读段。
    /// 先查评分，再查会话是不是当前那一场，再按读段终点解析序号（`SegmentRatingTarget.readingIndex`，±1 s）；三者都对上才写，
    /// 写一次（首击为准由实验单元服务保证）。不做冷启动准备（只写实验单元，与 `rate` 同一取舍）。锁定时照样执行（R-P6-9）。
    public func rateSegment(sessionID: UUID, readingEnd: Date, rating value: Int) async throws -> RateOutcome {
        guard let rating = SelfRating(rawValue: value) else { return .invalidValue }
        guard let state = try await focus.currentSession(), state.id == sessionID else { return .noSession }
        guard let readingIndex = SegmentRatingTarget.readingIndex(in: state, readingEnd: readingEnd) else { return .noSegment }
        await segmentRated(sessionID, readingIndex, rating, now())
        return .rated
    }
}
