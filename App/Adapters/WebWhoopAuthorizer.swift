import Foundation
import UIKit
import WhoopClient

/// `WhoopAuthorizing` 的生产实现：`WebAuthenticator`（`ASWebAuthenticationSession` + `dualvitals://whoop/callback`，ephemeral 会话），
/// 以前台场景的 key window 为呈现锚点。阶段 6 Task 3 由 `AppEnvironment.connectWhoop` 原样搬出，行为不变。
struct WebWhoopAuthorizer: WhoopAuthorizing {

    @MainActor
    func authorize(credentials: any WhoopCredentialStore, session: WhoopSession) async throws {
        guard let window = Self.presentationWindow() else { throw WhoopError.needsReauthorization }
        let authenticator = WebAuthenticator()
        try await authenticator.authorize(credentials: credentials, session: session) { window }
    }

    /// 授权页的呈现锚点：前台场景的 key window。
    @MainActor
    private static func presentationWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let foreground = scenes.filter { $0.activationState == .foregroundActive }
        for scene in foreground + scenes {
            if let window = scene.keyWindow ?? scene.windows.first {
                return window
            }
        }
        return nil
    }
}
