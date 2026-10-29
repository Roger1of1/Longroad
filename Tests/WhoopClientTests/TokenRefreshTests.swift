import Foundation
import Testing
@testable import WhoopClient

/// 记录调用次数的假 transport，用来验证单飞。
private actor RecordingTransport: TokenTransport {
    private(set) var callCount = 0
    private let responder: @Sendable (Int) -> (Data, Int)

    init(responder: @escaping @Sendable (Int) -> (Data, Int)) {
        self.responder = responder
    }

    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        callCount += 1
        let call = callCount
        // 让并发调用真的重叠
        try await Task.sleep(for: .milliseconds(20))
        let (data, status) = responder(call)
        guard let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: nil, headerFields: nil
        ) else {
            throw WhoopError.http(status: status)
        }
        return (data, response)
    }
}

/// 可编排的假 transport：既能返回任意状态码，也能模拟网络层直接抛错（飞行模式）。
private actor ScriptedTokenTransport: TokenTransport {
    private(set) var callCount = 0
    private let statusCode: Int?
    private let body: Data

    /// `statusCode` 为 nil 表示请求根本发不出去 —— 服务端没收到，令牌轮换没发生。
    init(statusCode: Int?, body: Data = Data(#"{"error":"nope"}"#.utf8)) {
        self.statusCode = statusCode
        self.body = body
    }

    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        callCount += 1
        guard let statusCode else { throw URLError(.notConnectedToInternet) }
        guard let response = HTTPURLResponse(
            url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil
        ) else { throw WhoopError.http(status: statusCode) }
        return (body, response)
    }
}

private final class MemoryCredentialStore: WhoopCredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: WhoopTokens?
    private var reads = 0
    private let id: String
    private let secret: String?

    init(id: String = "client-1", secret: String? = "shh", tokens: WhoopTokens?) {
        self.id = id
        self.secret = secret
        self.stored = tokens
    }

    /// `tokens()` 被调用的次数（真实实现里每次都是一次 Keychain 读取）。
    var tokenReads: Int { lock.withLock { reads } }

    func clientID() throws -> String { id }
    func clientSecret() throws -> String? { secret }
    func tokens() throws -> WhoopTokens? {
        lock.withLock {
            reads += 1
            return stored
        }
    }
    func save(_ tokens: WhoopTokens) throws { lock.withLock { stored = tokens } }
    func clearTokens() throws { lock.withLock { stored = nil } }
    func removeAll() throws { lock.withLock { stored = nil } }
}

private func tokenPayload(access: String, refresh: String, expiresIn: Int) -> Data {
    Data(#"{"access_token":"\#(access)","refresh_token":"\#(refresh)","expires_in":\#(expiresIn),"token_type":"bearer"}"#.utf8)
}

@Suite("WHOOP 令牌刷新")
struct TokenRefreshTests {

    @Test("未过期的令牌直接返回，不打网络")
    func validTokenSkipsNetwork() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "good", refreshToken: "r1", expiresAt: now.addingTimeInterval(3600)
        ))
        let transport = RecordingTransport { _ in (Data(), 200) }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        #expect(try await session.validAccessToken() == "good")
        #expect(await transport.callCount == 0)
    }

    @Test("剩余不足 10 分钟即主动刷新")
    func refreshesWithinLeadTime() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(300)
        ))
        let transport = RecordingTransport { _ in
            (tokenPayload(access: "fresh", refresh: "r2", expiresIn: 3600), 200)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        #expect(try await session.validAccessToken() == "fresh")
        #expect(await transport.callCount == 1)
        // 轮换后的新 refresh token 必须落盘，否则下次刷新会用已失效的旧值
        #expect(try store.tokens()?.refreshToken == "r2")
    }

    @Test("并发调用只触发一次刷新")
    func concurrentCallsSingleFlight() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = RecordingTransport { _ in
            (tokenPayload(access: "fresh", refresh: "r2", expiresIn: 3600), 200)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        let results = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<8 { group.addTask { try await session.validAccessToken() } }
            var collected: [String] = []
            for try await value in group { collected.append(value) }
            return collected
        }

        #expect(results == Array(repeating: "fresh", count: 8))
        // WHOOP 的 refresh token 轮换：并发刷新只有第一个成功，其余会拿到已失效的 token
        #expect(await transport.callCount == 1)
    }

    @Test("刷新失败一次即进入需重新授权，不重试")
    func refreshFailureIsTerminal() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = RecordingTransport { _ in
            (Data(#"{"error":"invalid_grant"}"#.utf8), 401)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await session.needsReauthorization)
        // 轮换后旧 refresh token 已失效，重试无意义
        #expect(try store.tokens() == nil)

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await transport.callCount == 1)
    }

    @Test("令牌留在进程内：连续取令牌只读一次 Keychain，刷新后直接用新令牌、不再回读")
    func tokensAreReadFromKeychainOnce() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = RecordingTransport { _ in
            (tokenPayload(access: "fresh", refresh: "r2", expiresIn: 3600), 200)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        #expect(try await session.validAccessToken() == "fresh")
        #expect(try await session.validAccessToken() == "fresh")
        #expect(try await session.validAccessToken() == "fresh")
        #expect(store.tokenReads == 1)
        #expect(await transport.callCount == 1)
        #expect(try store.tokens()?.refreshToken == "r2")
    }

    @Test("Keychain 里没有令牌时不缓存 nil；授权码换到的新令牌直接可用，不再回读")
    func exchangedTokensAreUsedWithoutRereading() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: nil)
        let transport = RecordingTransport { call in
            call == 1
                ? (tokenPayload(access: "granted", refresh: "r1", expiresIn: 3600), 200)
                : (tokenPayload(access: "renewed", refresh: "r2", expiresIn: 3600), 200)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        try await session.exchangeAuthorizationCode("code", verifier: "verifier")
        #expect(try await session.validAccessToken() == "granted")
        #expect(store.tokenReads == 1)

        // A data endpoint rejected the granted token: one refresh from the copy in memory, no keychain read.
        #expect(try await session.refreshedAccessToken(rejecting: "granted") == "renewed")
        #expect(try await session.validAccessToken() == "renewed")
        #expect(store.tokenReads == 1)
        #expect(await transport.callCount == 2)
        #expect(try store.tokens()?.refreshToken == "r2")
    }

    @Test("没有令牌时要求重新授权")
    func missingTokensNeedsAuth() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: nil)
        let transport = RecordingTransport { _ in (Data(), 200) }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await transport.callCount == 0)
    }

    @Test("授权码交换同时带 secret 与 code_verifier")
    func exchangeSendsBothSecretAndVerifier() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: nil)

        actor FieldCapture: TokenTransport {
            private(set) var fields: [String: String] = [:]
            func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
                self.fields = fields
                guard let response = HTTPURLResponse(
                    url: url, statusCode: 200, httpVersion: nil, headerFields: nil
                ) else { throw WhoopError.http(status: 200) }
                return (tokenPayload(access: "a", refresh: "r", expiresIn: 3600), response)
            }
        }
        let transport = FieldCapture()
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        try await session.exchangeAuthorizationCode("the-code", verifier: "the-verifier")

        let sent = await transport.fields
        #expect(sent["grant_type"] == "authorization_code")
        #expect(sent["code"] == "the-code")
        #expect(sent["code_verifier"] == "the-verifier")
        #expect(sent["client_id"] == "client-1")
        // PKCE 与 secret 并行：WHOOP 文档要求 secret，Hydra 服务器也接受 PKCE 参数
        #expect(sent["client_secret"] == "shh")
        #expect(try store.tokens()?.accessToken == "a")
    }

    @Test("没有 secret 时也能发请求，为将来的纯 PKCE 留路")
    func exchangeWorksWithoutSecret() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(secret: nil, tokens: nil)

        actor FieldCapture: TokenTransport {
            private(set) var fields: [String: String] = [:]
            func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
                self.fields = fields
                guard let response = HTTPURLResponse(
                    url: url, statusCode: 200, httpVersion: nil, headerFields: nil
                ) else { throw WhoopError.http(status: 200) }
                return (tokenPayload(access: "a", refresh: "r", expiresIn: 3600), response)
            }
        }
        let transport = FieldCapture()
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        try await session.exchangeAuthorizationCode("c", verifier: "v")
        let sent = await transport.fields
        #expect(sent["client_secret"] == nil)
        #expect(sent["code_verifier"] == "v")
    }

    // 修复轮次 2：原先的 catch-all 把任何刷新失败都当成「需重新授权」并清除令牌。
    // 飞行模式下请求根本没到 WHOOP，轮换没有发生，refresh token 仍然有效 ——
    // 清掉它等于把一次瞬时故障升级成强制重走 OAuth。

    /// nil 表示 URLError（飞行模式）；429 限流；500 服务端故障。
    @Test(
        "瞬时故障保留令牌，不静默登出",
        arguments: [nil, 429, 500] as [Int?]
    )
    func transientRefreshFailureKeepsTokens(status: Int?) async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = ScriptedTokenTransport(statusCode: status)
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: (any Error).self) { _ = try await session.validAccessToken() }

        #expect(try store.tokens()?.refreshToken == "r1")
        #expect(await session.needsReauthorization == false)

        // 仍可重试：没有被钉死在 needsReauthorization 上。
        await #expect(throws: (any Error).self) { _ = try await session.validAccessToken() }
        #expect(await transport.callCount == 2)
    }

    @Test("令牌端点的 429 是限流（阶段 5 C 线）：抛 rateLimited（没有限流头按 60 s），不是「被拒」；令牌照留、不要求重新授权")
    func tokenEndpointRateLimitIsRateLimited() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let session = WhoopSession(credentials: store, transport: ScriptedTokenTransport(statusCode: 429), now: { now })
        await #expect(throws: WhoopError.rateLimited(resetAfter: RateLimitHeaders.fallbackWait)) {
            _ = try await session.validAccessToken()
        }
        #expect(try store.tokens()?.refreshToken == "r1")
        #expect(await session.needsReauthorization == false)
    }

    @Test("解码失败也算瞬时故障，保留令牌")
    func undecodableRefreshResponseKeepsTokens() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = ScriptedTokenTransport(statusCode: 200, body: Data("not json".utf8))
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: (any Error).self) { _ = try await session.validAccessToken() }
        #expect(try store.tokens()?.refreshToken == "r1")
        #expect(await session.needsReauthorization == false)
    }

    /// 400 invalid_request / 401 invalid_grant：服务端确实处理了这次请求并拒绝了它。
    @Test("服务端明确拒绝时清除令牌并要求重新授权", arguments: [400, 401])
    func definitiveRejectionClearsTokens(status: Int) async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = ScriptedTokenTransport(statusCode: status)
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(try store.tokens() == nil)
        #expect(await session.needsReauthorization)
    }
}
