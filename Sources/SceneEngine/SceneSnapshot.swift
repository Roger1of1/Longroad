import Foundation

/// 一次合成的快照（规格 10.6「刷新」：条目预先算好）：基参数 + 当日天气时刻表 + 会话姿态时刻表 + 晚间条目 + 年龄行收回时刻。
/// 主 app 进程写、widget 进程读（Task 10 `SceneSnapshotRecord`），两边都用 `SceneTimelineBuilder` 展开成条目。
///
/// 3.3.0（阶段 4b Task 16）：加 `eveningSubtitle`——20:00 晚间条目起的字幕行（动作引擎的 B / C 晚间动作、A / D / E 的 20:00 清空）。
/// 解码手写：旧快照（3.2.0 及之前，没有这个键）解出 nil，展开与 3.2.0 逐位相同；编码仍是合成的（nil 不写键），新旧同形。
public struct SceneSnapshot: Sendable, Equatable, Codable {
    /// `SceneComposer.compose` 在 `generatedAt` 的结果。
    public let base: SceneParameters
    public let generatedAt: Date
    /// 当日天气转换（Task 6 `WeatherForecaster.timeline`），按 `at` 升序；`base.sketch` 含 `emptySky` 时不生效（天空保持空白）。
    public let weatherTimeline: [WeatherTransition]
    /// 会话中的读 / 走交替段，非会话为空。
    public let postureTimeline: [PostureInterval]
    /// 20:00 晚间动作条目时刻（规格 10.6「20:00 晚间动作条目」；当地钟面 20:00）。
    public let eveningEntryAt: Date?
    /// 年龄行显示到何时（点小人后 3 秒收回）；nil = 不显示。
    public let ageLineUntil: Date?
    /// `eveningEntryAt` 起的字幕行（阶段 4b Task 16，规格 8.3「晚间动作由组件 timeline 在 20:00 再渲染一次」）：
    /// nil = 沿用 `base.subtitle`（旧快照、系统状态句在显示时、没有动作决定）；"" = 20:00 起清空；其余 = 20:00 起换成这句。
    public let eveningSubtitle: String?

    /// `eveningSubtitle` **不给缺省值**：逐字段复制快照的地方（WidgetCore 的年龄行两处）在编译期就必须带上它——给缺省会静默丢字段
    ///（阶段 4b 计划附录 B 第 2 条）。
    public init(
        base: SceneParameters,
        generatedAt: Date,
        weatherTimeline: [WeatherTransition],
        postureTimeline: [PostureInterval],
        eveningEntryAt: Date?,
        ageLineUntil: Date?,
        eveningSubtitle: String?
    ) {
        self.base = base
        self.generatedAt = generatedAt
        self.weatherTimeline = weatherTimeline
        self.postureTimeline = postureTimeline
        self.eveningEntryAt = eveningEntryAt
        self.ageLineUntil = ageLineUntil
        self.eveningSubtitle = eveningSubtitle
    }

    /// 手写解码：可选键一律 `decodeIfPresent`（旧快照没有 `eveningSubtitle`），其余键与合成的一致。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        base = try container.decode(SceneParameters.self, forKey: .base)
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        weatherTimeline = try container.decode([WeatherTransition].self, forKey: .weatherTimeline)
        postureTimeline = try container.decode([PostureInterval].self, forKey: .postureTimeline)
        eveningEntryAt = try container.decodeIfPresent(Date.self, forKey: .eveningEntryAt)
        ageLineUntil = try container.decodeIfPresent(Date.self, forKey: .ageLineUntil)
        eveningSubtitle = try container.decodeIfPresent(String.self, forKey: .eveningSubtitle)
    }
}
