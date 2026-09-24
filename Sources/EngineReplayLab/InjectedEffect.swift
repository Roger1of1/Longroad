import Foundation

/// 注入到一个用户生活里的真实效应。空跑的效应列表为空。
public enum InjectedEffect: Sendable, Equatable {
    case acute(AcuteCluster)
    case slow(SlowChange)

    /// 注入开始的夜。
    public var startNight: Int {
        switch self {
        case .acute(let cluster): cluster.startNight
        case .slow(let change): change.startNight
        }
    }

    /// 注入跑里这些夜强制「戴着且打分」：急性簇前后各 3 夜。检出率量的是算法，不是佩戴依从性。
    public var forcedWornNights: ClosedRange<Int>? {
        switch self {
        case .acute(let cluster): (cluster.startNight - 3)...(cluster.lastNight + 3)
        case .slow: nil
        }
    }
}
