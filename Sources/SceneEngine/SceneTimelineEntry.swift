import Foundation

/// 组件 timeline 的一条：从 `date` 起画 `parameters`；`showsAgeLine` 只在点小人后的 3 秒窗内为真（规格 10.2 / 10.6）。
public struct SceneTimelineEntry: Sendable, Equatable, Codable {
    public let date: Date
    public let parameters: SceneParameters
    public let showsAgeLine: Bool

    public init(date: Date, parameters: SceneParameters, showsAgeLine: Bool) {
        self.date = date
        self.parameters = parameters
        self.showsAgeLine = showsAgeLine
    }
}
