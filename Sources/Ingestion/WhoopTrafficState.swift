import Foundation

/// `WhoopTrafficGovernor` 的持久状态（App Group UserDefaults 的 `"whoop.traffic"`，JSON）：退避闸、轮询记号与诊断计数。
///
/// 只记请求节奏与计数，不含任何健康数据、标识符或令牌；细于「日」的时刻只有闸的截止与上次轮询（诊断包只取它们的「是否在闸内」与
/// 计数，不取时刻）。不进加密备份（设备本地的请求节奏，与 `"whoop.requestBudget"` 同理，裁定 R-P5-C2）。
public struct WhoopTrafficState: Sendable, Equatable, Codable {
    /// 闸为什么关着。
    public enum GateReason: String, Sendable, Equatable, Codable {
        /// WHOOP 回了 429。
        case rateLimited
        /// WHOOP 5xx（原地重试之后仍失败）。
        case serverError
        /// 成功的响应里 `X-RateLimit-Remaining == 0`：下一个请求必然 429，提前闭闸到 Reset。
        case quotaExhausted
    }

    /// 这之前不发任何 WHOOP 请求（结算、追赶、锻炼、回填一样）；nil = 闸开着。
    public var gateUntil: Date?
    public var gateReason: GateReason?
    /// 连续失败（429 / 5xx）次数：指数退避的 n；任何一次成功清零。
    public var consecutiveFailures = 0
    /// 上一次日常结算真的去拉 WHOOP 的时刻（`WhoopPollPolicy` 的间隔从它算）。
    public var lastPollAt: Date?
    /// 上一次拉 WHOOP 锻炼的时刻（`WhoopPollPolicy.workoutsSpacing`）。
    public var lastWorkoutsAt: Date?
    /// 最近一个响应的 `X-RateLimit-Remaining` 与 `X-RateLimit-Limit`（诊断）。
    public var lastRemaining: Int?
    public var limitPolicy: String?

    // MARK: - 累计计数（诊断包）

    public var rateLimitedResponses = 0
    public var serverErrorResponses = 0
    public var inlineRetries = 0
    public var proactiveGates = 0
    /// 闸内被跳过的请求批次（一次结算或一次回填算一次）。
    public var skippedWhileGated = 0
    /// 轮询节制跳过的结算触发。
    public var skippedByPollPolicy = 0
    /// 收到过 429 的当地日（`yyyy-MM-dd`，升序去重，只留最近 `rateLimitedDayLimit` 个）。
    public var rateLimitedDays: [String] = []

    /// `rateLimitedDays` 保留的天数。
    public static let rateLimitedDayLimit = 60

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case gateUntil, gateReason, consecutiveFailures, lastPollAt, lastWorkoutsAt, lastRemaining, limitPolicy
        case rateLimitedResponses, serverErrorResponses, inlineRetries, proactiveGates, skippedWhileGated, skippedByPollPolicy
        case rateLimitedDays
    }

    /// 缺键按初值：以后加字段时旧的 JSON 照样解得开。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        gateUntil = try container.decodeIfPresent(Date.self, forKey: .gateUntil)
        gateReason = try container.decodeIfPresent(GateReason.self, forKey: .gateReason)
        consecutiveFailures = try container.decodeIfPresent(Int.self, forKey: .consecutiveFailures) ?? 0
        lastPollAt = try container.decodeIfPresent(Date.self, forKey: .lastPollAt)
        lastWorkoutsAt = try container.decodeIfPresent(Date.self, forKey: .lastWorkoutsAt)
        lastRemaining = try container.decodeIfPresent(Int.self, forKey: .lastRemaining)
        limitPolicy = try container.decodeIfPresent(String.self, forKey: .limitPolicy)
        rateLimitedResponses = try container.decodeIfPresent(Int.self, forKey: .rateLimitedResponses) ?? 0
        serverErrorResponses = try container.decodeIfPresent(Int.self, forKey: .serverErrorResponses) ?? 0
        inlineRetries = try container.decodeIfPresent(Int.self, forKey: .inlineRetries) ?? 0
        proactiveGates = try container.decodeIfPresent(Int.self, forKey: .proactiveGates) ?? 0
        skippedWhileGated = try container.decodeIfPresent(Int.self, forKey: .skippedWhileGated) ?? 0
        skippedByPollPolicy = try container.decodeIfPresent(Int.self, forKey: .skippedByPollPolicy) ?? 0
        rateLimitedDays = try container.decodeIfPresent([String].self, forKey: .rateLimitedDays) ?? []
    }
}
