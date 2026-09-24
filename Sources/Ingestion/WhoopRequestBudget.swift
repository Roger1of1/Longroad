import Foundation

/// 当地日内的 WHOOP 请求计数（规格 11.3：每日请求预算 ≤12 次——cycle / recovery / sleep / workout 各 1 + PENDING 重试 ≤4×2）。
///
/// 主路径（`recentCycles` / `sleeps` / `recovery`）每次调用都计数但**不受阻**——结算是本 app 的主功能，预算用尽只阻止追赶与锻炼：
/// `SettlementCoordinator` 在分页追赶与补拉 recovery 之前看 `remainingRequests` / `remainingRecoveryRefetches`，拉 WHOOP 锻炼
///（阶段 4 收口，每次触发 1 次，排在追赶之后）之前看 `remainingRequests > 0`。所以每次触发的请求是 3 次主路径 + 至多 1 次锻炼
/// + 追赶与补拉；锻炼只用余量，当日计数不会因它超过 12（超过 12 的只可能是不受阻的主路径）。
/// 按当地日重置（`rollOver(to:calendar:)`），持久化交给 `WhoopRequestBudgetStoring`（生产是 App Group 的 UserDefaults）。
/// 首次启动回填（`BackfillService`）有自己的一次性额度（`BackfillPlanner.requestAllotment`，20 页），不计入这里、也不受这里约束。
public struct WhoopRequestBudget: Sendable, Equatable, Codable {
    /// 规格 11.3：每日 ≤12 次。
    public static let dailyLimit = 12
    /// 追赶补拉 recovery 在其中的份额（`CatchUpPlanner.maxRecoveryRefetchesPerDay`）。
    public static var recoveryRefetchLimit: Int { CatchUpPlanner.maxRecoveryRefetchesPerDay }

    /// 计数所属的当地日，`yyyy-MM-dd`（按 `dayKey(for:calendar:)` 生成）。
    public var dayKey: String
    /// 当日已发出的全部 WHOOP 请求数（含补拉）。
    public var requests: Int
    /// 当日已用掉的 recovery 补拉次数。
    public var recoveryRefetches: Int

    public init(dayKey: String, requests: Int = 0, recoveryRefetches: Int = 0) {
        self.dayKey = dayKey
        self.requests = requests
        self.recoveryRefetches = recoveryRefetches
    }

    /// 某时刻所在当地日的空计数。
    public init(on date: Date, calendar: Calendar) {
        self.init(dayKey: Self.dayKey(for: date, calendar: calendar))
    }

    /// 当地日键：`calendar` 时区下的 `yyyy-MM-dd`。不用 `DateFormatter`（不是 Sendable，且受 locale 影响）。
    public static func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return padded(components.year ?? 0, width: 4) + "-"
            + padded(components.month ?? 0, width: 2) + "-"
            + padded(components.day ?? 0, width: 2)
    }

    private static func padded(_ value: Int, width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    public var remainingRequests: Int { max(0, Self.dailyLimit - requests) }
    public var remainingRecoveryRefetches: Int { min(remainingRequests, max(0, Self.recoveryRefetchLimit - recoveryRefetches)) }

    /// 进入新的当地日就清零；同一日不动。
    public mutating func rollOver(to date: Date, calendar: Calendar) {
        let key = Self.dayKey(for: date, calendar: calendar)
        guard key != dayKey else { return }
        self = WhoopRequestBudget(dayKey: key)
    }

    /// 记一次普通请求。
    public mutating func recordRequest() {
        requests += 1
    }

    /// 记一次 recovery 补拉：同时计入总数与补拉份额。
    public mutating func recordRecoveryRefetch() {
        requests += 1
        recoveryRefetches += 1
    }
}
