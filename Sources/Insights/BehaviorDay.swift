import Foundation

/// 行为关联的一行（计划 Task 25「每日行为与结局的中立表」）：一个行为日的二值行为（键 = 行为 id，`BehaviorKey.rawValue`；回放实验室另加
/// 自己的零效应行为）、次夜 / 次晨的结局（模型单位：HRV 与睡眠 RHR 为 d_t——ln 与 bpm，睡眠时长为分钟，感觉为 1–5 分）与两个协变量。
/// 行为或结局缺键 = 不知道：那一对在这一天不进回归（没答 journal 的日子不当「否」）。
public struct BehaviorDay: Sendable, Equatable {
    public let day: LocalDay
    public let behaviors: [String: Bool]
    public let outcomes: [AssociationOutcome: Double]
    public let isRestDay: Bool
    /// 这一天的负荷（次夜的「前一白天负荷」）。
    public let load: Double?
    /// 前一天的负荷（「训练特别重」本身就是这一天的负荷，它的回归改调前一天的，见 `BehaviorAssociationRunner`）。
    public let loadDayBefore: Double?

    public init(
        day: LocalDay, behaviors: [String: Bool], outcomes: [AssociationOutcome: Double], isRestDay: Bool, load: Double?,
        loadDayBefore: Double?
    ) {
        self.day = day
        self.behaviors = behaviors
        self.outcomes = outcomes
        self.isRestDay = isRestDay
        self.load = load
        self.loadDayBefore = loadDayBefore
    }
}
