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

    // 规格 4.3 / 阶段 2 计划 R-1-1：WHOOP 周期从主睡眠入睡开始，recovery 属周期首，
    // 所以清晨结算的对象是 `start` 最大的那个周期 —— 今早这个进行中的周期。
    // `limit=2` 保留：WHOOP 没有承诺排列方向，两条一起拿再按 start 挑。
    //
    // 第二波 D 组删了无人调用的 `WhoopAPI.latestCycle()`（它就是 `CycleSelection.latest(in: recentCycles())`，
    // 编排器直接这样用）。下面几条改成对真实页做同一组合：解码 → 挑选，期望不变。
    // 原先的「最新周期取 limit=2」与 `recentCyclesReturnsWholePage` 的 limit 断言重复，随之删。

    private func latestCycle(_ api: WhoopAPI) async throws -> CycleRecord? {
        CycleSelection.latest(in: try await api.recentCycles())
    }

    @Test(
        "清晨挑中进行中周期而不是刚闭合的周期，升序降序都挑中同一条",
        arguments: [WhoopFixtures.morningCyclePageDescending, WhoopFixtures.morningCyclePageAscending]
    )
    func latestCyclePicksOpenCycleIgnoringRecordOrder(page: Data) async throws {
        let (api, _) = api([(page, 200, [:])])
        let cycle = try #require(await latestCycle(api))
        // 93851 是今早（昨夜入睡）开的进行中周期，93850 是前夜到昨夜那个已闭合周期
        #expect(cycle.cycleID == CycleID("93851"))
        #expect(cycle.isOpen == true)
    }

    @Test(
        "全部已闭合时挑 start 最大的那条，与排列顺序无关",
        arguments: [WhoopFixtures.twoClosedCyclePageDescending, WhoopFixtures.twoClosedCyclePageAscending]
    )
    func latestCyclePicksLatestStartWhenAllClosed(page: Data) async throws {
        let (api, _) = api([(page, 200, [:])])
        let cycle = try #require(await latestCycle(api))
        // 93849 是前天到昨天，93850 是昨天到今天
        #expect(cycle.cycleID == CycleID("93850"))
    }

    @Test("全部进行中时同样挑 start 最大的那条")
    func latestCyclePicksLatestStartWhenAllOpen() async throws {
        let (api, _) = api([(WhoopFixtures.allOpenCyclePage, 200, [:])])
        let cycle = try #require(await latestCycle(api))
        #expect(cycle.cycleID == CycleID("93852"))
    }

    @Test("空页返回 nil")
    func latestCycleReturnsNilOnEmptyPage() async throws {
        let (api, _) = api([(WhoopFixtures.emptyCyclePage, 200, [:])])
        #expect(try await latestCycle(api) == nil)
    }

    @Test("recentCycles 原样返回 limit=2 那一页的两条记录，不挑选、不重排")
    func recentCyclesReturnsWholePage() async throws {
        let (api, transport) = api([(WhoopFixtures.morningCyclePageDescending, 200, [:])])
        let cycles = try await api.recentCycles()
        // 降序页：进行中的 93851 在前，刚闭合的 93850 在后，原样保留。
        #expect(cycles.map(\.cycleID) == [CycleID("93851"), CycleID("93850")])
        #expect(cycles.map(\.isOpen) == [true, false])
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.absoluteString.contains("limit=2"))
    }
}
