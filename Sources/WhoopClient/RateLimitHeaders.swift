import Foundation

/// WHOOP 响应里的限流信息（阶段 5 C 线）。
///
/// WHOOP 的限额是**整个 app 共用**的 100 次 / 分、10,000 次 / 天，超了回 429（developer.whoop.com/docs/developing/rate-limiting，
/// 2026-09-24 取得）。文档列出三个响应头：`X-RateLimit-Limit`（当前限额与窗口，如 `100, 100;window=60, 10000;window=86400`）、
/// `X-RateLimit-Remaining`（窗口内还能发几次）、`X-RateLimit-Reset`（距 Remaining 重置还要多少**秒**）。文档没提 `Retry-After`，
/// 但它是 HTTP 的标准做法（RFC 9110 §10.2.3：delta-seconds 或 HTTP-date），网关或以后的版本可能给，两种形式都认。
///
/// - `Retry-After` 的 HTTP-date 形式按响应自己的 `Date` 头换算成秒（两者都是服务端时钟，不受本机时钟偏差影响，也不读本机时钟）；
///   没有 `Date` 头时这一项按没有处理（退回 `X-RateLimit-Reset` 或缺省）。
/// - 429 该等多久（`rateLimitWait`）：两项都有取大（都是服务端要求的下限）；夹在 [1 s, 24 h]（坏头不会把 app 永久锁死）；都没有按 60 s
///  （分钟窗口的长度）。
/// 解析宽松：头里是列表（`"60, 86400"`）取第一个数；负数、非数字按没有。
public struct RateLimitHeaders: Sendable, Equatable {
    /// 两项都没有时 429 的等待（分钟窗口的长度）。
    public static let fallbackWait: TimeInterval = 60
    /// 等待的上限：日窗口的长度。
    public static let maximumWait: TimeInterval = 86_400
    /// 等待的下限。
    public static let minimumWait: TimeInterval = 1

    /// `Retry-After` 换算成的秒数。
    public let retryAfter: TimeInterval?
    /// `X-RateLimit-Reset`（秒）。
    public let reset: TimeInterval?
    /// `X-RateLimit-Remaining`。
    public let remaining: Int?
    /// `X-RateLimit-Limit` 原样（诊断用，只含限额与窗口）。
    public let limit: String?

    public init(retryAfter: TimeInterval?, reset: TimeInterval?, remaining: Int?, limit: String?) {
        self.retryAfter = retryAfter
        self.reset = reset
        self.remaining = remaining
        self.limit = limit
    }

    /// 从响应头取（`value(forHTTPHeaderField:)` 不分大小写）。
    public init(response: HTTPURLResponse) {
        self.init(field: { response.value(forHTTPHeaderField: $0) })
    }

    /// 从头字典取（键不分大小写；测试与令牌端点用）。
    public init(headers: [String: String]) {
        let lowered = Dictionary(headers.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })
        self.init(field: { lowered[$0.lowercased()] })
    }

    private init(field: (String) -> String?) {
        retryAfter = field("Retry-After").flatMap { Self.parseRetryAfter($0, responseDate: field("Date")) }
        reset = field("X-RateLimit-Reset").flatMap(Self.parseSeconds)
        remaining = field("X-RateLimit-Remaining").flatMap(Self.parseSeconds).map { Int($0) }
        limit = field("X-RateLimit-Limit").map { String($0.prefix(Self.limitLength)) }
    }

    /// `X-RateLimit-Limit` 原样保留的最大字符数（诊断包里只要限额与窗口）。
    static let limitLength = 80

    /// 429 该等多久（见类型注释）。
    public var rateLimitWait: TimeInterval {
        let candidates = [retryAfter, reset].compactMap { $0 }
        guard let wait = candidates.max() else { return Self.fallbackWait }
        return min(Self.maximumWait, max(Self.minimumWait, wait))
    }

    // MARK: - 解析

    /// `Retry-After`：delta-seconds，或 HTTP-date（相对 `responseDate`，见类型注释）。
    static func parseRetryAfter(_ value: String, responseDate: String?) -> TimeInterval? {
        if let seconds = parseSeconds(value) { return seconds }
        guard let target = parseHTTPDate(value), let reference = responseDate.flatMap(parseHTTPDate) else { return nil }
        return max(0, target.timeIntervalSince(reference))
    }

    /// 非负的秒数（整数或小数）；列表取第一项。
    static func parseSeconds(_ value: String) -> TimeInterval? {
        let first = value.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        guard !first.isEmpty, first.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              let seconds = TimeInterval(first), seconds.isFinite, seconds >= 0 else { return nil }
        return seconds
    }

    /// HTTP-date（RFC 9110 §5.6.7）：IMF-fixdate（`Sun, 06 Nov 1994 08:49:37 GMT`），以及接收方必须认的两种旧式——RFC 850
    ///（`Sunday, 06-Nov-94 08:49:37 GMT`）与 asctime（`Sun Nov  6 08:49:37 1994`）。一律 GMT。
    static func parseHTTPDate(_ value: String) -> Date? {
        let normalized = value.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        for format in ["EEE, dd MMM yyyy HH:mm:ss zzz", "EEEE, dd-MMM-yy HH:mm:ss zzz", "EEE MMM d HH:mm:ss yyyy"] {
            // `DateFormatter` 不是 Sendable：每次新建，不做共享的静态实例。
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "GMT")
            formatter.dateFormat = format
            if let date = formatter.date(from: normalized) { return date }
        }
        return nil
    }
}
