import Foundation

/// 构造 WHOOP 的授权 URL。
public struct AuthorizationRequest: Sendable {
    /// 规格 11.3 的 scope 清单。`offline` 是拿到 refresh token 的前提。
    public static let defaultScopes = [
        "read:recovery", "read:cycles", "read:sleep",
        "read:workout", "read:profile", "read:body_measurement", "offline",
    ]

    /// WHOOP 文档要求 state 恰好 8 个字符。
    public static let stateLength = 8

    public let clientID: String
    public let scopes: [String]
    public let redirectURI: String
    public let state: String
    public let pkce: PKCE

    public init(clientID: String, scopes: [String], redirectURI: String, state: String, pkce: PKCE) {
        self.clientID = clientID
        self.scopes = scopes
        self.redirectURI = redirectURI
        self.state = state
        self.pkce = pkce
    }

    public static func generateState() -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        var generator = SystemRandomNumberGenerator()
        return String((0..<stateLength).map { _ in
            alphabet[Int.random(in: 0..<alphabet.count, using: &generator)]
        })
    }

    public var url: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.prod.whoop.com"
        components.path = "/oauth/oauth2/auth"
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "scope", value: scopes.joined(separator: " ")),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        return components.url
    }
}

/// 解析回调 URL。
public enum AuthorizationCallback {
    public static func parse(_ url: URL, expectedState: String) throws -> String {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems else {
            throw WhoopError.needsReauthorization
        }
        let values = Dictionary(
            items.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first }
        )

        if values["error"] != nil { throw WhoopError.needsReauthorization }
        guard values["state"] ?? nil == expectedState else { throw WhoopError.needsReauthorization }
        guard let code = values["code"] ?? nil, !code.isEmpty else {
            throw WhoopError.needsReauthorization
        }
        return code
    }
}
