import Foundation
import os

/// 急性红色通知的日预算（规格 7.4「急性红色 ≤1 条/日且豁免周预算」）：当地日内放行一条，其余拒绝；计数持久化。
/// 本任务只做闸门；文案与触发（急性层确认红）在阶段 4 开推送时接。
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

    /// 放行即计数。
    public func permitAcuteRed() -> Bool {
        let key = ReloadBudget.dayKey(for: now(), calendar: calendar)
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
