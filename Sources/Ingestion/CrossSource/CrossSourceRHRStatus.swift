import Foundation

/// 跨源静息心率的判定结果（规格 4.4 / 12；阶段 4 Task 6，阶段 7 Task 5 改为个人偏移，裁定 R-P7-22）。
/// `CrossSourceRHRCheck.status(days:restarts:)` 给出；`EngineService` 每次运行算一次（`latestCrossSourceStatus()`），状态翻转
///（`state.kind` 或 `unusualOffset` 变了）或每个 ISO 周第一次运行时作为 `crossSourceRHR` 事件的 `detail` 落库（`.sortedKeys`）。
/// 设置端口（`SettingsPort.crossSourceStatus()`）与报告的数据说明读它：状态**可见**，不再是只在推送层起作用的一个布尔。
///
/// # 兼容
///
/// - 旧消费方（`NotificationCoordinator` 的抑制、`ActionSources` 的「设备不一致」）改读 `suppressesRHRAlerts`，语义与旧的
///   `isInconsistent` 相同：为真就抑制睡眠 RHR 相关的推送。`isInconsistent` 留作它的别名。
/// - 阶段 7 之前落的事件（只有 `latestDate`、`recentDifferences`、`isInconsistent`，没有 `state`）解成 `.learning(daysWithDifference: 0)`、
///   `unusualOffset == false`：不抑制（裁定 R-P7-G11）。旧的「不一致」来自固定带 [0, 10]，正是本任务要撤掉的判据（审计第 5 项：
///   人群中心 +10.7 就在上界）；这个回退只在进程重启后、下一次引擎运行之前起作用，下一次运行按全部历史重算。
public struct CrossSourceRHRStatus: Sendable, Equatable, Codable {
    /// 参与判定的最后一个日历日（`CrossSourceRHRDay.date`）；没有任何日子时 nil。
    public let latestDate: String?
    /// 最近 `CrossSourceRHRCheck.runDays` 个日历日的 D_d（Apple 28 日均值 − WHOOP 28 日均值，bpm），时间顺序；
    /// 某天任一源窗内值不足 `minimumPerSource` 个时为 nil。展开的日子不够这么多天时前面补 nil；没有任何日子时为空数组。
    public let recentDifferences: [Double?]
    /// 学习状态（R-P7-22）。
    public let state: CrossSourceRHRState
    /// 学到的偏移落在 `CrossSourceRHRCheck.usualOffsetRange` 之外：提示用户查佩戴或来源，**不抑制**。学习与重学期间恒 false。
    public let unusualOffset: Bool

    public init(latestDate: String?, recentDifferences: [Double?], state: CrossSourceRHRState, unusualOffset: Bool) {
        self.latestDate = latestDate
        self.recentDifferences = recentDifferences
        self.state = state
        self.unusualOffset = unusualOffset
    }

    /// 抑制睡眠 RHR 相关推送（急性红色与睡眠 RHR 的长期发现，规格 12）：仅 `.shifted`。
    public var suppressesRHRAlerts: Bool {
        state.kind == .shifted
    }

    /// 旧名（阶段 4 Task 6）：= `suppressesRHRAlerts`。
    public var isInconsistent: Bool {
        suppressesRHRAlerts
    }

    /// 学到的偏移（bpm）；学习与重学期间 nil。
    public var offset: Double? {
        state.offset
    }

    /// 偏移的带（bpm）；学习与重学期间 nil。
    public var band: ClosedRange<Double>? {
        state.band
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case latestDate, recentDifferences, state, unusualOffset
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        latestDate = try container.decodeIfPresent(String.self, forKey: .latestDate)
        recentDifferences = try container.decode([Double?].self, forKey: .recentDifferences)
        state = try container.decodeIfPresent(CrossSourceRHRState.self, forKey: .state) ?? .learning(daysWithDifference: 0)
        unusualOffset = try container.decodeIfPresent(Bool.self, forKey: .unusualOffset) ?? false
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(latestDate, forKey: .latestDate)
        try container.encode(recentDifferences, forKey: .recentDifferences)
        try container.encode(state, forKey: .state)
        try container.encode(unusualOffset, forKey: .unusualOffset)
    }
}
