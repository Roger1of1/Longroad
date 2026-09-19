import Foundation
import ModelEngine

/// HealthKit 里的用户档案三项：生理性别、生日、经期中位间隔。组合根靠它们合成 `UserProfile`
/// （`UserProfileBuilder`，承接清单第一节第 5 条）。生产实现是 `HealthKitProfileReader`，测试注入假对象。
///
/// 三个方法都只报「读到什么」，不做默认值：性别 `.notSet` / `.other` → nil、生日未填 → nil、
/// 经期起点不足两次 → nil。用默认值冒充是组合根明令禁止的（规格 10.6 首次启动要求用户去健康 app 填）。
public protocol HealthProfileReading: Sendable {
    /// `ModelEngine.Sex`；HealthKit 的 `.notSet` / `.other` → nil。
    func biologicalSex() throws -> Sex?
    /// 生日的年月日；未填 → nil。年份缺失时由 `UserProfileBuilder.ageYears` 判 nil。
    func dateOfBirthComponents() throws -> DateComponents?
    /// 最近 `lookbackDays` 天内 ≥2 次经期起点（`HKMetadataKeyMenstrualCycleStart`）相邻间隔的中位数（天）；
    /// 不足两次 → nil。越界归 nil 是 `UserProfileBuilder` 的事，这里原样给。
    func menstrualCycleLengthDays(lookbackDays: Int) async throws -> Double?
}
