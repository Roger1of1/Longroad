// HealthKit stub (iOS 26 SDK shapes, the subset this repository names) for Linux type-checking.
import Foundation

open class HKObjectType: NSObject, @unchecked Sendable {
    open class func quantityType(forIdentifier identifier: HKQuantityTypeIdentifier) -> HKQuantityType? { nil }
    open class func categoryType(forIdentifier identifier: HKCategoryTypeIdentifier) -> HKCategoryType? { nil }
    open class func characteristicType(forIdentifier identifier: HKCharacteristicTypeIdentifier) -> HKCharacteristicType? { nil }
    open class func workoutType() -> HKWorkoutType { fatalError() }
    open var identifier: String { "" }
}
open class HKSampleType: HKObjectType, @unchecked Sendable {}
open class HKQuantityType: HKSampleType, @unchecked Sendable {
    public convenience init(_ identifier: HKQuantityTypeIdentifier) { self.init() }
    open var aggregationStyle: HKQuantityAggregationStyle { .cumulative }
    open func `is`(compatibleWith unit: HKUnit) -> Bool { true }
}
public enum HKQuantityAggregationStyle: Int, @unchecked Sendable {
    case cumulative = 0, discreteArithmetic = 1, discreteTemporallyWeighted = 2, discreteEquivalentContinuousLevel = 3
}
open class HKCategoryType: HKSampleType, @unchecked Sendable {
    public convenience init(_ identifier: HKCategoryTypeIdentifier) { self.init() }
}
open class HKCharacteristicType: HKObjectType, @unchecked Sendable {
    public convenience init(_ identifier: HKCharacteristicTypeIdentifier) { self.init() }
}
open class HKWorkoutType: HKSampleType, @unchecked Sendable {}

public struct HKQuantityTypeIdentifier: Hashable, RawRepresentable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
}
public struct HKCategoryTypeIdentifier: Hashable, RawRepresentable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
}
public struct HKCharacteristicTypeIdentifier: Hashable, RawRepresentable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
}
// The identifiers the repository names (the bodies and tests read them; build-tests.sh), with the SDK's raw values.
extension HKQuantityTypeIdentifier {
    public static let activeEnergyBurned = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierActiveEnergyBurned")
    public static let appleSleepingWristTemperature = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierAppleSleepingWristTemperature")
    public static let appleStandTime = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierAppleStandTime")
    public static let bloodPressureSystolic = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierBloodPressureSystolic")
    public static let bloodPressureDiastolic = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierBloodPressureDiastolic")
    public static let heartRate = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierHeartRate")
    public static let heartRateRecoveryOneMinute = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierHeartRateRecoveryOneMinute")
    public static let heartRateVariabilitySDNN = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierHeartRateVariabilitySDNN")
    public static let oxygenSaturation = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierOxygenSaturation")
    public static let physicalEffort = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierPhysicalEffort")
    public static let pushCount = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierPushCount")
    public static let respiratoryRate = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierRespiratoryRate")
    public static let restingHeartRate = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierRestingHeartRate")
    public static let stepCount = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierStepCount")
    public static let vo2Max = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierVO2Max")
    public static let walkingHeartRateAverage = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierWalkingHeartRateAverage")
    public static let walkingSpeed = HKQuantityTypeIdentifier("HKQuantityTypeIdentifierWalkingSpeed")
}
extension HKCategoryTypeIdentifier {
    public static let contraceptive = HKCategoryTypeIdentifier("HKCategoryTypeIdentifierContraceptive")
    public static let lactation = HKCategoryTypeIdentifier("HKCategoryTypeIdentifierLactation")
    public static let menstrualFlow = HKCategoryTypeIdentifier("HKCategoryTypeIdentifierMenstrualFlow")
    public static let pregnancy = HKCategoryTypeIdentifier("HKCategoryTypeIdentifierPregnancy")
    public static let sleepAnalysis = HKCategoryTypeIdentifier("HKCategoryTypeIdentifierSleepAnalysis")
}
extension HKCharacteristicTypeIdentifier {
    public static let biologicalSex = HKCharacteristicTypeIdentifier("HKCharacteristicTypeIdentifierBiologicalSex")
    public static let dateOfBirth = HKCharacteristicTypeIdentifier("HKCharacteristicTypeIdentifierDateOfBirth")
    public static let wheelchairUse = HKCharacteristicTypeIdentifier("HKCharacteristicTypeIdentifierWheelchairUse")
}

open class HKObject: NSObject, @unchecked Sendable {
    open var uuid: UUID { UUID() }
    open var metadata: [String: Any]? { nil }
    open var sourceRevision: HKSourceRevision { fatalError() }
    open var device: HKDevice? { nil }
}
open class HKSample: HKObject, @unchecked Sendable {
    open var startDate: Date { Date() }
    open var endDate: Date { Date() }
    open var sampleType: HKSampleType { fatalError() }
}
open class HKQuantitySample: HKSample, @unchecked Sendable {
    public convenience init(type quantityType: HKQuantityType, quantity: HKQuantity, start startDate: Date, end endDate: Date) { self.init() }
    open var quantity: HKQuantity { fatalError() }
    open var quantityType: HKQuantityType { fatalError() }
}
open class HKCategorySample: HKSample, @unchecked Sendable {
    open var value: Int { 0 }
    open var categoryType: HKCategoryType { fatalError() }
}
open class HKWorkout: HKSample, @unchecked Sendable {
    open var workoutActivityType: HKWorkoutActivityType { .other }
    open var duration: TimeInterval { 0 }
    open func statistics(for quantityType: HKQuantityType) -> HKStatistics? { nil }
}
open class HKQuantity: NSObject, @unchecked Sendable {
    public init(unit: HKUnit, doubleValue value: Double) {}
    open func doubleValue(for unit: HKUnit) -> Double { 0 }
    open func `is`(compatibleWith unit: HKUnit) -> Bool { true }
}
open class HKUnit: NSObject, @unchecked Sendable {
    public init(from string: String) {}
    open class func count() -> Self { fatalError() }
    open class func minute() -> Self { fatalError() }
    open class func second() -> Self { fatalError() }
    open class func meter() -> Self { fatalError() }
    open class func meterUnit(with prefix: HKMetricPrefix) -> Self { fatalError() }
    open class func kilocalorie() -> Self { fatalError() }
    open class func percent() -> Self { fatalError() }
    open class func degreeCelsius() -> Self { fatalError() }
    open class func degreeFahrenheit() -> Self { fatalError() }
    open class func millimeterOfMercury() -> Self { fatalError() }
    open class func gramUnit(with prefix: HKMetricPrefix) -> Self { fatalError() }
    open class func literUnit(with prefix: HKMetricPrefix) -> Self { fatalError() }
    open class func secondUnit(with prefix: HKMetricPrefix) -> Self { fatalError() }
    open class func hour() -> Self { fatalError() }
    open class func kilocalories() -> Self { fatalError() }
    open func unitDivided(by unit: HKUnit) -> HKUnit { self }
    open func unitMultiplied(by unit: HKUnit) -> HKUnit { self }
    open func unitRaised(toPower power: Int) -> HKUnit { self }
}
public enum HKMetricPrefix: Int, Sendable { case none, pico, nano, micro, milli, centi, deci, deca, hecto, kilo, mega, giga, tera, femto }

open class HKSource: NSObject, @unchecked Sendable {
    open var name: String { "" }
    open var bundleIdentifier: String { "" }
    open class func `default`() -> HKSource { fatalError() }
}
open class HKSourceRevision: NSObject, @unchecked Sendable {
    open var source: HKSource { fatalError() }
    open var version: String? { nil }
    open var productType: String? { nil }
    open var operatingSystemVersion: OperatingSystemVersion { OperatingSystemVersion(majorVersion: 0, minorVersion: 0, patchVersion: 0) }
}
open class HKDevice: NSObject, @unchecked Sendable {
    open var name: String? { nil }
    open var manufacturer: String? { nil }
    open var model: String? { nil }
    open var hardwareVersion: String? { nil }
    open var softwareVersion: String? { nil }
}

open class HKQuery: NSObject, @unchecked Sendable {
    open class func predicateForSamples(withStart startDate: Date?, end endDate: Date?, options: HKQueryOptions = []) -> NSPredicate { NSPredicate(value: true) }
    open class func predicateForObjects(from sources: Set<HKSource>) -> NSPredicate { NSPredicate(value: true) }
    open class func predicateForObjects(from source: HKSource) -> NSPredicate { NSPredicate(value: true) }
    open class func predicateForObjects(withMetadataKey key: String) -> NSPredicate { NSPredicate(value: true) }
    open class func predicateForObjects(withMetadataKey key: String, allowedValues: [Any]) -> NSPredicate { NSPredicate(value: true) }
    open class func predicateForWorkouts(with workoutActivityType: HKWorkoutActivityType) -> NSPredicate { NSPredicate(value: true) }
    open class func predicateForCategorySamples(with operatorType: NSComparisonPredicate.Operator, value: Int) -> NSPredicate { NSPredicate(value: true) }
}
public struct HKQueryOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let strictStartDate = HKQueryOptions(rawValue: 1)
    public static let strictEndDate = HKQueryOptions(rawValue: 2)
}
public let HKObjectQueryNoLimit: Int = 0
public typealias HKObserverQueryCompletionHandler = () -> Void
open class HKObserverQuery: HKQuery, @unchecked Sendable {
    public init(sampleType: HKSampleType, predicate: NSPredicate?, updateHandler: @escaping @Sendable (HKObserverQuery, @escaping HKObserverQueryCompletionHandler, (any Error)?) -> Void) {}
}
open class HKSampleQuery: HKQuery, @unchecked Sendable {
    public init(sampleType: HKSampleType, predicate: NSPredicate?, limit: Int, sortDescriptors: [NSSortDescriptor]?, resultsHandler: @escaping @Sendable (HKSampleQuery, [HKSample]?, (any Error)?) -> Void) {}
}
open class HKSourceQuery: HKQuery, @unchecked Sendable {
    public init(sampleType: HKSampleType, samplePredicate objectPredicate: NSPredicate?, completionHandler: @escaping @Sendable (HKSourceQuery, Set<HKSource>?, (any Error)?) -> Void) {}
}
open class HKAnchoredObjectQuery: HKQuery, @unchecked Sendable {}
open class HKStatistics: NSObject, @unchecked Sendable {
    open var startDate: Date { Date() }
    open var endDate: Date { Date() }
    open func sumQuantity() -> HKQuantity? { nil }
    open func averageQuantity() -> HKQuantity? { nil }
}
public struct HKStatisticsOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let cumulativeSum = HKStatisticsOptions(rawValue: 16)
    public static let discreteAverage = HKStatisticsOptions(rawValue: 2)
    public static let separateBySource = HKStatisticsOptions(rawValue: 1)
}
open class HKStatisticsQuery: HKQuery, @unchecked Sendable {
    public init(quantityType: HKQuantityType, quantitySamplePredicate: NSPredicate?, options: HKStatisticsOptions = [], completionHandler handler: @escaping @Sendable (HKStatisticsQuery, HKStatistics?, (any Error)?) -> Void) {}
}
open class HKStatisticsCollection: NSObject, @unchecked Sendable {
    open func enumerateStatistics(from startDate: Date, to endDate: Date, with block: (HKStatistics, UnsafeMutablePointer<ObjCBool>) -> Void) {}
}
open class HKStatisticsCollectionQuery: HKQuery, @unchecked Sendable {
    public init(quantityType: HKQuantityType, quantitySamplePredicate: NSPredicate?, options: HKStatisticsOptions = [], anchorDate: Date, intervalComponents: DateComponents) {}
    open var initialResultsHandler: (@Sendable (HKStatisticsCollectionQuery, HKStatisticsCollection?, (any Error)?) -> Void)?
}

public enum HKUpdateFrequency: Int, Sendable { case immediate = 1, hourly, daily, weekly }
public enum HKAuthorizationRequestStatus: Int, Sendable { case unknown = 0, shouldRequest, unnecessary }
public enum HKAuthorizationStatus: Int, Sendable { case notDetermined = 0, sharingDenied, sharingAuthorized }

open class HKHealthStore: NSObject, @unchecked Sendable {
    public override init() {}
    open class func isHealthDataAvailable() -> Bool { false }
    open func execute(_ query: HKQuery) {}
    open func stop(_ query: HKQuery) {}
    open func requestAuthorization(toShare typesToShare: Set<HKSampleType>, read typesToRead: Set<HKObjectType>) async throws {}
    open func statusForAuthorizationRequest(toShare typesToShare: Set<HKSampleType>, read typesToRead: Set<HKObjectType>) async throws -> HKAuthorizationRequestStatus { .unknown }
    open func enableBackgroundDelivery(for type: HKObjectType, frequency: HKUpdateFrequency) async throws {}
    open func disableBackgroundDelivery(for type: HKObjectType) async throws {}
    open func biologicalSex() throws -> HKBiologicalSexObject { fatalError() }
    open func wheelchairUse() throws -> HKWheelchairUseObject { fatalError() }
    open func dateOfBirthComponents() throws -> DateComponents { DateComponents() }
    open func earliestPermittedSampleDate() -> Date { Date() }
    open func authorizationStatus(for type: HKObjectType) -> HKAuthorizationStatus { .notDetermined }
}
open class HKBiologicalSexObject: NSObject, @unchecked Sendable { open var biologicalSex: HKBiologicalSex { .notSet } }
open class HKWheelchairUseObject: NSObject, @unchecked Sendable { open var wheelchairUse: HKWheelchairUse { .notSet } }
public enum HKBiologicalSex: Int, Sendable { case notSet = 0, female, male, other }
public enum HKWheelchairUse: Int, Sendable { case notSet = 0, no, yes }

public struct HKError: CustomNSError, Hashable, Error {
    public enum Code: Int, Sendable, Equatable {
        case errorHealthDataUnavailable = 1, errorHealthDataRestricted, errorInvalidArgument, errorAuthorizationDenied, errorAuthorizationNotDetermined,
             errorDatabaseInaccessible, errorUserCanceled, errorAnotherWorkoutSessionStarted, errorUserExitedWorkoutSession, errorRequiredAuthorizationDenied,
             errorNoData, errorWorkoutActivityNotAllowed, errorDataSizeExceeded, errorBackgroundWorkoutSessionNotAllowed, errorNotPermissibleForGuestUserMode
    }
    public init(_ code: Code) { self.code = code }
    public let code: Code
    public static var errorDomain: String { "com.apple.healthkit" }
    public static let errorDatabaseInaccessible = Code.errorDatabaseInaccessible
    public static let errorNoData = Code.errorNoData
    public static let errorAuthorizationDenied = Code.errorAuthorizationDenied
    public static let errorAuthorizationNotDetermined = Code.errorAuthorizationNotDetermined
}
public let HKErrorDomain: String = "com.apple.healthkit"

public enum HKWorkoutActivityType: UInt, Sendable {
    case americanFootball = 1, archery, australianFootball, badminton, baseball, basketball, bowling, boxing, climbing, cricket, crossTraining, curling,
         cycling, dance, danceInspiredTraining, elliptical, equestrianSports, fencing, fishing, functionalStrengthTraining, golf, gymnastics, handball,
         hiking, hockey, hunting, lacrosse, martialArts, mindAndBody, mixedMetabolicCardioTraining, paddleSports, play, preparationAndRecovery,
         racquetball, rowing, rugby, running, sailing, skatingSports, snowSports, soccer, softball, squash, stairClimbing, surfingSports, swimming,
         tableTennis, tennis, trackAndField, traditionalStrengthTraining, volleyball, walking, waterFitness, waterPolo, waterSports, wrestling, yoga,
         barre, coreTraining, crossCountrySkiing, downhillSkiing, flexibility, highIntensityIntervalTraining, jumpRope, kickboxing, pilates,
         snowboarding, stairs, stepTraining, wheelchairWalkPace, wheelchairRunPace, taiChi, mixedCardio, handCycling, discSports, fitnessGaming,
         cardioDance, socialDance, pickleball, cooldown, swimBikeRun, transition, underwaterDiving
    case other = 3000
}
public struct HKWorkoutZone: Sendable {}
public struct HKWorkoutZoneGroup: Sendable {}

public enum HKCategoryValue: Int, Sendable { case notApplicable = 0 }
public enum HKCategoryValueSleepAnalysis: Int, Sendable {
    case inBed = 0, asleepUnspecified = 1, awake = 2, asleepCore = 3, asleepDeep = 4, asleepREM = 5
    public static var allAsleepValues: Set<HKCategoryValueSleepAnalysis> { [.asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM] }
}
public enum HKCategoryValueMenstrualFlow: Int, Sendable { case unspecified = 1, light, medium, heavy, none }
public enum HKCategoryValueVaginalBleeding: Int, Sendable { case unspecified = 1, light, medium, heavy, none }
public enum HKCategoryValueContraceptive: Int, Sendable { case unspecified = 1, implant, injection, intrauterineDevice, intravaginalRing, oral, patch }

public let HKMetadataKeyMenstrualCycleStart: String = "HKMenstrualCycleStart"
public let HKMetadataKeyTimeZone: String = "HKTimeZone"
public let HKMetadataKeyAverageMETs: String = "HKAverageMETs"
public let HKMetadataKeyWeatherTemperature: String = "HKWeatherTemperature"
