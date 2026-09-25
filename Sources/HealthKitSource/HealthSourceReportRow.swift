import Foundation

/// 来源诊断的一行（实地核对 1；`HealthKitSource.sourceReport(now:days:)`）：某个量的某个原始来源被归到哪一类、进不进白名单、
/// 它的设备字段，以及近几天里有样本的天数。只有计数与分类，不含健康数值；`source` 已脱敏（`SourceAllowlist.redactedBundle`）。
public struct HealthSourceReportRow: Sendable, Equatable {
    /// 按（量, 原始 bundle id）找近几天的有样本天数。只在 `HealthKitSource` 内部用，不出现在报告里。
    struct Key: Hashable {
        let quantity: HealthQuantity
        let bundleIdentifier: String
    }

    public let quantity: HealthQuantity
    /// 脱敏后的来源写法：`com.apple.health.<device>`、`com.apple.Health`、`com.whoop.iphone`、`(third-party app)`。
    public let source: String
    public let category: SourceCategory
    /// 该类来源进不进这个量的白名单（`SourceAllowlist.isAllowed`）。
    public let isAllowed: Bool
    /// `HKSourceRevision.productType`（如 `Watch7,5`）；只对 Apple 设备来源探，其余为 nil。
    public let productType: String?
    /// `HKDevice.model`（如 `Watch`、`iPhone`）；只对 Apple 设备来源探，其余为 nil。
    public let deviceModel: String?
    /// 近几个当地日里该来源在这个量上有样本的天数；没查（DEBUG 刷新来源时的日志）或查询失败为 nil。
    public let daysWithSamples: Int?

    public init(
        quantity: HealthQuantity, source: String, category: SourceCategory, isAllowed: Bool,
        productType: String?, deviceModel: String?, daysWithSamples: Int?
    ) {
        self.quantity = quantity
        self.source = source
        self.category = category
        self.isAllowed = isAllowed
        self.productType = productType
        self.deviceModel = deviceModel
        self.daysWithSamples = daysWithSamples
    }

    /// 一行日志：`walkingSpeed com.apple.health.<device> productType=iPhone17,1 model=iPhone → iPhone 收 天数=7`。
    public var logLine: String {
        let days = daysWithSamples.map { " 天数=\($0)" } ?? ""
        return "\(quantity.rawValue) \(source) productType=\(productType ?? "—") model=\(deviceModel ?? "—") → "
            + "\(category.rawValue) \(isAllowed ? "收" : "不收")\(days)"
    }
}
