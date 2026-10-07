import AppCore
import AppPresentation
import Foundation
import Observation
import VitalsCore

/// 假 WHOOP 连接端口：状态与连接方式可改；存凭据、连接、断开的结果可编排；收到的凭据记下（Secret 空串 = 公共客户端）。
@Observable @MainActor
final class FakeWhoopConnectionPort: WhoopConnectionPort {
    var whoopState: WhoopConnectionState
    var whoopConnectMethod: WhoopConnectMethod
    var nightSource: NightSource = .whoop
    var saveResult: Result<Void, any Error> = .success(())
    var connectResult: Result<Void, any Error> = .success(())
    var disconnectResult: Result<Void, any Error> = .success(())
    /// 连接成功后的状态（模拟令牌存上）。
    var stateAfterConnect: WhoopConnectionState = .connected
    private(set) var savedCredentials: [(clientID: String, clientSecret: String)] = []
    private(set) var calls: [String] = []

    init(state: WhoopConnectionState = .notConfigured, method: WhoopConnectMethod = .developerCredentials) {
        whoopState = state
        whoopConnectMethod = method
    }

    func refreshWhoopState() async {
        calls.append("refreshWhoopState")
    }

    func saveWhoopCredentials(clientID: String, clientSecret: String) async throws {
        calls.append("saveWhoopCredentials")
        savedCredentials.append((clientID, clientSecret))
        try saveResult.get()
        if whoopState == .notConfigured { whoopState = .credentialsSaved }
    }

    func connectWhoop() async throws {
        calls.append("connectWhoop")
        try connectResult.get()
        whoopState = stateAfterConnect
    }

    func disconnectWhoop(mode: WhoopDisconnectMode) async throws {
        calls.append("disconnectWhoop(\(mode.rawValue))")
        if holdsDisconnect {
            await withCheckedContinuation { heldDisconnects.append($0) }
        }
        try disconnectResult.get()
        whoopState = .notConfigured
    }

    // MARK: - 断开挂起（阶段 6 Task 6：「进行中重复点不再调用」）

    /// 为真时 `disconnectWhoop` 记下调用后挂起，直到 `releaseDisconnect()`；缺省假（不挂起，行为同前）。
    var holdsDisconnect = false
    @ObservationIgnored private var heldDisconnects: [CheckedContinuation<Void, Never>] = []

    /// 放行挂起的断开。
    func releaseDisconnect() {
        let held = heldDisconnects
        heldDisconnects = []
        for continuation in held {
            continuation.resume()
        }
    }
}
