import Foundation
import Testing
@testable import WhoopClient

@Suite("WHOOP 授权流程")
struct AuthorizationTests {

    @Test("PKCE verifier 长度落在 RFC 7636 的 43 到 128 之间")
    func verifierLength() {
        let pkce = PKCE.generate()
        #expect(pkce.verifier.count >= 43)
        #expect(pkce.verifier.count <= 128)
    }

    @Test("PKCE verifier 只含 unreserved 字符")
    func verifierAlphabet() {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let pkce = PKCE.generate()
        #expect(pkce.verifier.allSatisfy { allowed.contains($0) })
    }

    @Test("每次生成的 verifier 不同")
    func verifierIsRandom() {
        #expect(PKCE.generate().verifier != PKCE.generate().verifier)
    }

    @Test("challenge 是 verifier 的 SHA256 base64url 无填充")
    func challengeIsKnownVector() {
        // RFC 7636 附录 B 的官方测试向量
        let pkce = PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        #expect(pkce.challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test("challenge 不含 base64 的填充或非 URL 安全字符")
    func challengeIsURLSafe() {
        let pkce = PKCE.generate()
        #expect(!pkce.challenge.contains("="))
        #expect(!pkce.challenge.contains("+"))
        #expect(!pkce.challenge.contains("/"))
    }

    @Test("state 恰好 8 字符，WHOOP 文档的硬性要求")
    func stateLength() {
        let request = AuthorizationRequest(
            clientID: "abc", scopes: AuthorizationRequest.defaultScopes,
            redirectURI: "dualvitals://whoop/callback",
            state: AuthorizationRequest.generateState(), pkce: PKCE.generate()
        )
        #expect(request.state.count == 8)
    }

    @Test("授权 URL 带齐 PKCE、state、scope 与回调")
    func authorizationURLShape() throws {
        let pkce = PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        let request = AuthorizationRequest(
            clientID: "client-1", scopes: ["read:recovery", "offline"],
            redirectURI: "dualvitals://whoop/callback", state: "abcd1234", pkce: pkce
        )
        let url = try #require(request.url)
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(
            uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) }
        )

        #expect(components.host == "api.prod.whoop.com")
        #expect(components.path == "/oauth/oauth2/auth")
        #expect(items["response_type"] == "code")
        #expect(items["client_id"] == "client-1")
        #expect(items["redirect_uri"] == "dualvitals://whoop/callback")
        #expect(items["state"] == "abcd1234")
        #expect(items["code_challenge"] == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(items["code_challenge_method"] == "S256")
        // scope 用空格分隔
        #expect(items["scope"] == "read:recovery offline")
    }

    @Test("默认 scope 覆盖规格要求的六项加 offline")
    func defaultScopes() {
        #expect(Set(AuthorizationRequest.defaultScopes) == Set([
            "read:recovery", "read:cycles", "read:sleep",
            "read:workout", "read:profile", "read:body_measurement", "offline",
        ]))
    }

    @Test("回调解析出授权码")
    func parsesCode() throws {
        // swiftlint:disable:next force_unwrapping — 测试内的字面量 URL
        let url = try #require(URL(string: "dualvitals://whoop/callback?code=THE_CODE&state=abcd1234"))
        let code = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        #expect(code == "THE_CODE")
    }

    @Test("state 不匹配即拒绝，防 CSRF")
    func rejectsStateMismatch() throws {
        let url = try #require(URL(string: "dualvitals://whoop/callback?code=X&state=WRONG"))
        #expect(throws: WhoopError.needsReauthorization) {
            _ = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        }
    }

    @Test("回调里带 error 时抛出")
    func rejectsErrorCallback() throws {
        let url = try #require(URL(string: "dualvitals://whoop/callback?error=access_denied&state=abcd1234"))
        #expect(throws: WhoopError.needsReauthorization) {
            _ = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        }
    }

    @Test("没有 code 时抛出")
    func rejectsMissingCode() throws {
        let url = try #require(URL(string: "dualvitals://whoop/callback?state=abcd1234"))
        #expect(throws: WhoopError.needsReauthorization) {
            _ = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        }
    }
}
