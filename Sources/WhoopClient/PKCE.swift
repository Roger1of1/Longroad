import CryptoKit
import Foundation

/// RFC 7636 的 code verifier 与 challenge。
///
/// WHOOP 文档没有提到 PKCE，但它的 OAuth 服务是 ORY Hydra，
/// discovery 文档里 `token_endpoint_auth_methods_supported` 含 `none`，
/// 服务器层支持公共客户端。我们始终带上 PKCE 参数（无害），
/// 一旦 WHOOP 把该 client 改成公共客户端就能直接去掉 secret。
public struct PKCE: Sendable, Equatable {
    public let verifier: String
    public let challenge: String

    public init(verifier: String) {
        self.verifier = verifier
        let digest = SHA256.hash(data: Data(verifier.utf8))
        self.challenge = Data(digest).base64URLEncodedString()
    }

    public static func generate() -> PKCE {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            // 极罕见。退回到 SystemRandomNumberGenerator，它同样是密码学安全的。
            var generator = SystemRandomNumberGenerator()
            bytes = (0..<32).map { _ in UInt8.random(in: 0...255, using: &generator) }
        }
        return PKCE(verifier: Data(bytes).base64URLEncodedString())
    }
}

extension Data {
    /// base64url，去掉填充。
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
