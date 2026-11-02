import Foundation
import ModelEngine

/// HealthKit 里的用户档案三项：生理性别、生日、经期中位间隔。组合根靠它们合成 `UserProfile`
/// （`UserProfileBuilder`，承接清单第一节第 5 条）。生产实现是 `HealthKitProfileReader`，测试注入假对象。
/// 阶段 7 Task 4 另加轮椅使用（不进 `UserProfile`，进档案事实，T7 的身体年龄才用）。
///
/// 方法都只报「读到什么」，不做默认值：性别 `.notSet` / `.other` → nil、生日未填 → nil、
/// 经期起点不足两次 → nil、轮椅使用未设置 → nil。用默认值冒充是组合根明令禁止的（规格 10.6 首次启动要求用户去健康 app 填）；
/// 「未设置按不用轮椅」这类解读在 `UserProfileBuilder.usesWheelchair`，不在这里。
///
/// A read on a locked device throws `HealthSourceError.protectedDataUnavailable` (research HK-1, 1 November 2026), never nil:
/// the lock is not a missing profile, so the caller keeps its last readings and reads again after the unlock.
public protocol HealthProfileReading: Sendable {
    /// `ModelEngine.Sex`；HealthKit 的 `.notSet` / `.other` → nil。
    func biologicalSex() throws -> Sex?
    /// 生日的年月日；未填 → nil。年份缺失时由 `UserProfileBuilder.ageYears` 判 nil。
    func dateOfBirthComponents() throws -> DateComponents?
    /// 最近 `lookbackDays` 天内 ≥2 次经期起点（`HKMetadataKeyMenstrualCycleStart`）相邻间隔的中位数（天）；
    /// 不足两次 → nil。越界归 nil 是 `UserProfileBuilder` 的事，这里原样给。
    func menstrualCycleLengthDays(lookbackDays: Int) async throws -> Double?
    /// 健康 app「健康详细信息」里的轮椅使用：是 → true、否 → false、未设置 → nil。未授权时抛（与性别、生日同一处理）。
    func wheelchairUse() throws -> Bool?
    /// The same reader with its local days in `calendar` (30 October 2026: the composition root rebuilds the reader when the
    /// device's time zone changes). The default returns the reader unchanged, for readers that keep no calendar.
    func adopting(calendar: Calendar) -> any HealthProfileReading
}

extension HealthProfileReading {
    public func adopting(calendar: Calendar) -> any HealthProfileReading { self }
}
