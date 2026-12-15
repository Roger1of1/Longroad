import Foundation
import os

/// 显式 reload 的预算（规格 10.6「刷新」、15「组件刷新」）。
///
/// | 原因 | 规则 |
/// |---|---|
/// | `postureOrPosition` | 距上次放行 ≥ 10 分钟 **且** 当日 < 24 次才放行 |
/// | `settlement` | 当日 < 3 次才放行（规格「结算 1–3 次/日」做成硬上限） |
/// | `checkIn` | After a check-in with an energy answer (LP4 Step C): fewer than 3 that local day (LP4-D16, a hard cap) |
/// | `sessionStart` / `sessionEnd` / `exerciseEnd` / `ageLine` | 总放行，只计数 |
/// | `foreground` | Always, counted; not in the daily total target |
///
/// **While the app is in the foreground** (30 October 2026, `docs/research/2026-10-30-update-latency.md`): WidgetKit does not count
/// reloads against the widget's budget while its containing app is in the foreground (Apple, "Keeping a widget up to date"). So
/// `SceneService` sends a settlement or a posture / position reload made then as `foreground`: it neither waits for the 10-minute
/// spacing nor spends the daily caps above, which stay for the background, where WidgetKit counts every reload. Posture and
/// position reloads are sent only when the picture changes (`WidgetReloadRecord`), in the foreground too.
///
/// 计数按**当地日**重置（注入的日历）；状态持久化在 App Group UserDefaults，进程重启不清零。
/// `Button(intent:)` 触发的 reload 不经这里：组件进程的 intent（点小人）根本不唤醒 app；在 app 进程执行的组件按钮 intent
///（开始 / 结束专注）走 `SceneService.reloadForWidgetButton`，不计数（`WidgetReloadRoute.widgetButton`）。
/// 事件 `sceneReload` 由 `SceneService` 在放行后落。
public actor ReloadBudget {
    public enum Reason: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
        case settlement
        case postureOrPosition
        case sessionStart
        case sessionEnd
        case exerciseEnd
        /// Nothing sends this one: the age line is shown by the widget's own flag (`AgeLineFlag`), with no reload from the app.
        /// The case stays because the day's stored counts are keyed by raw value.
        case ageLine
        /// A settlement or posture / position reload while the app is in the foreground (type doc).
        case foreground
        /// A check-in with an energy answer (LP4 Step C, SceneEngine 3.11.0): the figure's spirit follows it (LP4-D16).
        case checkIn
    }

    private let defaults: SharedDefaults
    private let now: @Sendable () -> Date
    /// Replaced when the device's time zone changes (`adopt(calendar:)`).
    private var calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "reload-budget")
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    public init(defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar) {
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
    }

    /// The device's time zone changed (29 October 2026, composition root): the day's counts follow the local day of `calendar`
    /// from now on.
    public func adopt(calendar: Calendar) {
        self.calendar = calendar
    }

    /// 是否放行这一次 reload；放行即计数并持久化，返回放行后的当日各原因计数（`sceneReload` 事件要带，省一次往返）；
    /// 拒绝返回 nil。
    public func permit(_ reason: Reason) -> [Reason: Int]? {
        let at = now()
        var state = currentState(at: at)
        switch reason {
        case .postureOrPosition:
            if let last = state.lastPostureReloadAt,
               at.timeIntervalSince(last) < AppCoreConstants.Reload.minimumIntervalForPostureOrPosition {
                logger.notice("姿态 reload 距上次不足 10 分钟，跳过")
                return nil
            }
            if state.counts[reason.rawValue, default: 0] >= AppCoreConstants.Reload.dailyPostureOrPositionCap {
                logger.notice("姿态 reload 当日已达 24 次，跳过")
                return nil
            }
            state.lastPostureReloadAt = at
        case .settlement:
            if state.counts[reason.rawValue, default: 0] >= AppCoreConstants.Reload.dailySettlementCap {
                logger.notice("结算 reload 当日已达 \(AppCoreConstants.Reload.dailySettlementCap) 次，跳过")
                return nil
            }
        case .checkIn:
            if state.counts[reason.rawValue, default: 0] >= AppCoreConstants.Reload.dailyCheckInCap {
                logger.notice("Check-in reload: \(AppCoreConstants.Reload.dailyCheckInCap) already today, skipped")
                return nil
            }
        case .sessionStart, .sessionEnd, .exerciseEnd, .ageLine, .foreground:
            break
        }
        state.counts[reason.rawValue, default: 0] += 1
        let total = state.counts.filter { $0.key != Reason.foreground.rawValue }.values.reduce(0, +)
        if total > AppCoreConstants.Reload.dailyTotalTarget {
            logger.notice("当日显式 reload 已 \(total) 次，超过合计目标 \(AppCoreConstants.Reload.dailyTotalTarget)")
        }
        save(state)
        return Self.counts(state)
    }

    /// 当日各原因已放行的次数（未放行过的原因不出现）。
    public func countsToday() -> [Reason: Int] {
        Self.counts(currentState(at: now()))
    }

    /// 当日合计。
    public func totalToday() -> Int {
        currentState(at: now()).counts.values.reduce(0, +)
    }

    // MARK: - 私有

    private static func counts(_ state: ReloadBudgetState) -> [Reason: Int] {
        var counts: [Reason: Int] = [:]
        for (key, value) in state.counts {
            if let reason = Reason(rawValue: key) { counts[reason] = value }
        }
        return counts
    }

    private func currentState(at: Date) -> ReloadBudgetState {
        let key = Self.dayKey(for: at, calendar: calendar)
        if let data = defaults.data(forKey: AppCoreConstants.Reload.defaultsKey),
           let stored = try? Self.decoder.decode(ReloadBudgetState.self, from: data),
           stored.dayKey == key {
            return stored
        }
        return ReloadBudgetState(dayKey: key)
    }

    private func save(_ state: ReloadBudgetState) {
        // 字段都是 JSON 原生标量，编码不会失败；万一失败就不写，保留上次的值。
        guard let data = try? Self.encoder.encode(state) else { return }
        defaults.set(data, forKey: AppCoreConstants.Reload.defaultsKey)
    }

    static func dayKey(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}
