import Foundation

/// 手机端三态活动识别 + 未知（规格 10.4 判定表）。
///
/// 三态互斥，优先级 `.exercising > .walking > .sedentary`；`.unknown` 是最近 15 分钟无心率样本时的独立第四态
///（手表没戴、没同步、未授权），不参与三态的优先级比较。
public enum ActivityState: String, Sendable, Codable, CaseIterable {
    case unknown
    case sedentary
    case walking
    case exercising

    /// 三态互斥的优先级（数值越大越高），供状态机比较「本桶满足条件的最高态」与 `current`。
    var priority: Int {
        switch self {
        case .unknown: 0
        case .sedentary: 1
        case .walking: 2
        case .exercising: 3
        }
    }
}
