#if canImport(HealthKit)
import Foundation
import HealthKit
import ModelEngine
import VitalsCore

extension HealthReadItem {
    /// 对应的 HealthKit 类型。数量与类别（睡眠、生殖健康三类）复用查询层的映射（`HealthKitQuerying.quantityType` / `categoryType`），不另写一份。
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
        case .heartRateVariabilitySDNN: HealthKitQuerying.quantityType(.heartRateVariabilitySDNN)
        case .respiratoryRate: HealthKitQuerying.quantityType(.respiratoryRate)
        case .oxygenSaturation: HealthKitQuerying.quantityType(.oxygenSaturation)
        case .appleSleepingWristTemperature: HealthKitQuerying.quantityType(.appleSleepingWristTemperature)
        case .activeEnergyBurned: HealthKitQuerying.quantityType(.activeEnergyBurned)
        case .physicalEffort: HealthKitQuerying.quantityType(.physicalEffort)
        case .contraceptive: HealthKitQuerying.categoryType(.contraceptive)
        case .pregnancy: HealthKitQuerying.categoryType(.pregnancy)
        case .lactation: HealthKitQuerying.categoryType(.lactation)
        }
    }

    /// 档案性别为 `sex`、夜间来源为 WHOOP 时授权页要申请的全部读权限（只读，`toShare: []`）。
    public static func objectTypes(for sex: Sex?) -> Set<HKObjectType> {
        objectTypes(for: sex, nightSource: .whoop)
    }

    /// 同上，按夜间来源；Apple Watch 来源且本系统有 RMSSD 类型时另加它（车道 I Task 30，R-P7-I12）。
    public static func objectTypes(for sex: Sex?, nightSource: NightSource) -> Set<HKObjectType> {
        var types = Set(requested(for: sex, nightSource: nightSource).map(\.objectType))
        if nightSource == .appleWatch, let rmssd = HealthKitQuerying.rmssdType {
            types.insert(rmssd)
        }
        return types
    }
}
#endif
