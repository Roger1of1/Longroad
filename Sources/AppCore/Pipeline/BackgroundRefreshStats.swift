import Foundation
import Ingestion

/// 后台刷新（BGAppRefreshTask）的运维计数（阶段 5 C 线，诊断包）：`BackgroundRefreshRunner.run()` 开头记一次「开始」、结束记成败。
/// 开始了却没记成败的 = 被系统到期取消或进程被回收（`unfinished`）——不必在 app target 的到期回调里另记。
///
/// 存 App Group UserDefaults（`AppCoreConstants.Diagnostics.backgroundRefreshStatsKey`，JSON）；只有计数与最近一次的当地日，不进加密备份。
public struct BackgroundRefreshStats: Sendable, Equatable, Codable {
    public var runs = 0
    public var succeeded = 0
    public var failed = 0
    /// 最近一次开始的当地日（`yyyy-MM-dd`）。
    public var lastRunDay: String?

    public init() {}

    /// 开始了、没记成败的次数（到期取消、进程被回收）。
    public var unfinished: Int { max(0, runs - succeeded - failed) }

    /// 读；没有或解不开为初值。
    public static func load(from defaults: SharedDefaults) -> BackgroundRefreshStats {
        guard let data = defaults.data(forKey: AppCoreConstants.Diagnostics.backgroundRefreshStatsKey),
              let stats = try? JSONDecoder().decode(BackgroundRefreshStats.self, from: data) else { return BackgroundRefreshStats() }
        return stats
    }

    /// 记一次开始。
    public static func recordStart(in defaults: SharedDefaults, at date: Date, calendar: Calendar) {
        update(defaults) {
            $0.runs += 1
            $0.lastRunDay = WhoopRequestBudget.dayKey(for: date, calendar: calendar)
        }
    }

    /// 记一次结束（`success` 是交给 `setTaskCompleted` 的值）。
    public static func recordFinish(in defaults: SharedDefaults, success: Bool) {
        update(defaults) { stats in
            if success { stats.succeeded += 1 } else { stats.failed += 1 }
        }
    }

    private static func update(_ defaults: SharedDefaults, _ body: (inout BackgroundRefreshStats) -> Void) {
        var stats = load(from: defaults)
        body(&stats)
        // 字段都是整数与字符串，编码不会失败；万一失败就不写（诊断计数，不值得打断后台刷新）。
        guard let data = try? JSONEncoder().encode(stats) else { return }
        defaults.set(data, forKey: AppCoreConstants.Diagnostics.backgroundRefreshStatsKey)
    }
}
