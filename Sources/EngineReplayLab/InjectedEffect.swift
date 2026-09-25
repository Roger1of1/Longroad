import Foundation

/// 注入到一个用户生活里的真实效应。空跑的效应列表为空。
public enum InjectedEffect: Sendable, Equatable {
    case acute(AcuteCluster)
    case slow(SlowChange)
    /// 高原行（阶段 7 Task 2 的 `.altitudeTrips` 场景）：不是要检出的效应，是要量「会不会被当成生病」的真实生活扰动。
    case altitude(AltitudeTrip)
    /// WHOOP 睡眠 RHR 读数阶跃（阶段 7 Task 2 的 `.whoopStep` 场景）：测量的系统差，不是生理变化。
    case whoopStep(WhoopStepChange)

    /// 注入开始的夜。
    public var startNight: Int {
        switch self {
        case .acute(let cluster): cluster.startNight
        case .slow(let change): change.startNight
        case .altitude(let trip): trip.nights.lowerBound
        case .whoopStep(let step): step.startNight
        }
    }

    /// 注入跑里这些夜强制「戴着且打分」：急性簇前后各 3 夜。检出率量的是算法，不是佩戴依从性。
    public var forcedWornNights: ClosedRange<Int>? {
        switch self {
        case .acute(let cluster): (cluster.startNight - 3)...(cluster.lastNight + 3)
        case .slow, .altitude, .whoopStep: nil
        }
    }
}
