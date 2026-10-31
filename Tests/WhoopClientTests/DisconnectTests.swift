import Foundation
import Security
import Testing
@testable import WhoopClient

/// 内存里的三项凭据，模拟 Keychain：`removeAll()` 三项全删，`clientID()` 没有时抛 `missingCredentials`（与真实实现同一约定）。
private final class MemoryKeychain: WhoopCredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var id: String?
    private var secret: String?
    private var stored: WhoopTokens?
    private var removals = 0

    init(id: String?, secret: String? = "shh", tokens: WhoopTokens?) {
        self.id = id
        self.secret = secret
        self.stored = tokens
    }

    var isEmpty: Bool { lock.withLock { id == nil && secret == nil && stored == nil } }
    var removeAllCount: Int { lock.withLock { removals } }

    func clientID() throws -> String {
        guard let id = lock.withLock({ id }) else { throw WhoopError.missingCredentials }
        return id
    }
    func clientSecret() throws -> String? { lock.withLock { secret } }
    func tokens() throws -> WhoopTokens? { lock.withLock { stored } }
    func save(_ tokens: WhoopTokens) throws { lock.withLock { stored = tokens } }
    func clearTokens() throws { lock.withLock { stored = nil } }
    /// 设置页重新填凭据（`KeychainCredentialStore.storeClientCredentials` 的替身）。
    func storeClient(id: String, secret: String?) {
        lock.withLock {
            self.id = id
            self.secret = secret
        }
    }
    func removeAll() throws {
        lock.withLock {
            id = nil
            secret = nil
            stored = nil
            removals += 1
        }
    }
}

/// 请求停在闸门前，直到测试放行：用来让 `disconnect()` 插进一次在飞的令牌请求。
private actor GatedTransport: TokenTransport {
    private(set) var callCount = 0
    private var gate: CheckedContinuation<Void, Never>?
    private var arrivals: [CheckedContinuation<Void, Never>] = []
    private let payload: Data
    private let status: Int

    init(payload: Data, status: Int = 200) {
        self.payload = payload
        self.status = status
    }

    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        callCount += 1
        for waiter in arrivals { waiter.resume() }
        arrivals.removeAll()
        await withCheckedContinuation { gate = $0 }
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw WhoopError.http(status: status)
        }
        return (payload, response)
    }

    /// 等到第一个请求到达闸门。
    func waitForArrival() async {
        if callCount > 0 { return }
        await withCheckedContinuation { arrivals.append($0) }
    }

    func release() {
        gate?.resume()
        gate = nil
    }
}

private func tokens(access: String, expiresAt: Date) -> WhoopTokens {
    WhoopTokens(accessToken: access, refreshToken: "r-\(access)", expiresAt: expiresAt)
}

private func tokenPayload(access: String) -> Data {
    Data(#"{"access_token":"\#(access)","refresh_token":"r2","expires_in":3600,"token_type":"bearer"}"#.utf8)
}

@Suite("断开 WHOOP（隐私政策：断开即删除手机上的 WHOOP 凭据）")
struct DisconnectTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test("断开删掉令牌与 client ID / secret，清掉进程内副本与「需要重新授权」；之后取令牌是「未连接」，不打网络")
    func disconnectRemovesEverything() async throws {
        let keychain = MemoryKeychain(id: "client-1", tokens: tokens(access: "good", expiresAt: now.addingTimeInterval(3_600)))
        let transport = GatedTransport(payload: Data(), status: 400)
        let session = WhoopSession(credentials: keychain, transport: transport, now: { [now] in now })
        #expect(try await session.validAccessToken() == "good")
        // A data endpoint rejected the token and the refresh is rejected too: "needs reauthorization".
        let rejected = Task { try await session.refreshedAccessToken(rejecting: "good") }
        await transport.waitForArrival()
        await transport.release()
        await #expect(throws: WhoopError.needsReauthorization) { _ = try await rejected.value }
        #expect(await session.needsReauthorization)

        try await session.disconnect()

        #expect(keychain.isEmpty)
        #expect(keychain.removeAllCount == 1)
        #expect(await session.needsReauthorization == false)
        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }
        // 「未连接」不置「需要重新授权」：编排器据此不落标志行，组件字幕不误报。
        #expect(await session.needsReauthorization == false)
        // Only the rejected refresh above went out; nothing after the disconnect.
        #expect(await transport.callCount == 1)
    }

    @Test("进程内副本随断开清掉：Keychain 之外还缓存着的令牌不能在断开后继续被用")
    func cachedTokensDoNotSurviveDisconnect() async throws {
        let keychain = MemoryKeychain(id: "client-1", tokens: tokens(access: "cached", expiresAt: now.addingTimeInterval(3_600)))
        let session = WhoopSession(credentials: keychain, transport: GatedTransport(payload: Data()), now: { [now] in now })
        #expect(try await session.validAccessToken() == "cached")

        try await session.disconnect()

        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }
    }

    @Test("从没填过凭据时取令牌是「未连接」（missingCredentials），不是「需要重新授权」")
    func neverConfiguredIsNotConnected() async throws {
        let session = WhoopSession(
            credentials: MemoryKeychain(id: nil, secret: nil, tokens: nil), transport: GatedTransport(payload: Data()),
            now: { [now] in now }
        )
        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }
        #expect(await session.needsReauthorization == false)
    }

    @Test("有 client ID、没有令牌（令牌被拒后清掉、或填了凭据还没授权）仍是「需要重新授权」")
    func credentialsWithoutTokensStillNeedsAuthorization() async throws {
        let session = WhoopSession(
            credentials: MemoryKeychain(id: "client-1", tokens: nil), transport: GatedTransport(payload: Data()),
            now: { [now] in now }
        )
        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await session.needsReauthorization)
    }

    @Test("刷新在飞时断开：换回的令牌不落盘，调用方拿到「未连接」")
    func disconnectDuringRefreshDiscardsTokens() async throws {
        let keychain = MemoryKeychain(id: "client-1", tokens: tokens(access: "stale", expiresAt: now.addingTimeInterval(60)))
        let transport = GatedTransport(payload: tokenPayload(access: "fresh"))
        let session = WhoopSession(credentials: keychain, transport: transport, now: { [now] in now })

        let pending = Task { try await session.validAccessToken() }
        await transport.waitForArrival()
        try await session.disconnect()
        await transport.release()

        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await pending.value
        }
        #expect(keychain.isEmpty)
        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }
    }

    @Test("刷新在飞时断开、令牌端点随后拒绝（401）：不置「需要重新授权」，调用方与之后都是「未连接」")
    func disconnectDuringRejectedRefreshStaysNotConnected() async throws {
        let keychain = MemoryKeychain(id: "client-1", tokens: tokens(access: "stale", expiresAt: now.addingTimeInterval(60)))
        let transport = GatedTransport(payload: Data(), status: 401)
        let session = WhoopSession(credentials: keychain, transport: transport, now: { [now] in now })

        let pending = Task { try await session.validAccessToken() }
        await transport.waitForArrival()
        try await session.disconnect()
        await transport.release()

        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await pending.value
        }
        #expect(await session.needsReauthorization == false, "断开之后的拒绝不能把「需要重新授权」置回：组件字幕会误报")
        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }
        #expect(keychain.isEmpty)
    }

    @Test("断开后重新填凭据、走一次授权：令牌落盘，取令牌恢复正常")
    func reconnectAfterDisconnect() async throws {
        let keychain = MemoryKeychain(id: "client-1", tokens: tokens(access: "old", expiresAt: now.addingTimeInterval(3_600)))
        let transport = GatedTransport(payload: tokenPayload(access: "granted"))
        let session = WhoopSession(credentials: keychain, transport: transport, now: { [now] in now })
        #expect(try await session.validAccessToken() == "old")
        try await session.disconnect()
        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }

        keychain.storeClient(id: "client-2", secret: "new-secret")
        let exchange = Task { try await session.exchangeAuthorizationCode("code", verifier: "verifier") }
        await transport.waitForArrival()
        await transport.release()
        try await exchange.value

        #expect(try keychain.tokens()?.accessToken == "granted")
        #expect(try await session.validAccessToken() == "granted")
        #expect(await session.needsReauthorization == false)
        #expect(await transport.callCount == 1)
    }

    @Test("Keychain 里只剩令牌、没有 client ID（上次断开有一项没删成）：按「未连接」，不用残留令牌，并再删一次")
    func leftoverTokensWithoutClientIDAreNotUsed() async throws {
        let keychain = MemoryKeychain(id: nil, secret: nil, tokens: tokens(access: "leftover", expiresAt: now.addingTimeInterval(3_600)))
        let transport = GatedTransport(payload: Data())
        let session = WhoopSession(credentials: keychain, transport: transport, now: { [now] in now })

        await #expect(throws: WhoopError.missingCredentials) {
            _ = try await session.validAccessToken()
        }
        #expect(keychain.isEmpty, "残留令牌再删一次")
        #expect(await session.needsReauthorization == false)
        #expect(await transport.callCount == 0)
    }

    @Test("授权码交换在飞时断开：换回的令牌不落盘")
    func disconnectDuringExchangeDiscardsTokens() async throws {
        let keychain = MemoryKeychain(id: "client-1", tokens: nil)
        let transport = GatedTransport(payload: tokenPayload(access: "granted"))
        let session = WhoopSession(credentials: keychain, transport: transport, now: { [now] in now })

        let pending = Task { try await session.exchangeAuthorizationCode("code", verifier: "verifier") }
        await transport.waitForArrival()
        try await session.disconnect()
        await transport.release()

        await #expect(throws: WhoopError.missingCredentials) {
            try await pending.value
        }
        #expect(keychain.isEmpty)
    }
}

@Suite("Keychain 删除状态映射")
struct KeychainDeleteMappingTests {

    @Test("删掉了与「本来就没有」都算成功；其余状态原样抛出")
    func deleteStatusMapping() throws {
        try KeychainCredentialStore.decodeDeleteStatus(errSecSuccess)
        try KeychainCredentialStore.decodeDeleteStatus(errSecItemNotFound)
        #expect(throws: WhoopError.keychain(status: errSecInteractionNotAllowed)) {
            try KeychainCredentialStore.decodeDeleteStatus(errSecInteractionNotAllowed)
        }
    }

    @Test("断开逐项删到令牌、client ID、client secret 三项")
    func removeAllCoversEveryAccount() throws {
        var deleted: [KeychainCredentialStore.Account] = []
        try KeychainCredentialStore.removeEach(KeychainCredentialStore.Account.allCases) { account in
            deleted.append(account)
            return errSecItemNotFound
        }
        #expect(Set(deleted) == [.clientID, .clientSecret, .tokens])
    }

    @Test("某项删不掉时其余照删，最后抛第一个错误")
    func removeEachContinuesAfterFailure() {
        var deleted: [KeychainCredentialStore.Account] = []
        #expect(throws: WhoopError.keychain(status: errSecInteractionNotAllowed)) {
            try KeychainCredentialStore.removeEach([.clientID, .clientSecret, .tokens]) { account in
                deleted.append(account)
                return account == .clientID ? errSecInteractionNotAllowed : errSecSuccess
            }
        }
        #expect(deleted == [.clientID, .clientSecret, .tokens])
    }
}
