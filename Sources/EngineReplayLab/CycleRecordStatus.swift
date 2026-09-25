import Foundation

/// V 表的「记录状态」（阶段 7 Task 1）：男性；女性按有没有周期生理与记不记经期分三类。
/// 激素避孕单列（不论记不记）：没有黄体生理，但有记录者照样把撤退性出血登记为经期——现行引擎据此打 LUTEAL，正是要量的那一格。
/// 自然周期与宫内节育器按记不记分「有记录 / 未记录」。阶段 6 人群没有避孕，只有前三类。
public enum CycleRecordStatus: String, Sendable, CaseIterable, Comparable {
    case male
    case femaleTracked
    case femaleUntracked
    case femaleHormonal

    public static func < (lhs: CycleRecordStatus, rhs: CycleRecordStatus) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }

    public var title: String {
        switch self {
        case .male: "男"
        case .femaleTracked: "女·有记录"
        case .femaleUntracked: "女·未记录"
        case .femaleHormonal: "女·激素避孕"
        }
    }
}
