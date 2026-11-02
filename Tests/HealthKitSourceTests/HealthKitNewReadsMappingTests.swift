#if canImport(HealthKit)
import Foundation
import HealthKit
import Testing
import VitalsCore
@testable import HealthKitSource

/// 阶段 7 Task 4 里依赖 HealthKit 类型的纯映射：锻炼元数据、活动类别查表、轮椅使用、读项到 HealthKit 类型、累计 / 离散的分派。
/// 真实查询要 `HKHealthStore`，单测够不到；这些映射抽成了静态函数，在 macOS 上用 HealthKit 的值类型直接核。
@Suite("HealthKit 新读项的映射")
struct HealthKitNewReadsMappingTests {

    @Test("锻炼：METs 与气温元数据读出（°F 样本换 °C，换算交给 HealthKit 的单位系统）")
    func workoutMetadataIsRead() throws {
        let metadata: [String: Any] = [
            HKMetadataKeyAverageMETs: HKQuantity(unit: HealthKitQuerying.metsUnit, doubleValue: 7.4),
            HKMetadataKeyWeatherTemperature: HKQuantity(unit: .degreeFahrenheit(), doubleValue: 86),
        ]
        #expect(HealthKitQuerying.averageMETs(metadata: metadata) == 7.4)
        let celsius = try #require(HealthKitQuerying.weatherTemperatureCelsius(metadata: metadata))
        #expect(abs(celsius - 30) < 1e-9)
        let metric: [String: Any] = [HKMetadataKeyWeatherTemperature: HKQuantity(unit: .degreeCelsius(), doubleValue: 31.5)]
        #expect(HealthKitQuerying.weatherTemperatureCelsius(metadata: metric) == 31.5)
    }

    @Test("锻炼元数据：没有键、值不是数量、单位不相容（第三方写错）一律 nil，不抛 Objective-C 异常")
    func malformedWorkoutMetadataIsNil() {
        #expect(HealthKitQuerying.averageMETs(metadata: nil) == nil)
        #expect(HealthKitQuerying.weatherTemperatureCelsius(metadata: [:]) == nil)
        let wrong: [String: Any] = [
            HKMetadataKeyAverageMETs: HKQuantity(unit: .count(), doubleValue: 7),
            HKMetadataKeyWeatherTemperature: "30 °C",
        ]
        #expect(HealthKitQuerying.averageMETs(metadata: wrong) == nil)
        #expect(HealthKitQuerying.weatherTemperatureCelsius(metadata: wrong) == nil)
    }

    @Test("锻炼：activityKind 查表与计划一致；穷举 HKWorkoutActivityType 的取值范围，表外（含新类型）落 other")
    func activityKindTableIsExhaustive() {
        let expected: [HKWorkoutActivityType: WorkoutActivityKind] = [
            .walking: .ambulatory, .running: .ambulatory, .hiking: .ambulatory, .stairClimbing: .ambulatory, .stairs: .ambulatory,
            .cycling: .nonAmbulatory, .handCycling: .nonAmbulatory, .swimming: .nonAmbulatory, .rowing: .nonAmbulatory,
            .elliptical: .nonAmbulatory, .crossCountrySkiing: .nonAmbulatory, .downhillSkiing: .nonAmbulatory,
            .wheelchairWalkPace: .wheelchair, .wheelchairRunPace: .wheelchair,
            .yoga: .lowIntensity, .flexibility: .lowIntensity,
        ]
        #expect(WorkoutActivityKindTable.kinds == expected)
        // HealthKit 目前的取值在 1…84 与 3000（other）附近；多扫一段覆盖以后新加的类型。
        for raw in UInt(0)...UInt(3_100) {
            guard let type = HKWorkoutActivityType(rawValue: raw) else { continue }
            #expect(WorkoutActivityKindTable.kind(of: type) == (expected[type] ?? .other), "rawValue \(raw)")
        }
        #expect(WorkoutActivityKindTable.kind(of: .other) == .other)
        #expect(WorkoutActivityKindTable.kind(of: .golf) == .other)
    }

    @Test("轮椅使用：是 → true、否 → false、未设置 → nil（没填不等于不用轮椅）")
    func wheelchairUseMapping() {
        #expect(HealthKitProfileReader.usesWheelchair(from: .yes) == true)
        #expect(HealthKitProfileReader.usesWheelchair(from: .no) == false)
        #expect(HealthKitProfileReader.usesWheelchair(from: .notSet) == nil)
    }

    @Test("读项 → HealthKit 类型：一项一个、互不重复；授权集合含轮椅使用、步行心率、心率恢复与推动次数")
    func readItemsMapToDistinctHealthKitTypes() {
        let types = HealthReadItem.allCases.map(\.objectType)
        #expect(Set(types).count == HealthReadItem.allCases.count)
        let requested = HealthReadItem.objectTypes(for: nil, nightSource: .appleWatch)
        // 车道 I T34：生殖健康三项只对女性档案申请（受众 `.femaleProfile`），没有性别时不在授权集合里。
        let femaleOnly = HealthReadItem.allCases.filter { $0.audience == .femaleProfile }.count
        let rmssd = HealthKitQuerying.rmssdType == nil ? 0 : 1
        #expect(femaleOnly == 3)
        #expect(requested.count == HealthReadItem.allCases.count - femaleOnly + rmssd)
        #expect(HealthReadItem.objectTypes(for: .female, nightSource: .appleWatch).count == HealthReadItem.allCases.count + rmssd)
        #expect(HealthReadItem.objectTypes(for: nil).count == HealthReadItem.requested(for: nil).count)
        // AgeEngine 3.7.0 (Roger, 2 November 2026): neither blood pressure type is requested any more, for any profile or source.
        let hypertension = HKObjectType.categoryType(forIdentifier: HKCategoryTypeIdentifier(rawValue: "HKCategoryTypeIdentifierHypertensionEvent"))
        for types in [requested, HealthReadItem.objectTypes(for: .female, nightSource: .appleWatch), HealthReadItem.objectTypes(for: .male)] {
            #expect(!types.contains(HKQuantityType(.bloodPressureSystolic)))
            if let hypertension { #expect(!types.contains(hypertension)) }
        }
        #expect(requested.contains(HKCharacteristicType(.wheelchairUse)))
        #expect(requested.contains(HKQuantityType(.walkingHeartRateAverage)))
        #expect(requested.contains(HKQuantityType(.heartRateRecoveryOneMinute)))
        #expect(requested.contains(HKQuantityType(.pushCount)))
        for item in HealthReadItem.allCases {
            if let quantity = item.quantity { #expect(item.objectType == HealthKitQuerying.quantityType(quantity)) }
        }
    }

    @Test("累计 / 离散的分派与 HealthKit 自己的 aggregationStyle 一致（推动次数求和，步行心率、心率恢复求均值），单位与类型相容")
    func aggregationMatchesHealthKit() {
        for quantity in HealthQuantity.allCases {
            let type = HealthKitQuerying.quantityType(quantity)
            #expect(HealthKitQuerying.isCumulative(quantity) == (type.aggregationStyle == .cumulative), "\(quantity)")
            #expect(type.is(compatibleWith: HealthKitQuerying.unit(quantity)), "\(quantity)")
        }
    }
}
#endif
