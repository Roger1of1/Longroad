import Foundation

/// 已提示过「建议测血压」的那次 Apple Watch 血压提示事件（规格 6.3；App Group 的 `bloodPressurePromptDefaultsKey`，`CanonicalJSON`）。
/// `NotificationCoordinator` 只在更新的事件上再提示一次。记整秒（与通知 id 同一个数）：存日期的话编码按秒取整，带毫秒的事件
/// 解回来可能比原值早，「提过了」就判不成立，每次结算都会再提。
struct BloodPressurePromptMarker: Sendable, Equatable, Codable {
    /// 那次事件结束时刻的整秒（`timeIntervalSince1970` 向下取整）。
    let eventSecond: Int

    /// `date` 的整秒（向下取整）。
    static func second(of date: Date) -> Int {
        Int(date.timeIntervalSince1970.rounded(.down))
    }
}
