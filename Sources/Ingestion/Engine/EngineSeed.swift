import Foundation

/// 引擎随机性的种子（AR(1) 校准模拟，R-10-2）。首次启动生成一次、持久化到 App Group 的 UserDefaults，
/// 本机此后不再生成——`EngineService.seed` 是 `let`，`replay` 用它；换了种子，同一份观测重放出的校准阈值
/// 就不再逐位相同（承接清单第一节第 5 条）。
///
/// 唯一的例外是**导入备份会换回原装机的种子**（AppCore 的 `AppStateBackup.restore`：种子随加密备份走，导入后重放出的快照与源设备逐字节相同）。
/// 导入前就在跑的旧引擎服务可能在导入之后才写回一份旧种子的快照，所以 `EngineService` 判断能否增量或续跑时比对
/// `snapshot.seed == seed`，不等就全量重放（`EngineReplayReason.seedChanged`，语义性重放，重写全部天的 engineRun）。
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
