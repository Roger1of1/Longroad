import Foundation

/// 一个来源按规格 4.2 来源表归到哪一类（`SourceAllowlist.classify`）。
public enum SourceCategory: String, Sendable, Hashable, CaseIterable {
    /// Apple 设备来源（`com.apple.health.<UUID>`），样本出自 Apple Watch。
    case appleWatch
    /// Apple 设备来源（`com.apple.health.<UUID>`），样本出自 iPhone 本机。
    case iPhone
    /// Apple 设备来源，但设备既不是 iPhone 也不是手表（iPad、AirPods、Vision Pro……），或探不到样本、认不出设备。不进任何量。
    case otherAppleDevice
    /// 健康 app 自身（`com.apple.Health`）：用户在健康 app 里手动添加的数据，不是传感器读数。不进任何量（规格 4.2 只认手表 / iPhone）。
    case healthApp
    /// WHOOP app（`com.whoop.*`）的写入。
    case whoop
    /// 其它第三方 app。不进任何量——即使它在 iPhone 上用 `HKDevice.local()` 写入（样本的设备看起来就是这台 iPhone）。
    case other
}
