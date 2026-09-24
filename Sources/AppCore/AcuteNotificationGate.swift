import Foundation
import os

/// 急性红色通知的日预算（规格 7.4「急性红色 ≤1 条/日且豁免周预算」）：当地日内放行一条，其余拒绝；计数持久化。
/// 阶段 4 Task 12：`NotificationCoordinator` 在 `AcutePushPolicy` 决定推送之后按**送达日**过这道闸（22:00 之后的决定顺延到次日 07:00，
/// 计入次日）。送达日随决定时刻单调不减，所以只记一天的计数就够。
public actor AcuteNotificationGate {
    private struct State: Codable {
        var dayKey: String
        var count: Int
    }

    private let defaults: SharedDefaults
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "notification-gate")
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    public init(defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar) {
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
    }

    /// 放行即计数（按此刻的当地日）。
    public func permitAcuteRed() -> Bool {
        permitAcuteRed(on: now())
    }

    /// 放行即计数，按 `day` 所在的当地日（送达时刻）。
    public func permitAcuteRed(on day: Date) -> Bool {
        let key = ReloadBudget.dayKey(for: day, calendar: calendar)
        var state = load(dayKey: key)
        guard state.count < AppCoreConstants.Notification.dailyAcuteRedCap else {
            logger.notice("急性红色通知当日已达上限，跳过")
            return false
        }
        state.count += 1
        save(state)
        return true
    }

    /// 当日已放行的条数。
    public func countToday() -> Int {
        load(dayKey: ReloadBudget.dayKey(for: now(), calendar: calendar)).count
    }

    private func load(dayKey: String) -> State {
        if let data = defaults.data(forKey: AppCoreConstants.Notification.acuteBudgetDefaultsKey),
           let stored = try? Self.decoder.decode(State.self, from: data),
           stored.dayKey == dayKey {
            return stored
        }
        return State(dayKey: dayKey, count: 0)
    }

    private func save(_ state: State) {
        guard let data = try? Self.encoder.encode(state) else { return }
        defaults.set(data, forKey: AppCoreConstants.Notification.acuteBudgetDefaultsKey)
    }
}
