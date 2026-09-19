import Foundation

/// 后台交付频率。对应 `HKUpdateFrequency`。
public enum DeliveryFrequency: String, Sendable, Equatable, CaseIterable {
    case immediate
    case hourly
    case daily
    case weekly
}

/// 要注册后台交付的类型及其频率。
///
/// 注意：iOS 对数量型类型有最小频率限制（`stepCount` 上限 hourly）。
/// `sleepAnalysis` 的最小频率官方未文档化，需实机验证 `.immediate` 是否生效
/// （见规格第 18 节实机验证清单）。
public struct BackgroundDeliveryPlan: Sendable {
    public struct Entry: Sendable, Equatable {
        public let identifier: String
        public let frequency: DeliveryFrequency

        public init(identifier: String, frequency: DeliveryFrequency) {
            self.identifier = identifier
            self.frequency = frequency
        }
    }

    public static let entries: [Entry] = [
        // WHOOP 把睡眠写进 Health 发生在其云端打分之后，是"已 SCORED"的强信号。
        .init(identifier: "sleepAnalysis", frequency: .immediate),
        // 稀疏且每条都重要：只在户外走跑徒步 ≥20 分钟时产生。
        .init(identifier: "vo2Max", frequency: .immediate),
        .init(identifier: "workoutType", frequency: .immediate),
        // iOS 对 stepCount 的后台交付上限就是 hourly。
        .init(identifier: "stepCount", frequency: .hourly),
        .init(identifier: "restingHeartRate", frequency: .hourly),
        // 阶段 3 Task 12 裁定（规格 11.5 的清单没列它，10.4「延迟的诚实说明」按它的每小时交付估「手机后台 → 组件」的延迟）：
        // 白天心率是活动识别（姿态）的输入，交付到达 → `TriggerHub` 走一次位置 / 姿态刷新；上限同样是 hourly。
        .init(identifier: "heartRate", frequency: .hourly),
        // 由 iPhone 产生，变化慢。
        .init(identifier: "walkingSpeed", frequency: .daily),
    ]
}
