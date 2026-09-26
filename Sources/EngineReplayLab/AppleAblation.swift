import Foundation

/// Apple 口径测量层的消融（阶段 7 车道 I T33c，诊断，引擎不改）：把 Apple 的测量层一样一样换成「理想」，看感染检出从 WHOOP 口径的 66%
/// 掉到 42%（第 23、24 节）到底来自哪一样。每一样只动测量、不动随机数的取法（`AppleReadingModel` 每夜照样取 12 个数），所以各消融与
/// 原 Apple 口径逐夜成对。
public enum AppleAblation: String, Sendable, CaseIterable, Hashable {
    /// 原 Apple 口径（`DataVariant.appleWatch`）。
    case baseline
    /// 每夜都戴（戴表率 100%）：量「没戴的夜」的代价。
    case fullWear
    /// 睡眠 RHR 没有逐夜噪声（人内偏移还在，基线吸收得掉）：量 RHR 读数噪声的代价。
    case quietRHR
    /// 呼吸率没有设备噪声：量次要门（呼吸率 z ≥ 2）被噪声冲淡的代价。
    case quietRespiration
    /// 所有机型都有腕温、没有前几夜的空窗：量 SE 没有腕温、次要门少一条腿的代价。
    case wristTemperatureEverywhere
    /// 以上全部：Apple 口径能逼近 WHOOP 的上限。
    case all

    var fullWear: Bool { self == .fullWear || self == .all }
    var quietRHR: Bool { self == .quietRHR || self == .all }
    var quietRespiration: Bool { self == .quietRespiration || self == .all }
    var wristTemperatureEverywhere: Bool { self == .wristTemperatureEverywhere || self == .all }

    /// 报告里的名字。
    public var title: String {
        switch self {
        case .baseline: "只戴 Apple Watch（原口径）"
        case .fullWear: "+ 每夜都戴"
        case .quietRHR: "+ 睡眠 RHR 无噪声"
        case .quietRespiration: "+ 呼吸率无噪声"
        case .wristTemperatureEverywhere: "+ 各机型都有腕温"
        case .all: "+ 以上全部"
        }
    }

    /// 对应的数据口径。
    public var dataVariant: ReplayScenario.DataVariant {
        switch self {
        case .baseline: .appleWatch
        case .fullWear: .appleWatchFullWear
        case .quietRHR: .appleWatchQuietRHR
        case .quietRespiration: .appleWatchQuietRespiration
        case .wristTemperatureEverywhere: .appleWatchWristTemperatureEverywhere
        case .all: .appleWatchAllIdeal
        }
    }
}
