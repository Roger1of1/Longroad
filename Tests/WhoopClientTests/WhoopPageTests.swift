import Foundation
import Testing
import VitalsCore
@testable import WhoopClient

private actor PageTransport: APITransport {
    private(set) var requestedURLs: [URL] = []
    private var responses: [(Data, Int, [String: String])]

    init(responses: [(Data, Int, [String: String])]) {
        self.responses = responses
    }

    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
        requestedURLs.append(url)
        guard !responses.isEmpty else { throw WhoopError.http(status: 500) }
        let (data, status, headers) = responses.removeFirst()
        guard let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: nil, headerFields: headers
        ) else { throw WhoopError.http(status: status) }
        return (data, response)
    }
}

private struct FixedToken: AccessTokenProviding {
    func validAccessToken() async throws -> String { "token" }
}

/// 规格 11.3 首次启动回填的单页接口：一次调用只发一个请求，游标原样进出（调用方持久化，限流后接着拉）。
@Suite("WHOOP v2 单页接口（回填）")
struct WhoopPageTests {

    private func api(_ responses: [(Data, Int, [String: String])]) -> (WhoopAPI, PageTransport) {
        let transport = PageTransport(responses: responses)
        return (WhoopAPI(tokenProvider: FixedToken(), transport: transport), transport)
    }

    private static let start = Date(timeIntervalSince1970: 1_780_000_000)
    private static let end = Date(timeIntervalSince1970: 1_787_776_000)

    private static func query(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
    }

    @Test("周期单页：只发一个请求，带 limit=25、start、end，不跟随 next_token，游标原样交回")
    func cyclePageSendsOneRequestAndReturnsCursor() async throws {
        let (api, transport) = api([(WhoopFixtures.cyclePageOne, 200, [:])])
        let page = try await api.cyclePage(start: Self.start, end: Self.end, nextToken: nil)
        #expect(page.records.map(\.cycleID) == [CycleID("1")])
        #expect(page.nextToken == "PAGE2")
        let urls = await transport.requestedURLs
        #expect(urls.count == 1, "单页接口不自动翻页")
        let url = try #require(urls.first)
        #expect(url.path.hasSuffix("/v2/cycle"))
        let query = Self.query(url)
        #expect(query["limit"] == "25")
        #expect(query["start"] == "2026-05-28T20:26:40.000Z")
        #expect(query["end"] == "2026-08-26T20:26:40.000Z")
        #expect(query["nextToken"] == nil)
    }

    @Test("续拉：传入上一页的游标，请求里带 nextToken，最后一页游标为 nil")
    func cyclePageFollowsGivenCursor() async throws {
        let (api, transport) = api([(WhoopFixtures.cyclePageTwo, 200, [:])])
        let page = try await api.cyclePage(start: Self.start, end: Self.end, nextToken: "PAGE2")
        #expect(page.records.map(\.cycleID) == [CycleID("2")])
        #expect(page.nextToken == nil)
        let url = try #require(await transport.requestedURLs.first)
        #expect(Self.query(url)["nextToken"] == "PAGE2")
    }

    @Test("锻炼单页走 /v2/activity/workout：只发一个请求，带 limit=25、start、end 与传入的游标，下一页游标原样交回")
    func workoutPageSendsOneRequestAndReturnsCursor() async throws {
        let (api, transport) = api([(WhoopFixtures.workoutPage, 200, [:])])
        let page = try await api.workoutPage(start: Self.start, end: Self.end, nextToken: "PREV")
        #expect(page.records.count == 3)
        #expect(page.records.first?.workoutID == WorkoutID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"))
        #expect(page.nextToken == "MTIzOjEyMzEyMw")
        let urls = await transport.requestedURLs
        #expect(urls.count == 1, "单页接口不自动翻页")
        let url = try #require(urls.first)
        #expect(url.path.hasSuffix("/v2/activity/workout"))
        let query = Self.query(url)
        #expect(query["limit"] == "25")
        #expect(query["start"] == "2026-05-28T20:26:40.000Z")
        #expect(query["end"] == "2026-08-26T20:26:40.000Z")
        #expect(query["nextToken"] == "PREV")
    }

    @Test("睡眠单页走 /v2/activity/sleep，小睡照常解出")
    func sleepPageDecodesNaps() async throws {
        let (api, transport) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let page = try await api.sleepPage(start: Self.start, end: Self.end, nextToken: nil)
        #expect(page.records.contains { $0.isNap })
        #expect(page.records.contains { !$0.isNap })
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.path.hasSuffix("/v2/activity/sleep"))
    }

    @Test("recovery 单页走 /v2/recovery（按时间范围，不逐周期），解出 cycle_id 与 sleep_id")
    func recoveryPageUsesCollectionEndpoint() async throws {
        let (api, transport) = api([(WhoopFixtures.recoveryPage, 200, [:])])
        let page = try await api.recoveryPage(start: Self.start, end: Self.end, nextToken: nil)
        #expect(page.records.map(\.cycleID) == [CycleID("93845"), CycleID("93847")])
        #expect(page.records.first?.scoreState == .scored)
        #expect(page.records.last?.scoreState == .pendingScore)
        #expect(page.nextToken == "R2")
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.path.hasSuffix("/v2/recovery"))
        #expect(Self.query(url)["limit"] == "25")
    }

    @Test("单页的 429 照常抛带重置时长的限流错误（回填据此暂停到重置之后）")
    func pageRateLimitCarriesReset() async throws {
        let (api, _) = api([(Data(), 429, ["X-RateLimit-Reset": "37"])])
        await #expect(throws: WhoopError.rateLimited(resetAfter: 37)) {
            _ = try await api.sleepPage(start: Self.start, end: Self.end, nextToken: "S3")
        }
    }
}
