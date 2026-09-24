import Foundation
import Testing
@testable import WhoopClient

/// 固定令牌（或抛错）的提供方。
private struct StubTokens: AccessTokenProviding {
    let token: String?
    func validAccessToken() async throws -> String {
        guard let token else { throw WhoopError.missingCredentials }
        return token
    }
}

/// 记下收到的 DELETE，按预设答复或抛错。
private actor RecordingDelete: APIDeleteTransport {
    private(set) var calls: [(url: URL, bearer: String)] = []
    private let status: Int?

    init(status: Int?) {
        self.status = status
    }

    func delete(url: URL, bearer: String) async throws -> HTTPURLResponse {
        calls.append((url, bearer))
        guard let status, let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw URLError(.timedOut)
        }
        return response
    }
}

/// 撤销 WHOOP 授权（阶段 5 B 线，R-P5-B9）：`DELETE /v2/user/access`，尽力而为。
@Suite("WHOOP：撤销授权")
struct WhoopAccessRevokerTests {

    @Test("DELETE https://api.prod.whoop.com/developer/v2/user/access，带 Bearer；204 → 已撤销")
    func revokes() async {
        let transport = RecordingDelete(status: 204)
        let outcome = await WhoopAccessRevoker(tokenProvider: StubTokens(token: "abc"), transport: transport).revoke()
        #expect(outcome == .revoked)
        let calls = await transport.calls
        #expect(calls.count == 1)
        #expect(calls.first?.url.absoluteString == "https://api.prod.whoop.com/developer/v2/user/access")
        #expect(calls.first?.bearer == "abc")
    }

    @Test("没有可用令牌：不发请求，报告未连接")
    func notConnected() async {
        let transport = RecordingDelete(status: 204)
        let outcome = await WhoopAccessRevoker(tokenProvider: StubTokens(token: nil), transport: transport).revoke()
        #expect(outcome == .notConnected)
        #expect(await transport.calls.isEmpty)
    }

    @Test("401 / 429 / 5xx 只报告；超时报告没得到答复；都不抛")
    func failuresAreReportedNotThrown() async {
        for status in [401, 429, 500] {
            let outcome = await WhoopAccessRevoker(tokenProvider: StubTokens(token: "t"), transport: RecordingDelete(status: status)).revoke()
            #expect(outcome == .rejected(status: status))
        }
        let timedOut = await WhoopAccessRevoker(tokenProvider: StubTokens(token: "t"), transport: RecordingDelete(status: nil)).revoke()
        #expect(timedOut == .unreachable)
    }
}
