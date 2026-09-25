import Foundation

/// 一个 HealthKit 数据来源（`HKSource`）加上它背后的设备。
///
/// 实地核对 1（2026-09-24，`docs/field-validation.md` 第 5b 项）：真机上 iPhone 与 Apple Watch 自己记录的样本，来源 bundle id **都是**
/// `com.apple.health.<设备 UUID>`，单看 bundle id 分不出是哪台设备。设备要从该来源的一条样本上读：`productType` =
/// `HKSample.sourceRevision.productType`（如 `iPhone17,1`、`Watch7,5`），`deviceModel` = `HKSample.device?.model`（`iPhone` / `Watch`）。
/// 查询层（`HealthKitQuerying.sources(forQuantity:)`）只对 Apple 设备来源（`SourceAllowlist.isAppleDeviceBundle`）探一条样本并按 bundle id
/// 缓存——一个 `com.apple.health.<UUID>` 来源就是一台设备，型号不会变；第三方 app 与 WHOOP 的来源不探，两个字段为 nil。
/// 两个字段都是 nil 的 Apple 设备来源（探不到样本）认不出设备，不进任何量（`SourceAllowlist.classify`）。
public struct SourceDescriptor: Sendable, Hashable {
    public let bundleIdentifier: String
    public let name: String
    /// 产生样本的设备型号标识（`HKSourceRevision.productType`）；没探或探不到为 nil。
    public let productType: String?
    /// 样本上 `HKDevice.model`（Apple 的写法：iPhone 为 `iPhone`、手表为 `Watch`）；没探、探不到或样本不带设备为 nil。
    public let deviceModel: String?

    public init(bundleIdentifier: String, name: String, productType: String? = nil, deviceModel: String? = nil) {
        self.bundleIdentifier = bundleIdentifier
        self.name = name
        self.productType = productType
        self.deviceModel = deviceModel
    }
}
