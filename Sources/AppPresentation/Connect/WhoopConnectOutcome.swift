import Foundation

/// 一次 WHOOP 连接的结果（`WhoopConnectionModel`；阶段 6 Task 5）。模型只给语义枚举，视图把它 `switch` 成目录键（裁定 R-P6-2）。
public enum WhoopConnectOutcome: Sendable, Equatable {
    /// 授权完成、令牌已存。
    case connected
    /// 授权没有完成：本人取消，或回调里的 state 对不上（`WhoopError.needsReauthorization`）。
    case cancelled
    /// WHOOP 拒绝了令牌交换（`WhoopError.http`）：多半是 Client ID / Secret 或回调地址不对。
    case rejected(status: Int)
    /// 凭据没存上（Client ID 空白或钥匙串写失败）：没走到授权。
    case credentialsNotSaved
    /// 其余（网络、限流、解码……）。
    case failed
}
