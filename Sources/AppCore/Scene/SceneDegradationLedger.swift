import Foundation

/// 场景路径 `degraded` 事件的当地日去重账本（App Group UserDefaults，JSON：键 → 最近一次落行的当地日键）。
///
/// 场景服务写的 `degraded`（HealthKit 读不到、HR_base 不可得、reload 超预算）是诊断事件，条件持续时每次刷新都成立；逐次落行
/// 会让 `degraded` 表每天多几十行，而读重授权标志的 `latestDegradationReason` 要按 kind 整表倒序解码。同一个键每个当地日
/// 只落第一行，其余只记日志。持久化而不是放内存：后台任务每次冷启动都是新进程。解不开（旧布局）按空账本处理。
struct SceneDegradationLedger: Sendable {
    private let defaults: SharedDefaults
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
    private static let decoder = JSONDecoder()

    init(defaults: SharedDefaults) {
        self.defaults = defaults
    }

    /// `key` 在 `dayKey` 这个当地日是否已落过行。
    func isRecorded(_ key: String, dayKey: String) -> Bool {
        load()[key] == dayKey
    }

    /// 记下 `key` 在 `dayKey` 已落行（落行成功之后调）。
    func markRecorded(_ key: String, dayKey: String) {
        var ledger = load()
        ledger[key] = dayKey
        guard let data = try? Self.encoder.encode(ledger) else { return }
        defaults.set(data, forKey: AppCoreConstants.Events.degradationLedgerDefaultsKey)
    }

    private func load() -> [String: String] {
        guard let data = defaults.data(forKey: AppCoreConstants.Events.degradationLedgerDefaultsKey),
              let ledger = try? Self.decoder.decode([String: String].self, from: data) else {
            return [:]
        }
        return ledger
    }
}
