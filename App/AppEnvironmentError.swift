import Foundation

/// 组合根自己的失败原因。存储侧的错误（App Group 容器拿不到）由 `VitalsStoreLocationError` 表达。
enum AppEnvironmentError: Error, Sendable, Equatable {
    /// `UserDefaults(suiteName:)` 返回 nil：App Group entitlement 缺失或标识符配错。
    case appGroupDefaultsUnavailable(identifier: String)
}
