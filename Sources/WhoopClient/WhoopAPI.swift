import Foundation
import os
import VitalsCore

/// WHOOP API v2 的只读客户端。
///
/// 速率限制 100 次/分、10,000 次/天，**整个 app 共用**；本 app 每日预算 ≤12 次，首次回填 90 天至多 20 次（单页接口，调用方逐页推进）。
/// 来源：https://developer.whoop.com/docs/developing/rate-limiting
///
/// 每个请求只发一次、不在这里重试（阶段 5 C 线）：重试会让请求数翻倍，要不要、能不能重试由持有预算的调用方决定（Ingestion 的
/// `SettlementCoordinator` 与 `WhoopTrafficGovernor`）。429 的等待取 `Retry-After` 与 `X-RateLimit-Reset` 的大者（`RateLimitHeaders`）；
/// 每个响应的限流头交给注入的 `observer`。
/// The one exception is a 401: the token provider refreshes the access token once and the request is sent once more
/// (`fetchDecoded`), at most one extra data request and one token request each time WHOOP ends a token early.
public struct WhoopAPI: Sendable {
    public static let baseURL = URL(string: "https://api.prod.whoop.com/developer")
    /// WHOOP 分页每页上限。实现细节，不对外公开。
    static let maxPageSize = 25
    /// 防止整段拉齐时分页失控的硬上限（单页接口不受它约束：回填的页数上限在调用方）。实现细节，不对外公开。
    static let maxPages = 40

    private let tokenProvider: any AccessTokenProviding
    private let transport: any APITransport
    private let observer: (any WhoopResponseObserving)?
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-api")

    /// - `observer`：每个响应的状态码与限流头（生产是 `WhoopTrafficGovernor`）；nil = 不观察。
    public init(
        tokenProvider: any AccessTokenProviding, transport: any APITransport = URLSessionAPITransport(),
        observer: (any WhoopResponseObserving)? = nil
    ) {
        self.tokenProvider = tokenProvider
        self.transport = transport
        self.observer = observer
    }

    // MARK: - 公开端点

    /// `/v2/cycle?limit=2` 那一页原样返回，顺序不保证。清晨就是今早这个**进行中**的周期
    /// 加刚闭合的上一个周期；挑选交给 `CycleSelection.latest` / `.previous`（规格 4.3）。
    ///
    /// 编排器要的是整页：结算进行中周期 N 时，「昨天的白天」是 N−1 的，N−1 就在这一页里
    /// （零额外请求，每日预算 ≤12 次不变）。取 `limit=2` 而不是 `limit=1`：WHOOP 没有承诺
    /// `/v2/cycle` 的排列方向，两条一起拿再按 `start` 挑，升序降序都挑中同一条。
    public func recentCycles() async throws -> [CycleRecord] {
        let page: Page<CycleDTO> = try await fetchPage(
            path: "/v2/cycle", queryItems: [URLQueryItem(name: "limit", value: "2")]
        )
        return page.records.map { $0.toRecord() }
    }

    /// 某周期的 recovery。该周期尚无 recovery 时返回 nil（WHOOP 返回 404）。
    public func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        do {
            let dto: RecoveryDTO = try await fetchOne(path: "/v2/cycle/\(cycleID.rawValue)/recovery")
            return dto.toRecord()
        } catch WhoopError.notFound {
            return nil
        }
    }

    public func cycles(start: Date, end: Date?) async throws -> [CycleRecord] {
        try await fetchAll(path: "/v2/cycle", start: start, end: end) { (dto: CycleDTO) in
            dto.toRecord()
        }
    }

    public func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        try await fetchAll(path: "/v2/activity/sleep", start: start, end: end) { (dto: SleepDTO) in
            dto.toRecord()
        }
    }

    /// `/v2/activity/workout` 在 `[start, end)` 内的全部锻炼（逐页跟随 `next_token`，至多 `maxPages` 页）。日常结算拉周期起点 − 48 h
    /// 之后的那一段，通常一页。
    public func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] {
        try await fetchAll(path: "/v2/activity/workout", start: start, end: end) { (dto: WorkoutDTO) in
            dto.toRecord()
        }
    }

    // MARK: - 单页（规格 11.3 首次启动回填：一次调用只发一个请求，游标由调用方持久化）

    /// `/v2/cycle` 的一页：`[start, end)` 内的周期，`limit` = 25（WHOOP 上限）；`nextToken` 传上一页交回的游标，nil 取第一页。
    /// 不跟随下一页——回填在限流或 BG 窗口到期时要停在页边界上，下次触发拿存下的游标接着拉。
    public func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
        try await page(path: "/v2/cycle", start: start, end: end, nextToken: nextToken) { (dto: CycleDTO) in
            dto.toRecord()
        }
    }

    /// `/v2/activity/sleep` 的一页（含小睡）。其余同 `cyclePage`。
    public func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
        try await page(path: "/v2/activity/sleep", start: start, end: end, nextToken: nextToken) { (dto: SleepDTO) in
            dto.toRecord()
        }
    }

    /// `/v2/recovery` 集合接口的一页（WHOOP 按关联睡眠的开始时刻降序排列）。回填按时间范围拉 recovery，
    /// 不逐周期调 `/v2/cycle/{id}/recovery`：90 天逐周期是 90 次请求，按范围 4 页。其余同 `cyclePage`。
    public func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
        try await page(path: "/v2/recovery", start: start, end: end, nextToken: nextToken) { (dto: RecoveryDTO) in
            dto.toRecord()
        }
    }

    /// `/v2/activity/workout` 的一页（首次启动回填，阶段 4 收口加锻炼一类）。其余同 `cyclePage`。
    public func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
        try await page(path: "/v2/activity/workout", start: start, end: end, nextToken: nextToken) { (dto: WorkoutDTO) in
            dto.toRecord()
        }
    }

    // MARK: - 私有

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601WithFractionalSeconds
        return decoder
    }()

    /// ISO8601DateFormatter 不是 Sendable，不能做共享的 static let；
    /// 改成每次调用都新建一个局部实例，规避并发安全问题。
    private static func isoString(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private func fetchAll<DTO: Decodable, Record: Sendable>(
        path: String, start: Date, end: Date?,
        transform: @Sendable (DTO) -> Record
    ) async throws -> [Record] {
        var results: [Record] = []
        var nextToken: String?
        var pageCount = 0

        repeat {
            let page = try await page(path: path, start: start, end: end, nextToken: nextToken, transform: transform)
            results.append(contentsOf: page.records)
            nextToken = page.nextToken
            pageCount += 1
            if pageCount >= Self.maxPages {
                logger.error("分页超过 \(Self.maxPages) 页，提前停止 path=\(path, privacy: .public)")
                break
            }
        } while nextToken != nil

        return results
    }

    /// 一页：`limit` → `start` → `end`（有才带）→ `nextToken`（有才带），与整段拉齐时每一页的查询项逐项相同。
    private func page<DTO: Decodable, Record: Sendable>(
        path: String, start: Date, end: Date?, nextToken: String?,
        transform: @Sendable (DTO) -> Record
    ) async throws -> WhoopPage<Record> {
        var items = [
            URLQueryItem(name: "limit", value: String(Self.maxPageSize)),
            URLQueryItem(name: "start", value: Self.isoString(from: start)),
        ]
        if let end {
            items.append(URLQueryItem(name: "end", value: Self.isoString(from: end)))
        }
        if let nextToken {
            items.append(URLQueryItem(name: "nextToken", value: nextToken))
        }
        let page: Page<DTO> = try await fetchPage(path: path, queryItems: items)
        return WhoopPage(records: page.records.map(transform), nextToken: page.nextToken)
    }

    private func fetchPage<DTO: Decodable>(
        path: String, queryItems: [URLQueryItem]
    ) async throws -> Page<DTO> {
        try await fetchDecoded(path: path, queryItems: queryItems)
    }

    private func fetchOne<DTO: Decodable>(path: String) async throws -> DTO {
        try await fetchDecoded(path: path, queryItems: [])
    }

    private func fetchDecoded<T: Decodable>(
        path: String, queryItems: [URLQueryItem]
    ) async throws -> T {
        guard let base = Self.baseURL,
              var components = URLComponents(
                url: base.appending(path: path), resolvingAgainstBaseURL: false
              ) else {
            throw WhoopError.http(status: -1)
        }
        if !queryItems.isEmpty { components.queryItems = queryItems }
        guard let url = components.url else { throw WhoopError.http(status: -1) }

        let token = try await tokenProvider.validAccessToken()
        var (data, response) = try await transport.get(url: url, bearer: token)
        var rateLimit = RateLimitHeaders(response: response)
        observer?.observe(status: response.statusCode, rateLimit: rateLimit)
        if response.statusCode == 401 {
            // The one retry here (29 October 2026; the type comment's rule is about budgeted retries): WHOOP can end an access
            // token before the local expiry, and every request until then would fail. Refresh once (a rejected refresh throws
            // `needsReauthorization`) and send the request once more; a second 401 with the fresh token is `needsReauthorization`.
            let refreshed = try await tokenProvider.refreshedAccessToken(rejecting: token)
            (data, response) = try await transport.get(url: url, bearer: refreshed)
            rateLimit = RateLimitHeaders(response: response)
            observer?.observe(status: response.statusCode, rateLimit: rateLimit)
            if response.statusCode == 401 {
                // The fresh token is rejected too (31 October 2026): latch it in the session, so later calls send nothing until
                // the user reconnects, instead of a request, a refresh that rotates the refresh token and a request each time.
                await tokenProvider.rejectedAfterRefresh(refreshed)
            }
        }

        switch response.statusCode {
        case 200:
            break
        case 404:
            throw WhoopError.notFound
        case 401:
            throw WhoopError.needsReauthorization
        case 429:
            throw WhoopError.rateLimited(resetAfter: rateLimit.rateLimitWait)
        default:
            throw WhoopError.http(status: response.statusCode)
        }

        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw WhoopError.decoding(String(describing: error))
        }
    }
}

extension JSONDecoder.DateDecodingStrategy {
    /// WHOOP 的时间戳带毫秒，标准 .iso8601 解不了。
    static var iso8601WithFractionalSeconds: Self {
        .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = withFraction.date(from: raw) { return date }
            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            if let date = plain.date(from: raw) { return date }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "无法解析时间戳 \(raw)")
            )
        }
    }
}
