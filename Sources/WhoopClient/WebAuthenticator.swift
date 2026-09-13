#if canImport(AuthenticationServices)
import AuthenticationServices
import Foundation
import os

/// 用系统浏览器完成一次 WHOOP 授权。
///
/// `prefersEphemeralWebBrowserSession` 为 true：不共享 Safari 的 cookie，
/// 每次授权都要求用户显式登录，避免误用别人的会话。
@MainActor
public final class WebAuthenticator: NSObject {
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "whoop-auth")
    private var anchorProvider: (@MainActor @Sendable () -> ASPresentationAnchor)?

    public override init() { super.init() }

    /// 走完授权并把令牌存进 Keychain。
    public func authorize(
        credentials: any WhoopCredentialStore,
        session: WhoopSession,
        anchor: @escaping @MainActor @Sendable () -> ASPresentationAnchor
    ) async throws {
        anchorProvider = anchor

        let pkce = PKCE.generate()
        let request = AuthorizationRequest(
            clientID: try credentials.clientID(),
            scopes: AuthorizationRequest.defaultScopes,
            redirectURI: WhoopSession.redirectURI,
            state: AuthorizationRequest.generateState(),
            pkce: pkce
        )
        guard let url = request.url else { throw WhoopError.needsReauthorization }

        let callbackURL = try await runAuthenticationSession(url: url)

        let code = try AuthorizationCallback.parse(callbackURL, expectedState: request.state)
        try await session.exchangeAuthorizationCode(code, verifier: pkce.verifier)
        logger.info("WHOOP 授权完成")
    }

    // MARK: - 私有

    /// 单独拆出来是为了让 completion handler 的隔离边界清晰：
    /// `ASWebAuthenticationSession` 的 completion handler 在新 SDK 下标注为 `@Sendable`，
    /// 不能在其中直接访问 `self`（一个 `@MainActor` 隔离、非 Sendable 的类）上的存储属性
    /// （如 `logger`），否则 Swift 6.2 严格并发下报「main actor-isolated property
    /// accessed in a synchronous nonisolated context」。
    /// 做法：completion handler 内只做值传递（把 URL/Error 转发给 continuation），
    /// 真正触碰 `self.logger` 的逻辑放回 `authorize` 所在的 MainActor 上下文执行，行为不变。
    private func runAuthenticationSession(url: URL) async throws -> URL {
        let result: Result<URL, Error> = await withCheckedContinuation { continuation in
            let authSession = ASWebAuthenticationSession(
                url: url,
                callback: .customScheme("dualvitals")
            ) { url, error in
                if let url {
                    continuation.resume(returning: .success(url))
                } else {
                    continuation.resume(returning: .failure(error ?? WhoopError.needsReauthorization))
                }
            }
            authSession.presentationContextProvider = self
            authSession.prefersEphemeralWebBrowserSession = true
            if !authSession.start() {
                continuation.resume(returning: .failure(WhoopError.needsReauthorization))
            }
        }

        switch result {
        case .success(let url):
            return url
        case .failure(let error):
            logger.error("授权会话失败：\(String(describing: error), privacy: .public)")
            throw WhoopError.needsReauthorization
        }
    }
}

extension WebAuthenticator: ASWebAuthenticationPresentationContextProviding {
    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            anchorProvider?() ?? ASPresentationAnchor()
        }
    }
}
#endif
