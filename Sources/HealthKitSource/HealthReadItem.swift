import Foundation
import ModelEngine
import VitalsCore

/// 本 app 向 HealthKit 申请读取的全部类型——授权页的唯一来源（阶段 7 Task 4，裁定 R-P7-G1）。
///
/// 之前读权限分在两处（档案三项在 `HealthKitProfileReader`、场景与结算读的在 app 的观察者适配器），加一个读项要记得改两处，
/// 还要记得补 `NSHealthShareUsageDescription`。现在：
/// - 授权页申请的集合 = `requested(for:)` 映射成 HealthKit 类型（`objectTypes(for:)`，`#if canImport(HealthKit)`）；
/// - 测试钉住：每个 `HealthQuantity` / `HealthCategory` 都在表里（查询层能查的就一定申请过）、每个读项的用途在
///  `App/InfoPlist.xcstrings` 的两种语言里都有一句（`HealthReadRegistryTests`）。
///
/// # 生殖健康三类（阶段 7 Task 34，裁定 R-P7-I4；撤回 R-P7-G1 的推迟）
///
/// `contraceptive`、`pregnancy`、`lactation` 的受众是 `.femaleProfile`：首启那张授权页时性别未知（性别本身要先读），组合根读到女性档案后
/// 在前台再申请一次（`additions(for: .female)` 就是这三项；HealthKit 只为还没决定过的类型弹页）。读出来只在本机用：
/// `HealthKitSource.reproductiveStatus(from:to:)`（不过来源白名单）→ 引擎的周期模型（`ReproductiveStatusCoverage`），不落库、不进导出与诊断。
public enum HealthReadItem: String, Sendable, CaseIterable {
    // MARK: 档案（特征类型与月经记录）
    case biologicalSex
    case dateOfBirth
    /// 轮椅使用（阶段 7 Task 4，裁定 R-P7-33）：读一次进档案事实，T7 的身体年龄才用。
    case wheelchairUse
    case menstrualFlow

    // MARK: 睡眠与锻炼
    case sleepAnalysis
    case workout

    // MARK: 数量
    case stepCount
    case appleStandTime
    case walkingSpeed
    case vo2Max
    case restingHeartRate
    case heartRate
    case walkingHeartRateAverage
    case heartRateRecoveryOneMinute
    case pushCount
    /// 收缩压读数（2026-10-08，规格 4.2、6.3：只进身体年龄）：任何来源，`HealthQuerying.systolicBloodPressureSamples` 单独查，
    /// 不在 `HealthQuantity` 里（那张表的量走手表来源白名单）。Apple Watch 的血压提示事件（iOS 26.2 的类型）同 RMSSD 不在表里：
    /// 本系统有它时由 `objectTypes(for:nightSource:)` 另加。
    case bloodPressureSystolic

    // MARK: Apple 夜间来源（阶段 7 车道 I Task 30；只在夜间来源为 Apple Watch 时申请）
    case heartRateVariabilitySDNN
    case respiratoryRate
    case oxygenSaturation
    case appleSleepingWristTemperature
    case activeEnergyBurned
    case physicalEffort

    // MARK: 生殖健康（阶段 7 Task 34；只对女性档案申请）
    case contraceptive
    case pregnancy
    case lactation

    /// 向谁申请。车道 I 的六项只对夜间来源为 Apple Watch 的档案申请；生殖健康三类只对女性档案（类型注释）；其余是 `everyone`。
    /// RMSSD（iOS 27 的类型）与血压提示事件（iOS 26.2）不在表里：本系统有它们时由 `objectTypes(for:nightSource:)` 另加，没有就不申请。
    public var audience: HealthReadAudience {
        switch self {
        case .biologicalSex, .dateOfBirth, .wheelchairUse, .menstrualFlow, .sleepAnalysis, .workout,
             .stepCount, .appleStandTime, .walkingSpeed, .vo2Max, .restingHeartRate, .heartRate,
             .walkingHeartRateAverage, .heartRateRecoveryOneMinute, .pushCount, .bloodPressureSystolic:
            .everyone
        case .heartRateVariabilitySDNN, .respiratoryRate, .oxygenSaturation, .appleSleepingWristTemperature,
             .activeEnergyBurned, .physicalEffort:
            .appleWatchNights
        case .contraceptive, .pregnancy, .lactation:
            .femaleProfile
        }
    }

    /// 对应的数量类型；不是数量型的为 nil。
    public var quantity: HealthQuantity? {
        HealthQuantity(rawValue: rawValue)
    }

    /// 对应的类别类型（查询层 `HealthCategory` 里有的）；没有的为 nil。
    public var category: HealthCategory? {
        HealthCategory(rawValue: rawValue)
    }

    /// 档案性别为 `sex`、夜间来源为 WHOOP 时要申请的读项，按声明顺序（车道 I 之前的口径）。
    public static func requested(for sex: Sex?) -> [HealthReadItem] {
        requested(for: sex, nightSource: .whoop)
    }

    /// 档案性别为 `sex`、夜间来源为 `nightSource` 时要申请的读项，按声明顺序。
    public static func requested(for sex: Sex?, nightSource: NightSource) -> [HealthReadItem] {
        allCases.filter { $0.audience.includes(sex, nightSource: nightSource) }
    }

    /// 知道性别之后比首启那张授权页（性别未知）多出来的读项：女性档案是生殖健康三类，其余为空。
    public static func additions(for sex: Sex?) -> [HealthReadItem] {
        let initial = Set(requested(for: nil))
        return requested(for: sex).filter { !initial.contains($0) }
    }
}
