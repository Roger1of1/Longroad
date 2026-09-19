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
}
