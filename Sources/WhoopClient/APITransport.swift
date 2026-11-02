import Foundation

/// 数据端点的网络抽象。
public protocol APITransport: Sendable {
    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse)
}

/// The URL session of every WHOOP request (data, token and revocation endpoints; the three `URLSession…Transport`
/// defaults). `URLSession.shared` stores responses the server lets it cache in `URLCache.shared`, a file under
/// Library/Caches that "Delete All Data" does not reach, so WHOOP records and token responses could outlive the deletion.
/// This one is ephemeral (no cookie or credential store on disk) and has no URL cache at all.
public enum WhoopURLSession {
    public static let shared: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()
}

public struct URLSessionAPITransport: APITransport {
    private let session: URLSession

    public init(session: URLSession = WhoopURLSession.shared) {
        self.session = session
    }

    public func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WhoopError.http(status: -1)
        }
        return (data, http)
    }
}

/// 令牌提供方。`WhoopSession` 满足它；测试可以传一个常量实现。
public protocol AccessTokenProviding: Sendable {
    func validAccessToken() async throws -> String
    /// A data endpoint answered 401 to `rejected`: a token that can refresh drops it and returns a fresh one
    /// (`WhoopSession.refreshedAccessToken(rejecting:)`); `WhoopAPI` retries the request once with it.
    func refreshedAccessToken(rejecting rejected: String) async throws -> String
    /// The data endpoint answered 401 again to `rejected`, the token `refreshedAccessToken(rejecting:)` had just returned: the
    /// access itself is gone. A provider that can refresh stops handing out tokens until the user reconnects
    /// (`WhoopSession.rejectedAfterRefresh(_:)`).
    func rejectedAfterRefresh(_ rejected: String) async
}

public extension AccessTokenProviding {
    /// A provider that cannot refresh (a constant token in tests): the 401 stands, as `needsReauthorization`.
    func refreshedAccessToken(rejecting rejected: String) async throws -> String {
        throw WhoopError.needsReauthorization
    }

    /// A provider that cannot refresh never gets here (its 401 stands at once): nothing to latch.
    func rejectedAfterRefresh(_ rejected: String) async {}
}

extension WhoopSession: AccessTokenProviding {}
