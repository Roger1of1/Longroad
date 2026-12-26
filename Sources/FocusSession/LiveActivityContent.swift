import Foundation

/// Live Activity 的内容状态（规格 10.5「Live Activity」）：纯值、`Hashable`（ActivityKit 内容状态要求），本包不 import ActivityKit。
///
/// - 读段中：`current` = 读段、`next` = 走动段、`staleDate` = 读段结束——视图在 `isStale` 时改画走动姿态与走动段进度，
///   不需要 app 醒来更新；走动段中 `current` = 走动段、`next` = 下一读段、`staleDate` = 走动段结束（同一规则：过期就画 `next`）。
/// - 运动会话：`current` = 运动段（到 4 h 兜底）、`next` nil。
/// - 结束后：`isEnded`、`costSentence`（成本算出后才有）、`awaitingRating = selfRating == nil`；收尾状态保留 15 分钟。
///   Since 3.3.0 `costSentence` holds how long the session was ("You focused for 1h 35m", `FocusCostCalculator.sentence`) and nothing about what
///   it cost; the name stays because it is the encoded key.
/// - `posture` 是 `SceneEngine.Posture.rawValue`（不 import SceneEngine，计划附录 B 第 1 条），锁屏与灵动岛显示同一姿态。
/// - `upcomingWeather`：未来 3 h 内的天气转换（时刻 + 档位），会话服务从最新场景快照的天气时刻表取（规格 10.3 预报窗的用途，
///   计划附录 B 第 5 条）。
public struct LiveActivityContent: Sendable, Equatable, Codable, Hashable {
    public let current: Segment?
    public let next: Segment?
    public let staleDate: Date?
    public let posture: String
    public let isEnded: Bool
    public let costSentence: String?
    public let awaitingRating: Bool
    public let upcomingWeather: [UpcomingWeather]

    public init(
        current: Segment?,
        next: Segment?,
        staleDate: Date?,
        posture: String,
        isEnded: Bool,
        costSentence: String?,
        awaitingRating: Bool,
        upcomingWeather: [UpcomingWeather]
    ) {
        self.current = current
        self.next = next
        self.staleDate = staleDate
        self.posture = posture
        self.isEnded = isEnded
        self.costSentence = costSentence
        self.awaitingRating = awaitingRating
        self.upcomingWeather = upcomingWeather
    }
}
