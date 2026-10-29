import Foundation

/// `DELETE` 请求的网络抽象（撤销授权，`WhoopAccessRevoker`）。与 `APITransport`（只读 GET）分开，数据读取的实现与测试不受影响。
public protocol APIDeleteTransport: Sendable {
    func delete(url: URL, bearer: String) async throws -> HTTPURLResponse
}

/// 默认实现：URLSession（`WhoopURLSession.shared`, no URL cache），带请求超时（撤销是尽力而为，不能让挂住的请求拖住断开）。
public struct URLSessionAPIDeleteTransport: APIDeleteTransport {
    private let session: URLSession
    private let timeout: TimeInterval

    public init(session: URLSession = WhoopURLSession.shared, timeout: TimeInterval) {
        self.session = session
        self.timeout = timeout
    }

    public func delete(url: URL, bearer: String) async throws -> HTTPURLResponse {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WhoopError.http(status: -1)
        }
        return http
    }
}
