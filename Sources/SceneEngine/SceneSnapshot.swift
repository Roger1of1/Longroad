import Foundation

/// 一次合成的快照（规格 10.6「刷新」：条目预先算好）：基参数 + 当日天气时刻表 + 会话姿态时刻表 + 晚间条目 + 年龄行收回时刻。
/// 主 app 进程写、widget 进程读（Task 10 `SceneSnapshotRecord`），两边都用 `SceneTimelineBuilder` 展开成条目。
public struct SceneSnapshot: Sendable, Equatable, Codable {
    /// `SceneComposer.compose` 在 `generatedAt` 的结果。
    public let base: SceneParameters
    public let generatedAt: Date
    /// 当日天气转换（Task 6 `WeatherForecaster.timeline`），按 `at` 升序；`base.sketch` 含 `emptySky` 时不生效（天空保持空白）。
    public let weatherTimeline: [WeatherTransition]
    /// 会话中的读 / 走交替段，非会话为空。
    public let postureTimeline: [PostureInterval]
    /// 20:00 晚间动作条目时刻（阶段 3 字幕为空：条目时刻仍放，展开时与前一条无差别则被去重）。
    public let eveningEntryAt: Date?
    /// 年龄行显示到何时（点小人后 3 秒收回）；nil = 不显示。
    public let ageLineUntil: Date?

    public init(
        base: SceneParameters,
        generatedAt: Date,
        weatherTimeline: [WeatherTransition],
        postureTimeline: [PostureInterval],
        eveningEntryAt: Date?,
        ageLineUntil: Date?
    ) {
        self.base = base
        self.generatedAt = generatedAt
        self.weatherTimeline = weatherTimeline
        self.postureTimeline = postureTimeline
        self.eveningEntryAt = eveningEntryAt
        self.ageLineUntil = ageLineUntil
    }
}
