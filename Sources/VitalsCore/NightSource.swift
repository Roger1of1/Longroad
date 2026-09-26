import Foundation

/// 夜间生理的来源（阶段 7 车道 I，裁定 R-P7-I1、R-P7-I10）。一个档案同一时间只有一个来源；换来源等同换设备
///（换的那一夜标 `hardwareChanged`、基线重建）。rawValue 是存储契约（档案设置与引擎画像的 JSON），不改名。
public enum NightSource: String, Sendable, Codable, CaseIterable {
    /// WHOOP API v2 的 cycle / sleep / recovery（规格 4.2）。
    case whoop
    /// 夜里也戴着的 Apple Watch：HealthKit 的睡眠分期与夜间生理，经 `AppleNightAssembler` 合成与 WHOOP 同形的记录。
    case appleWatch
}
