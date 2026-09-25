#if DEBUG
import Foundation
import WhoopClient

/// UI 测试的撤销授权网络（裁定 R-P6-17）：不发请求，按 WHOOP 的成功应答（204）回。
struct StubRevokeTransport: APIDeleteTransport {
    func delete(url: URL, bearer: String) async throws -> HTTPURLResponse {
        guard let response = HTTPURLResponse(url: url, statusCode: 204, httpVersion: "HTTP/1.1", headerFields: nil) else {
            throw WhoopError.http(status: -1)
        }
        return response
    }
}
#endif
