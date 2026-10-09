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
        .init(identifier: "workoutType", frequency: .immediate),
        // iOS 对 stepCount 的后台交付上限就是 hourly。
        .init(identifier: "stepCount", frequency: .hourly),
        // 阶段 3 Task 12 裁定（规格 11.5 的清单没列它，10.4「延迟的诚实说明」按它的每小时交付估「手机后台 → 组件」的延迟）：
        // 白天心率是活动识别（姿态）的输入，交付到达 → `TriggerHub` 走一次位置 / 姿态刷新；上限同样是 hourly。
        .init(identifier: "heartRate", frequency: .hourly),
    ]

    /// 不再开后台交付的类型（2026-10-08，后端审计）：规格 11.5 原本开着 `vo2Max`（immediate）、`restingHeartRate`（hourly）、
    /// `walkingSpeed`（daily），但这三个量都只在结算（日间 RHR 随日聚合定稿后一次性查，规格 4.4）或年龄周更（VO2 max 60 日均值、步速）
    /// 时现读，交付到了 `TriggerHub` 也没有可做的事——白白把 app 叫醒（静息心率一天最多 24 次）。已装机的人系统里还登记着，
    /// `HealthKitBackgroundDelivery.enable` 每次把它们关掉（重复关无害）。
    public static let retiredIdentifiers: [String] = ["vo2Max", "restingHeartRate", "walkingSpeed"]
}
