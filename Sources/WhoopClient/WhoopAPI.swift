import Foundation
import os
import VitalsCore

/// WHOOP API v2 的只读客户端。
///
/// 速率限制 100 次/分、10,000 次/天；本 app 每日预算 ≤12 次，首次回填 90 天约 16 次。
/// 来源：https://developer.whoop.com/docs/developing/rate-limiting
public struct WhoopAPI: Sendable {
    public static let baseURL = URL(string: "https://api.prod.whoop.com/developer")
    /// WHOOP 分页每页上限。实现细节，不对外公开。
    static let maxPageSize = 25
    /// 防止分页失控的硬上限（90 天回填约需 4 页/资源）。实现细节，不对外公开。
    static let maxPages = 40

    private let tokenProvider: any AccessTokenProviding
    private let transport: any APITransport
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "whoop-api")

    public init(tokenProvider: any AccessTokenProviding, transport: any APITransport = URLSessionAPITransport()) {
        self.tokenProvider = tokenProvider
        self.transport = transport
    }

    // MARK: - 公开端点

    /// 最近一个**已闭合**的周期。取今日 recovery 的官方路径的第一步。
    ///
    /// 不能用 `limit=1` 取首条：清晨结算时 WHOOP 已经开好了今天这个进行中的周期
    /// （`end == nil`），它对应的那一觉今晚才会发生，拿它去算行为窗口必然落空。
    /// 因此取 `limit=2`，再按 `isOpen == false` 明确挑选 `start` 最大的那条 ——
    /// 不依赖 WHOOP 的返回顺序。全是开放周期时返回 nil。
    public func latestClosedCycle() async throws -> CycleRecord? {
        let page: Page<CycleDTO> = try await fetchPage(
            path: "/v2/cycle", queryItems: [URLQueryItem(name: "limit", value: "2")]
        )
        let cycle = CycleSelection.latestClosed(in: page.records.map { $0.toRecord() })
        if cycle == nil {
            logger.notice("最近 \(page.records.count, privacy: .public) 个周期全部处于进行中，没有可结算的已闭合周期")
        }
        return cycle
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

    public func workouts(start: Date, end: Date?) async throws -> [WorkoutRecord] {
        try await fetchAll(path: "/v2/activity/workout", start: start, end: end) { (dto: WorkoutDTO) in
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
        var items = [
            URLQueryItem(name: "limit", value: String(Self.maxPageSize)),
            URLQueryItem(name: "start", value: Self.isoString(from: start)),
        ]
        if let end {
            items.append(URLQueryItem(name: "end", value: Self.isoString(from: end)))
        }

        var results: [Record] = []
        var nextToken: String?
        var pageCount = 0

        repeat {
            var pageItems = items
            if let nextToken {
                pageItems.append(URLQueryItem(name: "nextToken", value: nextToken))
            }
            let page: Page<DTO> = try await fetchPage(path: path, queryItems: pageItems)
            results.append(contentsOf: page.records.map(transform))
            nextToken = page.nextToken
            pageCount += 1
            if pageCount >= Self.maxPages {
                logger.error("分页超过 \(Self.maxPages) 页，提前停止 path=\(path, privacy: .public)")
                break
            }
        } while nextToken != nil

        return results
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
        let (data, response) = try await transport.get(url: url, bearer: token)

        switch response.statusCode {
        case 200:
            break
        case 404:
            throw WhoopError.notFound
        case 401:
            throw WhoopError.needsReauthorization
        case 429:
            let reset = response.value(forHTTPHeaderField: "X-RateLimit-Reset")
                .flatMap(TimeInterval.init) ?? 60
            throw WhoopError.rateLimited(resetAfter: reset)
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
