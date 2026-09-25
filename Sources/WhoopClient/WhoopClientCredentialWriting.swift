import Foundation

/// 存开发者凭据（设置页 / 引导粘贴一次的 client ID 与 secret）。与 `WhoopCredentialStore`（令牌的读写与断开）分开：组合根的凭据参数
/// 是两者之和，DEBUG 的 UI 测试组合注入内存实现（阶段 6 Task 3，裁定 R-P6-17），生产是 `KeychainCredentialStore`。
public protocol WhoopClientCredentialWriting: Sendable {
    /// secret 为 nil 或空 = 公共客户端（删掉已存的 secret）。
    func storeClientCredentials(id: String, secret: String?) throws
}
