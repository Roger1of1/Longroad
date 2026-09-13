import Foundation
import Testing
import VitalsCore
@testable import WhoopClient

private actor StubTransport: APITransport {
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

private struct AlwaysValidSession: AccessTokenProviding {
    func validAccessToken() async throws -> String { "token" }
}

@Suite("WHOOP v2 端点")
struct WhoopAPITests {

    private func api(_ responses: [(Data, Int, [String: String])])
        -> (WhoopAPI, StubTransport) {
        let transport = StubTransport(responses: responses)
        return (WhoopAPI(tokenProvider: AlwaysValidSession(), transport: transport), transport)
    }

    @Test("SCORED 的 recovery 解出全部读数")
    func decodesScoredRecovery() async throws {
        let (api, _) = api([(WhoopFixtures.scoredRecovery, 200, [:])])
        let r = try #require(await api.recovery(forCycle: CycleID("93845")))
        #expect(r.scoreState == .scored)
        #expect(r.userCalibrating == false)
        #expect(r.restingHeartRate == 52)
        #expect(r.hrvRMSSD == 61.5)
        #expect(r.skinTempCelsius == 33.2)
        #expect(r.sleepID == SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"))
    }

    @Test("校准期的 recovery 仍是 SCORED 且带读数")
    func decodesCalibratingRecovery() async throws {
        // user_calibrating 在 score 对象内部，所以校准期不影响 score_state
        let (api, _) = api([(WhoopFixtures.calibratingRecovery, 200, [:])])
        let r = try #require(await api.recovery(forCycle: CycleID("93846")))
        #expect(r.scoreState == .scored)
        #expect(r.userCalibrating == true)
        #expect(r.hrvRMSSD == 58.0)
        #expect(r.isUsableForModelling)
        #expect(!r.isUsableForDetection)
    }

    @Test("PENDING 的 recovery 没有 score 对象")
    func decodesPendingRecovery() async throws {
        let (api, _) = api([(WhoopFixtures.pendingRecovery, 200, [:])])
        let r = try #require(await api.recovery(forCycle: CycleID("93847")))
        #expect(r.scoreState == .pendingScore)
        #expect(r.restingHeartRate == nil)
        #expect(!r.isUsableForModelling)
    }

    @Test("404 表示该周期尚无 recovery，返回 nil 而不抛")
    func notFoundReturnsNil() async throws {
        let (api, _) = api([(Data(), 404, [:])])
        #expect(try await api.recovery(forCycle: CycleID("99999")) == nil)
    }

    @Test("429 抛出带重置时长的限流错误")
    func rateLimitedCarriesReset() async throws {
        let (api, _) = api([(Data(), 429, ["X-RateLimit-Reset": "42"])])
        await #expect(throws: WhoopError.rateLimited(resetAfter: 42)) {
            _ = try await api.recovery(forCycle: CycleID("1"))
        }
    }

    @Test("时区偏移从 +08:00 解成秒")
    func parsesTimezoneOffset() async throws {
        let (api, _) = api([(WhoopFixtures.cyclePage, 200, [:])])
        let cycles = try await api.cycles(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(cycles[0].timezoneOffset == 8 * 3600)
        #expect(cycles[1].timezoneOffset == -5 * 3600)
    }

    @Test("缺失 end 的周期是开放周期")
    func openCycleHasNoEnd() async throws {
        let (api, _) = api([(WhoopFixtures.cyclePage, 200, [:])])
        let cycles = try await api.cycles(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(cycles[0].isOpen == false)
        #expect(cycles[1].isOpen == true)
        #expect(cycles[1].strain == nil)
    }

    @Test("TST 是分期总和减去清醒时间，单位秒")
    func sleepStagesConvertToSeconds() async throws {
        let (api, _) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let sleeps = try await api.sleeps(start: Date(timeIntervalSince1970: 0), end: nil)
        let main = try #require(sleeps.first { !$0.isNap })
        // light 14400 + sws 5400 + rem 6600 = 26400 秒
        #expect(main.totalSleepTime == 26400)
        #expect(main.slowWaveTime == 5400)
        #expect(main.remTime == 6600)
        #expect(main.awakeTime == 1800)
        #expect(main.respiratoryRate == 14.2)
    }

    @Test("sleep_needed 是四个分量之和")
    func sleepNeededSumsComponents() async throws {
        let (api, _) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let sleeps = try await api.sleeps(start: Date(timeIntervalSince1970: 0), end: nil)
        let main = try #require(sleeps.first { !$0.isNap })
        // 27000 + 1200 + 600 + 0 = 28800 秒
        #expect(main.sleepNeeded == 28800)
    }

    @Test("nap 被正确标记")
    func napFlagged() async throws {
        let (api, _) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let sleeps = try await api.sleeps(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(sleeps.filter(\.isNap).count == 1)
        #expect(sleeps.first { $0.isNap }?.sleepNeeded == nil)
    }

    @Test("锻炼区间从 milli 转成秒并按 zone 索引排列")
    func workoutZones() async throws {
        let (api, _) = api([(WhoopFixtures.workoutPage, 200, [:])])
        let workouts = try await api.workouts(start: Date(timeIntervalSince1970: 0), end: nil)
        let w = try #require(workouts.first)
        #expect(w.zoneDurations == [600, 900, 1200, 600, 240, 60])
        #expect(w.source == .whoop)
        #expect(w.strain == 12.4)
    }

    @Test("分页自动跟随 next_token")
    func followsPagination() async throws {
        let (api, transport) = api([
            (WhoopFixtures.cyclePageOne, 200, [:]),
            (WhoopFixtures.cyclePageTwo, 200, [:]),
        ])
        let cycles = try await api.cycles(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(cycles.count == 2)
        let urls = await transport.requestedURLs
        #expect(urls.count == 2)
        #expect(urls[1].absoluteString.contains("nextToken=PAGE2"))
    }

    @Test("请求带 limit=25 与 ISO8601 的 start")
    func requestQueryShape() async throws {
        let (api, transport) = api([(WhoopFixtures.cyclePage, 200, [:])])
        _ = try await api.cycles(start: Date(timeIntervalSince1970: 1_757_000_000), end: nil)
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.absoluteString.hasPrefix("https://api.prod.whoop.com/developer/v2/cycle"))
        #expect(url.absoluteString.contains("limit=25"))
        #expect(url.absoluteString.contains("start="))
    }

    @Test("最新周期取 limit=1 的第一条")
    func latestCycleUsesLimitOne() async throws {
        let (api, transport) = api([(WhoopFixtures.cyclePage, 200, [:])])
        let cycle = try await api.latestCycle()
        #expect(cycle?.cycleID == CycleID("93845"))
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.absoluteString.contains("limit=1"))
    }
}
