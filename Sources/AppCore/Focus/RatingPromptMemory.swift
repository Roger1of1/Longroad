import FocusSession
import Foundation

/// 「这一场的收尾弹层已被关掉（跳过自评）」的记忆（规格 10.5「自评」「收尾状态保留 15 分钟」）。
///
/// app 屏打开时，别处结束、还没自评的会话在 15 分钟保留期内补弹一次（`SessionEndSummary.pending`）。本人点了「跳过」
/// 或把弹层划掉，这一场就不该再弹——原先只记在进程内存里，杀掉 app 重开、保留期还没过就又弹一次。现在记进 App Group 的
/// UserDefaults（`AppCoreConstants.Settings.ratingPromptDismissalsKey`）：会话号 → 记到何时（关掉那一刻 + 保留期，
/// 不早于会话结束 + 保留期，因为关掉总在结束之后），过期的读时忽略、写时清掉，App Group 里不越积越多。
/// 存的东西解不开按没有记忆（最坏多弹一次）。
public struct RatingPromptMemory: Sendable {
    private let defaults: SharedDefaults
    private static let key = AppCoreConstants.Settings.ratingPromptDismissalsKey

    public init(defaults: SharedDefaults) {
        self.defaults = defaults
    }

    /// 记下这一场的弹层在 `at` 被关掉（跳过自评）。
    public func rememberDismissal(of sessionID: UUID, at: Date) {
        var entries = load().filter { $0.value > at }
        entries[sessionID.uuidString] = at.addingTimeInterval(FocusConstants.endStateRetention)
        save(entries)
    }

    /// `at` 时仍在记忆里的会话号。
    public func dismissedSessionIDs(at: Date) -> Set<UUID> {
        Set(load().filter { $0.value > at }.keys.compactMap(UUID.init(uuidString:)))
    }

    /// App Group 里存着的条数（含过期未清的；测试看清理用）。
    var storedCount: Int { load().count }

    // MARK: - 私有

    private func load() -> [String: Date] {
        guard let data = defaults.data(forKey: Self.key),
              let stored = try? JSONDecoder().decode([String: Double].self, from: data) else { return [:] }
        return stored.mapValues { Date(timeIntervalSince1970: $0) }
    }

    private func save(_ entries: [String: Date]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        // 字符串 → 秒数的字典编码不会失败；万一失败就不写，最坏多弹一次。
        guard let data = try? encoder.encode(entries.mapValues(\.timeIntervalSince1970)) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
