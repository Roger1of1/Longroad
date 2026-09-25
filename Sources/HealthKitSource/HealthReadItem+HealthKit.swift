#if canImport(HealthKit)
import Foundation
import HealthKit
import ModelEngine

extension HealthReadItem {
    /// 对应的 HealthKit 类型。数量与睡眠复用查询层的映射（`HealthKitQuerying.quantityType` / `categoryType`），不另写一份。
    public var objectType: HKObjectType {
        switch self {
        case .biologicalSex: HKCharacteristicType(.biologicalSex)
        case .dateOfBirth: HKCharacteristicType(.dateOfBirth)
        case .wheelchairUse: HKCharacteristicType(.wheelchairUse)
        case .menstrualFlow: HKCategoryType(.menstrualFlow)
        case .sleepAnalysis: HealthKitQuerying.categoryType(.sleepAnalysis)
        case .workout: HKObjectType.workoutType()
        case .stepCount: HealthKitQuerying.quantityType(.stepCount)
        case .appleStandTime: HealthKitQuerying.quantityType(.appleStandTime)
        case .walkingSpeed: HealthKitQuerying.quantityType(.walkingSpeed)
        case .vo2Max: HealthKitQuerying.quantityType(.vo2Max)
        case .restingHeartRate: HealthKitQuerying.quantityType(.restingHeartRate)
        case .heartRate: HealthKitQuerying.quantityType(.heartRate)
        case .walkingHeartRateAverage: HealthKitQuerying.quantityType(.walkingHeartRateAverage)
        case .heartRateRecoveryOneMinute: HealthKitQuerying.quantityType(.heartRateRecoveryOneMinute)
        case .pushCount: HealthKitQuerying.quantityType(.pushCount)
        }
    }

    /// 档案性别为 `sex` 时授权页要申请的全部读权限（只读，`toShare: []`）。
    public static func objectTypes(for sex: Sex?) -> Set<HKObjectType> {
        Set(requested(for: sex).map(\.objectType))
    }
}
#endif
