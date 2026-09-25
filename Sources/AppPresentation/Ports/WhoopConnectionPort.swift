import AppCore
import Foundation

/// WHOOP 连接（规格 11.3）：引导的连接步与设置的 WHOOP 页共用（阶段 6 第 7.1 节、裁定 R-P6-7）。
@MainActor
public protocol WhoopConnectionPort: AnyObject {
    var whoopState: WhoopConnectionState { get }
    /// 连接步骤的画法（`AppCoreConstants.Whoop.connectMethod`，DEBUG 可由启动参数覆盖）。
    var whoopConnectMethod: WhoopConnectMethod { get }
    func refreshWhoopState() async
    /// 存开发者凭据；secret 为空 = 公共客户端。Client ID 空白时抛错。
    func saveWhoopCredentials(clientID: String, clientSecret: String) async throws
    func connectWhoop() async throws
    func disconnectWhoop(mode: WhoopDisconnectMode) async throws
}
