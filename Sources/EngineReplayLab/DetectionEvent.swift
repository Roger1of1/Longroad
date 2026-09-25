import Foundation
import ModelEngine

/// 反事实变体产出的一条发现（长期层或行为层）。
public struct DetectionEvent: Sendable, Equatable {
    public let row: Int
    public let night: Int
    public let key: FeatureKey
    /// 长期层的方向；行为层恒为 false（只报朝坏方向）。
    public let isImprovement: Bool

    public init(row: Int, night: Int, key: FeatureKey, isImprovement: Bool) {
        self.row = row
        self.night = night
        self.key = key
        self.isImprovement = isImprovement
    }

    /// 某类慢变化对应通道上的事件所在的夜。
    static func nights(for kind: EffectOutcome.Kind, in events: [DetectionEvent]) -> [Int] {
        switch kind {
        case .vo2MaxDecline:
            events.filter { $0.key == .vo2Max && !$0.isImprovement }.map(\.night)
        case .stepsDecline:
            events.filter { $0.key == .steps }.map(\.night)
        case .sleepIrregularity:
            events.filter { $0.key == .sleepOnsetShift }.map(\.night)
        case .restingHeartRateRise:
            events.filter { $0.key == .sleepRHR && !$0.isImprovement }.map(\.night)
        case .hrvDecline, .hrvFastDecline:
            events.filter { $0.key == .lnRMSSD && !$0.isImprovement }.map(\.night)
        case .hrvRise:
            events.filter { $0.key == .lnRMSSD && $0.isImprovement }.map(\.night)
        case .infection, .vaccine:
            []
        }
    }
}
