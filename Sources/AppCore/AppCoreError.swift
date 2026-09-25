import Foundation

/// 服务层自己的失败原因；引擎、存储、HealthKit 的错误原样透传。
public enum AppCoreError: Error, Sendable, Equatable {
    /// 库里还没有任何结算，场景无从合成（首次运行、WHOOP 未连接）。
    case noSettlement
    /// 已有会话进行中，不能再开一场。
    case sessionAlreadyActive
    /// 没有会话可结束 / 自评。
    case noSession
    /// 结算记录里的阶梯 JSON 解不开。
    case ladderUndecodable
    /// 设备锁定，受保护数据（HealthKit）读不到：场景刷新静默跳过——不写快照、不 reload、不落 `degraded`
    ///（规格 11.5、第 12 节故障表「设备锁定时后台唤醒 → 静默退出」）。解锁后由触发 3 补一次。
    case healthDataLocked
    /// 数据删除在这次场景写入读库之后开始过、或正在做（写入栅栏，`ErasureWriteFence`，R-P5-B16）：快照没写、不 reload——
    /// 删除之后的第一次刷新按删过的库重来。
    case erasureFenced
}
