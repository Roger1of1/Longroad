import Foundation

/// 引擎随机性的种子（AR(1) 校准模拟，R-10-2）。首次启动生成一次、持久化到 App Group 的 UserDefaults，
/// 此后永不改变——`EngineService.seed` 是 `let`，`replay` 用它；换了种子，同一份观测重放出的校准阈值
/// 就不再逐位相同（承接清单第一节第 5 条）。
public enum EngineSeed {
    /// App Group UserDefaults 里的键。
    ///
    /// 值存**十进制字符串**而不是整数：`UserDefaults` 的整数走 `Int64`，`UInt64` 上半区的种子
    /// 会溢出成负数、读回时再转 `UInt64` 就变了。字符串往返对全域无损。
    public static let defaultsKey = "engine.seed"

    /// 已有则原样返回；没有（或存的内容解析不出 `UInt64`）则用 `generator()` 生成一次并写入。
    public static func loadOrCreate(defaults: UserDefaults, generator: () -> UInt64) -> UInt64 {
        if let stored = defaults.string(forKey: defaultsKey), let value = UInt64(stored) {
            return value
        }
        let created = generator()
        defaults.set(String(created), forKey: defaultsKey)
        return created
    }
}
