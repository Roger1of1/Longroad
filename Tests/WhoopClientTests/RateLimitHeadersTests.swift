import Foundation
import Synchronization
import Testing
@testable import WhoopClient

/// 阶段 5 C 线：WHOOP 的限流头（developer.whoop.com/docs/developing/rate-limiting：429 + `X-RateLimit-Limit` / `-Remaining` /
/// `-Reset`，Reset 是秒数）与 HTTP 标准的 `Retry-After`（RFC 9110 §10.2.3：delta-seconds 或 HTTP-date）。
@Suite("WHOOP 限流头")
struct RateLimitHeadersTests {

    @Test("Retry-After 的秒数形式；X-RateLimit-Reset 秒数；两者都有取大；都没有按 60 s")
    func secondsForms() {
        #expect(RateLimitHeaders(headers: ["Retry-After": "120"]).rateLimitWait == 120)
        #expect(RateLimitHeaders(headers: ["X-RateLimit-Reset": "42"]).rateLimitWait == 42)
        #expect(RateLimitHeaders(headers: ["Retry-After": "30", "X-RateLimit-Reset": "45"]).rateLimitWait == 45)
        #expect(RateLimitHeaders(headers: ["Retry-After": "90", "X-RateLimit-Reset": "45"]).rateLimitWait == 90)
        #expect(RateLimitHeaders(headers: [:]).rateLimitWait == RateLimitHeaders.fallbackWait)
        #expect(RateLimitHeaders(headers: ["Retry-After": "1.5"]).retryAfter == 1.5)
    }

    @Test("Retry-After 的 HTTP-date 形式按响应的 Date 头换算（三种 RFC 9110 格式）；没有 Date 头按没有（不读本机时钟）")
    func httpDateForms() {
        let date = "Sun, 06 Nov 1994 08:49:37 GMT"
        #expect(RateLimitHeaders(headers: ["Retry-After": "Sun, 06 Nov 1994 08:51:37 GMT", "Date": date]).retryAfter == 120)
        // RFC 850 与 asctime（asctime 的个位日期前是两个空格）。
        #expect(RateLimitHeaders(headers: ["Retry-After": "Sunday, 06-Nov-94 08:50:07 GMT", "Date": date]).retryAfter == 30)
        #expect(RateLimitHeaders(headers: ["Retry-After": "Sun Nov  6 08:59:37 1994", "Date": date]).retryAfter == 600)
        // 已经过去的时刻：0（再夹到下限 1 s）。
        let past = RateLimitHeaders(headers: ["Retry-After": "Sun, 06 Nov 1994 08:00:00 GMT", "Date": date])
        #expect(past.retryAfter == 0 && past.rateLimitWait == RateLimitHeaders.minimumWait)
        // 没有 Date 头：HTTP-date 形式无从换算，退回 Reset；Reset 也没有就按 60 s。
        #expect(RateLimitHeaders(headers: ["Retry-After": "Sun, 06 Nov 1994 08:51:37 GMT"]).retryAfter == nil)
        #expect(RateLimitHeaders(headers: ["Retry-After": "Sun, 06 Nov 1994 08:51:37 GMT", "X-RateLimit-Reset": "33"]).rateLimitWait == 33)
    }

    @Test("宽松解析：键不分大小写；列表取第一个数；负数、非数字、坏日期按没有；等待夹在 [1 s, 24 h]")
    func lenientParsing() {
        let lower = RateLimitHeaders(headers: ["retry-after": "15", "x-ratelimit-remaining": "0", "x-ratelimit-reset": "60, 86400"])
        #expect(lower.retryAfter == 15 && lower.remaining == 0 && lower.reset == 60)
        #expect(RateLimitHeaders(headers: ["Retry-After": "-5"]).retryAfter == nil)
        #expect(RateLimitHeaders(headers: ["Retry-After": "soon"]).retryAfter == nil)
        #expect(RateLimitHeaders(headers: ["X-RateLimit-Reset": "1e9"]).reset == nil)
        #expect(RateLimitHeaders(headers: ["X-RateLimit-Reset": "999999999"]).rateLimitWait == RateLimitHeaders.maximumWait)
        #expect(RateLimitHeaders(headers: ["Retry-After": "0"]).rateLimitWait == RateLimitHeaders.minimumWait)
        let limit = RateLimitHeaders(headers: ["X-RateLimit-Limit": "100, 100;window=60, 10000;window=86400"])
        #expect(limit.limit == "100, 100;window=60, 10000;window=86400")
    }

    @Test("从 HTTPURLResponse 取头与从字典取一致")
    func fromResponse() throws {
        let url = try #require(URL(string: "https://api.prod.whoop.com/developer/v2/cycle"))
        let response = try #require(HTTPURLResponse(
            url: url, statusCode: 429, httpVersion: nil,
            headerFields: ["Retry-After": "Sun, 06 Nov 1994 08:49:47 GMT", "Date": "Sun, 06 Nov 1994 08:49:37 GMT", "X-RateLimit-Remaining": "0"]
        ))
        let headers = RateLimitHeaders(response: response)
        #expect(headers.retryAfter == 10 && headers.remaining == 0)
    }
}

/// 记下每个响应的观察者。
private final class RecordingObserver: WhoopResponseObserving {
    let seen = Mutex<[(status: Int, remaining: Int?)]>([])
    func observe(status: Int, rateLimit: RateLimitHeaders) {
        seen.withLock { $0.append((status, rateLimit.remaining)) }
    }
}

private struct StaticToken: AccessTokenProviding {
    func validAccessToken() async throws -> String { "token" }
}

/// 按顺序回放响应的假 transport（每个请求取一个；取完了回 500）。
private actor ReplayTransport: APITransport {
    private var responses: [(Int, [String: String])]
    private(set) var requests = 0

    init(_ responses: [(Int, [String: String])]) { self.responses = responses }

    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
        requests += 1
        let (status, headers) = responses.isEmpty ? (500, [:]) : responses.removeFirst()
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) else {
            throw WhoopError.http(status: -1)
        }
        return (Data(#"{"records":[],"next_token":null}"#.utf8), response)
    }
}

@Suite("WHOOP 客户端：429 的等待与响应观察（阶段 5 C 线）")
struct WhoopAPIRateLimitTests {

    @Test("429 的等待取 Retry-After 与 X-RateLimit-Reset 的大者；每个响应（成功与失败）都交给观察者；客户端自己不重试")
    func rateLimitWaitAndObserver() async throws {
        let observer = RecordingObserver()
        let transport = ReplayTransport([
            (200, ["X-RateLimit-Remaining": "7"]),
            (429, ["Retry-After": "90", "X-RateLimit-Reset": "30", "X-RateLimit-Remaining": "0"]),
            (503, [:]),
        ])
        let api = WhoopAPI(tokenProvider: StaticToken(), transport: transport, observer: observer)
        #expect(try await api.recentCycles().isEmpty)
        await #expect(throws: WhoopError.rateLimited(resetAfter: 90)) { _ = try await api.recentCycles() }
        await #expect(throws: WhoopError.http(status: 503)) { _ = try await api.recentCycles() }
        #expect(await transport.requests == 3, "每次调用恰好一个请求：重试由持有预算的调用方决定")
        let seen = observer.seen.withLock { $0 }
        #expect(seen.map(\.status) == [200, 429, 503])
        #expect(seen.map(\.remaining) == [7, 0, nil])
    }
}
