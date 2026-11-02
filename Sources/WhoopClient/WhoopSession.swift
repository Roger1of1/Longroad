import Foundation
import os

/// 令牌端点的网络抽象，便于测试。
public protocol TokenTransport: Sendable {
    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse)
}

/// 默认实现，走 URLSession（`WhoopURLSession.shared`: no URL cache, so no token response is written to disk).
public struct URLSessionTokenTransport: TokenTransport {
    private let session: URLSession

    public init(session: URLSession = WhoopURLSession.shared) {
        self.session = session
    }

    public func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formBody(fields)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WhoopError.http(status: -1)
        }
        return (data, http)
    }

    /// `application/x-www-form-urlencoded` 正文：`name=value` 按字段名排序后用 `&` 连接（正文确定、便于测试）。
    ///
    /// 修复（第二波 D 组）：原先用 `URLComponents.percentEncodedQuery` 生成，它按 URL query 的规则编码——`+` 在 query
    /// 里是合法字符、原样保留，而表单解码把 `+` 当空格。`client_secret` / `code` / `refresh_token` 任一含 `+` 时，
    /// 令牌端点读到的就是另一个值：刷新被判 invalid_grant → 清令牌、要求重新授权，且每次授权都再失败一次。
    /// 现在名与值都只放行 RFC 3986 的非保留字符（ASCII 字母数字与 `-._~`），其余字节一律百分号编码。
    static func formBody(_ fields: [String: String]) -> Data {
        let body = fields
            .sorted { $0.key < $1.key }
            .map { "\(formEncoded($0.key))=\(formEncoded($0.value))" }
            .joined(separator: "&")
        return Data(body.utf8)
    }

    /// 只列 ASCII：`CharacterSet.alphanumerics` 含非 ASCII 字母，会让它们不经编码直接进正文。
    private static let formUnreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    /// `addingPercentEncoding` 只在字符串无法转成 UTF-8 时返回 nil，Swift `String` 不会出现这种情况。
    private static func formEncoded(_ string: String) -> String {
        string.addingPercentEncoding(withAllowedCharacters: formUnreserved) ?? ""
    }
}

/// WHOOP 令牌的唯一持有者。
///
/// 全 app 只能有一个实例，且只在主 app 进程内运行 —— widget extension 永不刷新令牌。
/// 原因：WHOOP 的 refresh token 是轮换式的，两个进程并发刷新会互相踢掉会话。
public actor WhoopSession {
    public static let tokenEndpoint = URL(string: "https://api.prod.whoop.com/oauth/oauth2/token")
    /// 剩余不足这么久就主动刷新。
    public static let refreshLeadTime: TimeInterval = 10 * 60

    private let credentials: any WhoopCredentialStore
    private let transport: any TokenTransport
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-session")

    private var refreshTask: Task<String, any Error>?
    public private(set) var needsReauthorization = false
    /// 进程内的令牌副本，与 Keychain 保持一致：首次读到后留下，每次成功 `save` 后换成新值，清除令牌时置 nil。
    ///
    /// 本 actor 是令牌的唯一写者（widget 永不刷新，见类型注释），缓存不会与 Keychain 分叉；每条 WHOOP 请求因此
    /// 少一次 Keychain 读取（`SecItemCopyMatching` + JSON 解码），后台任务里也少一次可能撞上
    /// `errSecInteractionNotAllowed` 的读取。Keychain 里没有令牌时不缓存 nil，下次照常再读。
    /// The one difference from the keychain: an access token a data endpoint rejected stays here with its expiry moved to the
    /// past until a refresh replaces it (`refreshedAccessToken(rejecting:)`).
    private var cachedTokens: WhoopTokens?
    /// 断开的代数：`disconnect()` 每次加一。令牌请求发出前记下、回来后比对——请求在飞时用户断开了，换回的令牌不落盘
    ///（actor 可重入：`await transport` 期间 `disconnect()` 能插进来，不比对就会把刚删掉的令牌又写回 Keychain）。
    private var generation = 0

    public init(
        credentials: any WhoopCredentialStore,
        transport: any TokenTransport = URLSessionTokenTransport(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.credentials = credentials
        self.transport = transport
        self.now = now
    }

    /// 返回一个当前可用的 access token，必要时刷新。并发调用共享同一次刷新。
    public func validAccessToken() async throws -> String {
        if needsReauthorization { throw WhoopError.needsReauthorization }

        guard let existing = try storedTokens() else {
            // 没有 client ID = 从没连过或已在设置页断开：是「未连接」，不是「需要重新授权」——后者只给「连过、令牌被拒或丢了」。
            // 不置 `needsReauthorization`：否则编排器会落「需要重新授权」标志行，组件字幕误报「需要重新连接 WHOOP」。
            guard try hasClientID() else { throw WhoopError.missingCredentials }
            needsReauthorization = true
            throw WhoopError.needsReauthorization
        }

        if existing.isValid(at: now(), leadTime: Self.refreshLeadTime) {
            return existing.accessToken
        }

        if let inFlight = refreshTask {
            return try await inFlight.value
        }

        let task = Task<String, any Error> { [weak self] in
            guard let self else { throw WhoopError.needsReauthorization }
            return try await self.performRefresh(using: existing.refreshToken)
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    /// 授权码换令牌。交换与刷新都带 client_secret，同时附 PKCE 的 code_verifier。
    public func exchangeAuthorizationCode(_ code: String, verifier: String) async throws {
        var fields = [
            "grant_type": "authorization_code",
            "code": code,
            "code_verifier": verifier,
            "client_id": try credentials.clientID(),
            "redirect_uri": WhoopSession.redirectURI,
        ]
        if let secret = try credentials.clientSecret() {
            fields["client_secret"] = secret
        }

        let startedGeneration = generation
        let tokens = try await requestTokens(fields: fields)
        guard generation == startedGeneration else {
            logger.notice("授权码换令牌期间 WHOOP 已被断开，换回的令牌不落盘")
            throw WhoopError.missingCredentials
        }
        try persist(tokens)
        needsReauthorization = false
    }

    /// A data endpoint answered 401 to `rejected`, an access token the local clock still counts as valid (WHOOP ended it
    /// before the `expires_in` it gave, or revoked it). Drops it and refreshes once (29 October 2026): the copy in memory is
    /// treated as expired (the keychain keeps it until a refresh replaces it), then `validAccessToken()` refreshes, so
    /// concurrent callers share one refresh (`refreshTask`) and a caller whose token was already replaced gets the new one
    /// without another. A refresh in flight is joined. Throws `needsReauthorization` only when the refresh itself is rejected
    /// (`performRefresh`); a transient failure (offline, 429, 5xx) is thrown as it is, and the next request refreshes first.
    public func refreshedAccessToken(rejecting rejected: String) async throws -> String {
        if needsReauthorization { throw WhoopError.needsReauthorization }
        if let inFlight = refreshTask {
            return try await inFlight.value
        }
        if let existing = try storedTokens(), existing.accessToken == rejected {
            cachedTokens = WhoopTokens(accessToken: existing.accessToken, refreshToken: existing.refreshToken, expiresAt: .distantPast)
        }
        return try await validAccessToken()
    }

    /// The data endpoint answered 401 again to `rejected`, the token `refreshedAccessToken(rejecting:)` had just returned
    /// (`WhoopAPI`): WHOOP renews the tokens but takes none, so the access itself is gone (revoked in WHOOP, for instance).
    /// Latches `needsReauthorization` (31 October 2026): until the user reconnects (`exchangeAuthorizationCode`) every call
    /// throws before any request is sent, where each call used to cost a request, a refresh that rotates the refresh token and
    /// another request, while the traffic budget counted one. The keychain keeps the tokens, so the next launch tries once more.
    /// A token already replaced since (a newer refresh) or dropped (`disconnect()`) is not latched on.
    public func rejectedAfterRefresh(_ rejected: String) async {
        guard !needsReauthorization, cachedTokens?.accessToken == rejected else { return }
        logger.error("WHOOP rejected a freshly refreshed access token: reauthorization needed until the user reconnects")
        needsReauthorization = true
    }

    /// 断开 WHOOP（设置页「断开 WHOOP」；隐私政策承诺「在设置里断开 WHOOP 会删除手机上的 WHOOP 凭据」）：
    /// 删 Keychain 里的令牌与 client ID / secret，清进程内令牌副本与「需要重新授权」，在飞的刷新作废（换回的令牌不落盘）。
    /// 之后 `validAccessToken()` 抛 `missingCredentials`（未连接）。Keychain 删不掉时照样抛出，进程内状态已清。
    public func disconnect() throws {
        generation += 1
        refreshTask?.cancel()
        refreshTask = nil
        cachedTokens = nil
        needsReauthorization = false
        try credentials.removeAll()
        logger.info("WHOOP 已断开：Keychain 里的令牌与 client 凭据已删除")
    }

    /// OAuth 回调：与 WHOOP Developer Dashboard 登记的 Redirect URI 逐字相同（改名 Longroad 时换过，裁定 R-P6-33）。
    /// scheme 与 app 的 URL scheme（`App/Info.plist`、`AppCoreConstants.Links.appScheme`）同一个，`AppLinkTests` 核对。
    public static let redirectURI = "longroad://whoop/callback"
    /// `ASWebAuthenticationSession` 截获回调用的 scheme（`WebAuthenticator`）：`redirectURI` 的 scheme。
    public static let callbackScheme = "longroad"

    // MARK: - 私有

    private func performRefresh(using refreshToken: String) async throws -> String {
        var fields = [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": try credentials.clientID(),
            "scope": "offline",
        ]
        if let secret = try credentials.clientSecret() {
            fields["client_secret"] = secret
        }

        let startedGeneration = generation
        do {
            let tokens = try await requestTokens(fields: fields)
            guard generation == startedGeneration else {
                logger.notice("刷新期间 WHOOP 已被断开，刷新得到的令牌不落盘")
                throw WhoopError.missingCredentials
            }
            try persist(tokens)
            return tokens.accessToken
        } catch WhoopError.missingCredentials {
            throw WhoopError.missingCredentials
        } catch {
            // 请求在飞时本人断开了：失败的结果同样作废。否则令牌端点随后回 400 / 401 会把「需要重新授权」置回 true——断开后
            // 每次结算都成了「需要重新授权」，组件字幕误报「需要重新连接 WHOOP」，直到重新连接。断开后就是「未连接」。
            guard generation == startedGeneration else {
                logger.notice("刷新期间 WHOOP 已被断开，刷新失败的结果作废，按未连接处理")
                throw WhoopError.missingCredentials
            }
            guard Self.isDefinitiveRejection(error) else {
                // 请求未必到达 WHOOP：离线、429、5xx、响应解不出来。
                // 轮换没有发生，本地这个 refresh token 仍然有效 ——
                // 清除它会把一次瞬时故障升级成强制重走 OAuth。
                logger.notice(
                    "WHOOP 令牌刷新遇到瞬时故障，保留令牌等待下次重试：\(String(describing: error), privacy: .public)"
                )
                throw error
            }
            // 服务端明确拒绝了这次刷新，说明轮换确实发生过或凭据已作废，重试没有意义。
            logger.error(
                "WHOOP 拒绝了令牌刷新，清除令牌并要求重新授权：\(String(describing: error), privacy: .public)"
            )
            needsReauthorization = true
            forgetTokens()
            throw WhoopError.needsReauthorization
        }
    }

    /// Keychain 里有没有 client ID。「没有」只认 `missingCredentials`；读取真的失败（锁屏）照抛，不当成未连接。
    private func hasClientID() throws -> Bool {
        do {
            _ = try credentials.clientID()
            return true
        } catch WhoopError.missingCredentials {
            return false
        }
    }

    /// 当前令牌：先看进程内副本，没有才读 Keychain 并留下。
    ///
    /// 从 Keychain 读到令牌、却没有 client ID：上次断开没删干净（`removeAll` 逐项删，client ID 删掉了、令牌那一项没删成）。
    /// 这是「未连接」——不用这份残留令牌（隐私政策：断开即删除手机上的 WHOOP 凭据），再删一次，抛 `missingCredentials`。
    /// 只在读 Keychain 时查（进程内副本命中时不多读一次）；client ID 与令牌同一可访问性，读得到令牌就读得到 client ID。
    private func storedTokens() throws -> WhoopTokens? {
        if let cachedTokens { return cachedTokens }
        guard let tokens = try credentials.tokens() else { return nil }
        guard try hasClientID() else {
            logger.notice("Keychain 里有残留的 WHOOP 令牌而没有 client ID（上次断开没删干净），按未连接处理并再删一次")
            try? credentials.removeAll()
            throw WhoopError.missingCredentials
        }
        cachedTokens = tokens
        return tokens
    }

    /// 写 Keychain；写成功才换副本，保持与 Keychain 一致（写失败时两边都还是旧值）。
    private func persist(_ tokens: WhoopTokens) throws {
        try credentials.save(tokens)
        cachedTokens = tokens
    }

    /// A token the keychain could not delete (it was locked) stays there: this process no longer uses it (every caller sets
    /// `needsReauthorization` first), and the next launch's refresh with it is rejected and clears it again.
    private func forgetTokens() {
        cachedTokens = nil
        do {
            try credentials.clearTokens()
        } catch {
            logger.error("Could not delete the WHOOP tokens from the keychain; the next launch retries: \(String(describing: error), privacy: .public)")
        }
    }

    /// 只有令牌端点回 400（invalid_request / invalid_grant）或 401 才算服务端明确拒绝。
    /// 其余一律当瞬时故障处理 —— 判据是「服务端是否确实处理了这次请求」。
    private static func isDefinitiveRejection(_ error: any Error) -> Bool {
        guard case WhoopError.http(let status) = error else { return false }
        return status == 400 || status == 401
    }

    private func requestTokens(fields: [String: String]) async throws -> WhoopTokens {
        guard let endpoint = Self.tokenEndpoint else { throw WhoopError.http(status: -1) }
        let issuedAt = now()
        let (data, response) = try await transport.postForm(url: endpoint, fields: fields)
        // 令牌端点的 429 与数据端点同一种错误（阶段 5 C 线）：调用方据此退避，而不是当成「被拒」；它不是明确拒绝，令牌照留。
        if response.statusCode == 429 {
            throw WhoopError.rateLimited(resetAfter: RateLimitHeaders(response: response).rateLimitWait)
        }
        guard response.statusCode == 200 else {
            throw WhoopError.http(status: response.statusCode)
        }
        do {
            return try JSONDecoder().decode(TokenResponse.self, from: data).tokens(issuedAt: issuedAt)
        } catch {
            throw WhoopError.decoding(String(describing: error))
        }
    }
}
