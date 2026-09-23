import FocusSession
import Foundation

/// 专注 intent 在主 app 进程里的唯一执行入口（阶段 3 收尾：原先 app 里有两个执行器——组件按钮与 Live Activity 的
/// `FocusIntentHandler`、三条快捷指令的 `FocusIntentRunner`——拿组合根、调会话服务是同一套，只是后者漏了冷启动准备）。
///
/// 谁调这里：
/// - `ToggleFocusIntent`（组件按钮、Live Activity）→ `toggle`：**按按钮上显示的动作执行**，状态已变只刷新（`FocusToggle` 的决策表）；
///   reload 走不计预算的按钮路径（规格 10.6）。
/// - `StartReadingFocusIntent` / `StartExerciseFocusIntent` / `EndFocusIntent`（快捷指令、Siri、操作按钮）→ `start` / `end`：
///   按种类开始、结束；reload 计预算；回一句给 Siri 的话（`FocusIntentReply`）。
/// - `RateFocusIntent`（Live Activity 收尾状态、app 内弹层）→ `rate`。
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
        /// 没有可评的会话（保留期已过，或会话还没结束）。
        case noSession
    }

    private let focus: Focus
    private let prepare: @Sendable () async -> Void
    private let now: @Sendable () -> Date

    public init(focus: Focus, prepare: @escaping @Sendable () async -> Void, now: @escaping @Sendable () -> Date) {
        self.focus = focus
        self.prepare = prepare
        self.now = now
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

    /// 快捷指令「结束专注」：结束当前会话，回成本句。
    public func end() async throws -> FocusIntentReply {
        await prepare()
        guard let ended = try await focus.end(reason: .user, route: .budgeted) else { return .noSession }
        return .ended(sentence: FocusCostCalculator.sentence(ended.cost))
    }

    /// 一次点击自评（1…5）。
    public func rate(_ value: Int) async throws -> RateOutcome {
        guard let rating = SelfRating(rawValue: value) else { return .invalidValue }
        do {
            try await focus.rate(rating)
            return .rated
        } catch AppCoreError.noSession {
            return .noSession
        }
    }
}
