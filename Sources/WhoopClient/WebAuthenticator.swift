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
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-auth")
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

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let authSession = ASWebAuthenticationSession(
                url: url,
                callback: .customScheme(WhoopSession.callbackScheme)
            ) { url, error in
                if let url {
                    continuation.resume(returning: url)
                } else {
                    self.logger.error("授权会话失败：\(String(describing: error), privacy: .public)")
                    continuation.resume(throwing: WhoopError.needsReauthorization)
                }
            }
            authSession.presentationContextProvider = self
            authSession.prefersEphemeralWebBrowserSession = true
            if !authSession.start() {
                continuation.resume(throwing: WhoopError.needsReauthorization)
            }
        }

        let code = try AuthorizationCallback.parse(callbackURL, expectedState: request.state)
        try await session.exchangeAuthorizationCode(code, verifier: pkce.verifier)
        logger.info("WHOOP 授权完成")
    }
}

extension WebAuthenticator: ASWebAuthenticationPresentationContextProviding {
    /// 只在 `authorize(credentials:session:anchor:)` 里把 self 设成 contextProvider，那时 `anchorProvider`
    /// 已经赋值；没有 anchor 就被系统回调是编程错误，按「编程错误一律 precondition」处理。
    /// 不再退回 `ASPresentationAnchor()`：iOS 26 起 `UIWindow.init()` 已弃用（要 `init(windowScene:)`），
    /// 而库代码拿不到 scene。
    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            guard let anchorProvider else {
                preconditionFailure("presentationAnchor 在 authorize 之前被系统回调")
            }
            return anchorProvider()
        }
    }
}
#endif
