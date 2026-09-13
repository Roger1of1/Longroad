import Foundation

/// 数据端点的网络抽象。
public protocol APITransport: Sendable {
    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionAPITransport: APITransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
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
}

extension WhoopSession: AccessTokenProviding {}
