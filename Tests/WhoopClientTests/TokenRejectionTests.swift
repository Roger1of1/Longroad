import Foundation
import Testing
import VitalsCore
@testable import WhoopClient

/// Data endpoint answers by bearer: 401 for the tokens in `rejected`, the recovery fixture otherwise. Records each bearer.
private actor BearerTransport: APITransport {
    private(set) var bearers: [String] = []
    private let rejected: Set<String>

    init(rejecting rejected: Set<String>) {
        self.rejected = rejected
    }

    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
        bearers.append(bearer)
        let status = rejected.contains(bearer) ? 401 : 200
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw WhoopError.http(status: status)
        }
        return (status == 200 ? WhoopFixtures.scoredRecovery : Data(), response)
    }
}

/// Token endpoint: a fixed answer (`status`, or no connection when nil), a short delay so concurrent calls overlap.
private actor TokenEndpoint: TokenTransport {
    private(set) var callCount = 0
    private let status: Int?

    init(status: Int?) {
        self.status = status
    }

    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        callCount += 1
        try await Task.sleep(for: .milliseconds(20))
        guard let status else { throw URLError(.notConnectedToInternet) }
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw WhoopError.http(status: status)
        }
        let body = status == 200
            ? Data(#"{"access_token":"fresh","refresh_token":"r2","expires_in":3600,"token_type":"bearer"}"#.utf8)
            : Data(#"{"error":"invalid_grant"}"#.utf8)
        return (body, response)
    }
}

private final class TokenStore: WhoopCredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: WhoopTokens?

    init(tokens: WhoopTokens?) {
        stored = tokens
    }

    func clientID() throws -> String { "client-1" }
    func clientSecret() throws -> String? { "shh" }
    func tokens() throws -> WhoopTokens? { lock.withLock { stored } }
    func save(_ tokens: WhoopTokens) throws { lock.withLock { stored = tokens } }
    func clearTokens() throws { lock.withLock { stored = nil } }
    func removeAll() throws { lock.withLock { stored = nil } }
}

/// A 401 from a data endpoint refreshes the access token once and retries the request once (29 October 2026): WHOOP can end
/// a token before the expiry it gave, and before this every request failed as "needs reauthorization" until the local expiry.
@Suite("WHOOP: a 401 from a data endpoint refreshes once")
struct TokenRejectionTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    /// The stored access token "old" is valid for an hour by the local clock.
    private func make(tokenStatus: Int?, rejecting: Set<String>) -> (WhoopAPI, WhoopSession, BearerTransport, TokenEndpoint, TokenStore) {
        let store = TokenStore(tokens: WhoopTokens(accessToken: "old", refreshToken: "r1", expiresAt: now.addingTimeInterval(3_600)))
        let endpoint = TokenEndpoint(status: tokenStatus)
        let session = WhoopSession(credentials: store, transport: endpoint, now: { [now] in now })
        let data = BearerTransport(rejecting: rejecting)
        return (WhoopAPI(tokenProvider: session, transport: data), session, data, endpoint, store)
    }

    @Test("401 → one refresh → the request again with the fresh token; later requests use it without another refresh")
    func refreshesAndRetries() async throws {
        let (api, session, data, endpoint, store) = make(tokenStatus: 200, rejecting: ["old"])
        let recovery = try await api.recovery(forCycle: CycleID("93845"))
        #expect(recovery?.restingHeartRate == 52)
        _ = try await api.recovery(forCycle: CycleID("93845"))
        #expect(await data.bearers == ["old", "fresh", "fresh"])
        #expect(await endpoint.callCount == 1)
        #expect(await session.needsReauthorization == false)
        #expect(try store.tokens()?.refreshToken == "r2")
    }

    @Test("401 and the refresh is rejected → needsReauthorization; the request is not sent again")
    func rejectedRefreshNeedsReauthorization() async throws {
        let (api, session, data, endpoint, store) = make(tokenStatus: 400, rejecting: ["old"])
        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await api.recovery(forCycle: CycleID("93845"))
        }
        #expect(await data.bearers == ["old"])
        #expect(await endpoint.callCount == 1)
        #expect(await session.needsReauthorization)
        #expect(try store.tokens() == nil)
    }

    @Test("401 and the refresh fails transiently → that error, not needsReauthorization; the next request refreshes first")
    func transientRefreshFailure() async throws {
        let (api, session, data, endpoint, store) = make(tokenStatus: nil, rejecting: ["old"])
        await #expect(throws: URLError.self) {
            _ = try await api.recovery(forCycle: CycleID("93845"))
        }
        #expect(await session.needsReauthorization == false)
        #expect(try store.tokens()?.accessToken == "old")
        // The rejected token is not sent again: the next request starts with a refresh (still offline here).
        await #expect(throws: URLError.self) {
            _ = try await api.recovery(forCycle: CycleID("93845"))
        }
        #expect(await data.bearers == ["old"])
        #expect(await endpoint.callCount == 2)
    }

    @Test("The fresh token is rejected too → needsReauthorization, latched in the session (31 October 2026): later calls send nothing, tokens kept, one refresh only")
    func secondRejection() async throws {
        let (api, session, data, endpoint, store) = make(tokenStatus: 200, rejecting: ["old", "fresh"])
        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await api.recovery(forCycle: CycleID("93845"))
        }
        #expect(await data.bearers == ["old", "fresh"])
        #expect(await endpoint.callCount == 1)
        #expect(await session.needsReauthorization)
        #expect(try store.tokens()?.accessToken == "fresh")

        // Before the latch every call cost a request, a refresh (rotating the refresh token) and a request again.
        for _ in 0..<3 {
            await #expect(throws: WhoopError.needsReauthorization) {
                _ = try await api.recovery(forCycle: CycleID("93845"))
            }
        }
        #expect(await data.bearers == ["old", "fresh"], "no data request after the latch")
        #expect(await endpoint.callCount == 1, "no refresh after the latch")
        #expect(try store.tokens()?.refreshToken == "r2", "the refresh token is not rotated again")
    }

    @Test("A rejection reported for a token the session no longer holds (replaced by a newer refresh) does not latch")
    func staleRejectionAfterRefreshDoesNotLatch() async throws {
        let (_, session, _, _, _) = make(tokenStatus: 200, rejecting: [])
        #expect(try await session.validAccessToken() == "old")
        await session.rejectedAfterRefresh("an-older-token")
        #expect(await session.needsReauthorization == false)
        #expect(try await session.validAccessToken() == "old")
    }

    @Test("Concurrent requests rejected with the same token share one refresh")
    func concurrentRejectionsShareOneRefresh() async throws {
        let (api, _, data, endpoint, _) = make(tokenStatus: 200, rejecting: ["old"])
        let count = try await withThrowingTaskGroup(of: Bool.self) { group in
            for _ in 0..<4 { group.addTask { try await api.recovery(forCycle: CycleID("93845")) != nil } }
            var succeeded = 0
            for try await ok in group where ok { succeeded += 1 }
            return succeeded
        }
        #expect(count == 4)
        #expect(await endpoint.callCount == 1)
        #expect(await data.bearers.filter { $0 == "fresh" }.count == 4)
    }

    @Test("A provider that cannot refresh keeps the old mapping: 401 is needsReauthorization, one request")
    func constantProviderKeepsMapping() async throws {
        struct Constant: AccessTokenProviding {
            func validAccessToken() async throws -> String { "old" }
        }
        let data = BearerTransport(rejecting: ["old"])
        let api = WhoopAPI(tokenProvider: Constant(), transport: data)
        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await api.recovery(forCycle: CycleID("93845"))
        }
        #expect(await data.bearers == ["old"])
    }
}
