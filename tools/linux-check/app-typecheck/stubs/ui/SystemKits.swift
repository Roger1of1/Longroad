// Split by build-ui.sh at the `// MODULE:` markers. Signatures follow the iOS 26 SDK for the subset this repository uses.
// MODULE: AppIntents
@_exported import Foundation
@_exported import AppleFoundation
public protocol AppIntent: PersistentlyIdentifiable, Sendable {
    associatedtype PerformResult: IntentResult
    static var title: LocalizedStringResource { get }
    static var description: IntentDescription? { get }
    static var isDiscoverable: Bool { get }
    static var openAppWhenRun: Bool { get }
    static var authenticationPolicy: IntentAuthenticationPolicy { get }
    init()
    func perform() async throws -> PerformResult
}
extension AppIntent {
    public static var description: IntentDescription? { nil }
    public static var isDiscoverable: Bool { true }
    public static var openAppWhenRun: Bool { false }
    public static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }
}
public protocol PersistentlyIdentifiable {}
public protocol SystemIntent: AppIntent {}
public protocol LiveActivityIntent: SystemIntent {}
public protocol ForegroundContinuableIntent: AppIntent {}
public enum IntentAuthenticationPolicy: Sendable { case alwaysAllowed, requiresAuthentication, requiresLocalDeviceAuthentication }
public struct IntentDescription: ExpressibleByStringLiteral, Sendable {
    public init(_ descriptionText: LocalizedStringResource, categoryName: LocalizedStringResource? = nil, searchKeywords: [LocalizedStringResource] = []) {}
    public init(stringLiteral value: String) {}
}
public protocol IntentResult: Sendable {}
public protocol ProvidesDialog: IntentResult {}
public protocol ReturnsValue<Value>: IntentResult { associatedtype Value }
public protocol OpensIntent: IntentResult {}
public struct IntentDialog: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Sendable {
    public init(_ fullDialog: LocalizedStringResource) {}
    public init(stringLiteral value: String) {}
    public init(full: LocalizedStringResource, supporting: LocalizedStringResource) {}
}
public struct _IntentResultValue: IntentResult, ProvidesDialog, Sendable {}
extension IntentResult {
    public static func result() -> Self where Self == _IntentResultValue { _IntentResultValue() }
    public static func result(dialog: IntentDialog) -> Self where Self == _IntentResultValue { _IntentResultValue() }
}
@propertyWrapper public final class IntentParameter<Value>: @unchecked Sendable {
    public var wrappedValue: Value { get { fatalError() } set {} }
    public var projectedValue: IntentParameter<Value> { self }
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil) {}
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil, default defaultValue: Value) {}
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil, default defaultValue: Value, inclusiveRange: (Value, Value)) where Value: Comparable {}
    public init(title: LocalizedStringResource, description: LocalizedStringResource? = nil, inclusiveRange: (Value, Value)) where Value: Comparable {}
    public init<W>(title: LocalizedStringResource, description: LocalizedStringResource? = nil) where Value == W? {}
}
public typealias Parameter = IntentParameter
public enum ShortcutTileColor: Sendable { case red, tangerine, orange, yellow, lime, grayGreen, teal, lightBlue, blue, navy, purple, lightPurple, pink, grayBlue, grayBrown }
public protocol AppShortcutsProvider {
    @AppShortcutsBuilder static var appShortcuts: [AppShortcut] { get }
    static var shortcutTileColor: ShortcutTileColor { get }
    static func updateAppShortcutParameters()
}
extension AppShortcutsProvider {
    public static var shortcutTileColor: ShortcutTileColor { .navy }
    public static func updateAppShortcutParameters() {}
}
@resultBuilder public struct AppShortcutsBuilder {
    public static func buildBlock(_ components: AppShortcut...) -> [AppShortcut] { components }
    public static func buildExpression(_ expression: AppShortcut) -> AppShortcut { expression }
}
public struct AppShortcutPhraseToken: Sendable { public static let applicationName = AppShortcutPhraseToken() }
public struct AppShortcutPhrase<Intent: AppIntent>: ExpressibleByStringInterpolation, Sendable {
    public struct StringInterpolation: StringInterpolationProtocol {
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ literal: String) {}
        public mutating func appendInterpolation(_ token: AppShortcutPhraseToken) {}
    }
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: StringInterpolation) {}
}
public struct AppShortcut: Sendable {
    public init<Intent: AppIntent>(intent: Intent, phrases: [AppShortcutPhrase<Intent>], shortTitle: LocalizedStringResource, systemImageName: String) {}
}
// MODULE: ActivityKit
@_exported import Foundation
public protocol ActivityAttributes: Decodable, Encodable {
    associatedtype ContentState: Decodable & Encodable & Hashable & Sendable
}
public enum ActivityState: Sendable, Equatable { case active, ended, dismissed, stale, pending }
public struct ActivityUIDismissalPolicy: Sendable {
    public static let `default` = ActivityUIDismissalPolicy()
    public static let immediate = ActivityUIDismissalPolicy()
    public static func after(_ date: Date) -> ActivityUIDismissalPolicy { ActivityUIDismissalPolicy() }
}
public struct ActivityContent<State: Decodable & Encodable & Hashable & Sendable>: Sendable, Equatable, Hashable {
    public init(state: State, staleDate: Date?, relevanceScore: Double = 0) { self.state = state; self.staleDate = staleDate; self.relevanceScore = relevanceScore }
    public var state: State
    public var staleDate: Date?
    public var relevanceScore: Double
}
public enum PushType: Sendable, Equatable { case token }
public final class Activity<Attributes: ActivityAttributes>: Identifiable, @unchecked Sendable {
    public var id: String { "" }
    public var attributes: Attributes { fatalError() }
    public var content: ActivityContent<Attributes.ContentState> { fatalError() }
    public var activityState: ActivityState { .active }
    public static var activities: [Activity<Attributes>] { [] }
    public static func request(attributes: Attributes, content: ActivityContent<Attributes.ContentState>, pushType: PushType? = nil) throws -> Activity<Attributes> { fatalError() }
    public func update(_ content: ActivityContent<Attributes.ContentState>) async {}
    public func update(_ content: ActivityContent<Attributes.ContentState>, alertConfiguration: AlertConfiguration?) async {}
    public func end(_ content: ActivityContent<Attributes.ContentState>?, dismissalPolicy: ActivityUIDismissalPolicy = .default) async {}
    public var activityStateUpdates: AsyncStream<ActivityState> { fatalError() }
    public var contentUpdates: AsyncStream<ActivityContent<Attributes.ContentState>> { fatalError() }
    public static var activityUpdates: AsyncStream<Activity<Attributes>> { fatalError() }
}
public struct AlertConfiguration: Sendable {}
public struct ActivityAuthorizationInfo: Sendable {
    public init() {}
    public var areActivitiesEnabled: Bool { true }
    public var frequentPushesEnabled: Bool { true }
}
public enum ActivityAuthorizationError: Error, Sendable { case denied, globalMaximumExceeded, targetMaximumExceeded, visibility, unentitled, attributesTooLarge, persistenceFailure, reconnectNotPermitted, malformedActivityIdentifier, unsupported, unsupportedTarget }
// MODULE: UserNotifications
@_exported import Foundation
open class UNNotificationContent: NSObject, @unchecked Sendable {
    open var title: String { "" }
    open var body: String { "" }
    open var userInfo: [AnyHashable: Any] { [:] }
    open var categoryIdentifier: String { "" }
    open var threadIdentifier: String { "" }
}
open class UNMutableNotificationContent: UNNotificationContent, @unchecked Sendable {
    open override var title: String { get { "" } set {} }
    open override var body: String { get { "" } set {} }
    open override var userInfo: [AnyHashable: Any] { get { [:] } set {} }
    open override var categoryIdentifier: String { get { "" } set {} }
    open override var threadIdentifier: String { get { "" } set {} }
    open var sound: UNNotificationSound? = nil
    open var interruptionLevel: UNNotificationInterruptionLevel = .active
    open var relevanceScore: Double = 0
    open var subtitle: String = ""
    open var badge: NSNumber? = nil
}
public enum UNNotificationInterruptionLevel: UInt, Sendable { case passive = 0, active, timeSensitive, critical }
open class UNNotificationSound: NSObject, @unchecked Sendable { open class var `default`: UNNotificationSound { UNNotificationSound() } }
open class UNNotificationTrigger: NSObject, @unchecked Sendable { open var repeats: Bool { false } }
open class UNCalendarNotificationTrigger: UNNotificationTrigger, @unchecked Sendable {
    public convenience init(dateMatching dateComponents: DateComponents, repeats: Bool) { self.init() }
    open var dateComponents: DateComponents { DateComponents() }
    open func nextTriggerDate() -> Date? { nil }
}
open class UNTimeIntervalNotificationTrigger: UNNotificationTrigger, @unchecked Sendable {
    public convenience init(timeInterval: TimeInterval, repeats: Bool) { self.init() }
}
open class UNNotificationRequest: NSObject, @unchecked Sendable {
    public convenience init(identifier: String, content: UNNotificationContent, trigger: UNNotificationTrigger?) { self.init() }
    open var identifier: String { "" }
    open var content: UNNotificationContent { fatalError() }
    open var trigger: UNNotificationTrigger? { nil }
}
open class UNNotification: NSObject, @unchecked Sendable {
    open var date: Date { Date() }
    open var request: UNNotificationRequest { fatalError() }
}
open class UNNotificationResponse: NSObject, @unchecked Sendable {
    open var notification: UNNotification { fatalError() }
    open var actionIdentifier: String { "" }
}
public let UNNotificationDefaultActionIdentifier: String = "com.apple.UNNotificationDefaultActionIdentifier"
public let UNNotificationDismissActionIdentifier: String = "com.apple.UNNotificationDismissActionIdentifier"
public struct UNNotificationActionOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let authenticationRequired = UNNotificationActionOptions(rawValue: 1)
    public static let destructive = UNNotificationActionOptions(rawValue: 2)
    public static let foreground = UNNotificationActionOptions(rawValue: 4)
}
open class UNNotificationAction: NSObject, @unchecked Sendable {
    public convenience init(identifier: String, title: String, options: UNNotificationActionOptions = []) { self.init() }
    open var identifier: String { "" }
}
public struct UNNotificationCategoryOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let customDismissAction = UNNotificationCategoryOptions(rawValue: 1)
}
open class UNNotificationCategory: NSObject, @unchecked Sendable {
    public convenience init(identifier: String, actions: [UNNotificationAction], intentIdentifiers: [String], options: UNNotificationCategoryOptions = []) { self.init() }
    open var identifier: String { "" }
}
public struct UNNotificationPresentationOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let badge = UNNotificationPresentationOptions(rawValue: 1)
    public static let sound = UNNotificationPresentationOptions(rawValue: 2)
    public static let list = UNNotificationPresentationOptions(rawValue: 8)
    public static let banner = UNNotificationPresentationOptions(rawValue: 16)
}
public struct UNAuthorizationOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let badge = UNAuthorizationOptions(rawValue: 1)
    public static let sound = UNAuthorizationOptions(rawValue: 2)
    public static let alert = UNAuthorizationOptions(rawValue: 4)
    public static let provisional = UNAuthorizationOptions(rawValue: 64)
    public static let timeSensitive = UNAuthorizationOptions(rawValue: 256)
}
public enum UNAuthorizationStatus: Int, Sendable { case notDetermined = 0, denied, authorized, provisional, ephemeral }
open class UNNotificationSettings: NSObject, @unchecked Sendable {
    open var authorizationStatus: UNAuthorizationStatus { .notDetermined }
    open var timeSensitiveSetting: UNNotificationSetting { .notSupported }
    open var alertSetting: UNNotificationSetting { .notSupported }
}
public enum UNNotificationSetting: Int, Sendable { case notSupported = 0, disabled, enabled }
public protocol UNUserNotificationCenterDelegate: NSObjectProtocol {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async
}
extension UNUserNotificationCenterDelegate {
    public func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [] }
    public func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {}
}
open class UNUserNotificationCenter: NSObject, @unchecked Sendable {
    open class func current() -> UNUserNotificationCenter { fatalError() }
    weak open var delegate: (any UNUserNotificationCenterDelegate)?
    open func requestAuthorization(options: UNAuthorizationOptions = []) async throws -> Bool { false }
    open func notificationSettings() async -> UNNotificationSettings { fatalError() }
    open func add(_ request: UNNotificationRequest) async throws {}
    open func pendingNotificationRequests() async -> [UNNotificationRequest] { [] }
    open func deliveredNotifications() async -> [UNNotification] { [] }
    open func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {}
    open func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {}
    open func removeAllPendingNotificationRequests() {}
    open func removeAllDeliveredNotifications() {}
    open func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {}
    open func setBadgeCount(_ newBadgeCount: Int) async throws {}
}
// MODULE: BackgroundTasks
@_exported import Foundation
// Research BG-2 (1 November 2026): Apple's documentation lists no Sendable conformance for BGTask, BGTaskRequest, BGTaskScheduler
// or their subclasses, and the launch handler is `@escaping (BGTask) -> Void` without `@Sendable`; the stubs were more permissive
// before (`@unchecked Sendable`, a `@Sendable` handler) and now match.
open class BGTask: NSObject {
    open var identifier: String { "" }
    open var expirationHandler: (() -> Void)?
    open func setTaskCompleted(success: Bool) {}
}
open class BGAppRefreshTask: BGTask {}
open class BGProcessingTask: BGTask {}
@available(iOS 26.0, *)
open class BGContinuedProcessingTask: BGTask, ProgressReporting {
    open var title: String { "" }
    open var subtitle: String { "" }
    open func updateTitle(_ title: String, subtitle: String) {}
    open var progress: Progress { fatalError() }
}
open class BGTaskRequest: NSObject {
    open var identifier: String { "" }
    open var earliestBeginDate: Date?
}
open class BGAppRefreshTaskRequest: BGTaskRequest {
    public init(identifier: String) {}
}
open class BGProcessingTaskRequest: BGTaskRequest {
    public init(identifier: String) {}
    open var requiresNetworkConnectivity: Bool = false
    open var requiresExternalPower: Bool = false
}
@available(iOS 26.0, *)
open class BGContinuedProcessingTaskRequest: BGTaskRequest {
    public init(identifier: String, title: String, subtitle: String) {}
    open var title: String = ""
    open var subtitle: String = ""
    open var strategy: BGContinuedProcessingTaskRequest.SubmissionStrategy = .queue
    open var requiredResources: BGContinuedProcessingTaskRequest.Resources = []
    public enum SubmissionStrategy: Int, Sendable {
        case fail
        case queue
    }
    public struct Resources: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static var gpu: BGContinuedProcessingTaskRequest.Resources { Resources(rawValue: 1) }
    }
}
open class BGTaskScheduler: NSObject {
    open class var shared: BGTaskScheduler { fatalError() }
    @available(iOS 26.0, *)
    open class var supportedResources: BGContinuedProcessingTaskRequest.Resources { [] }
    open func register(forTaskWithIdentifier identifier: String, using queue: DispatchQueue?, launchHandler: @escaping (BGTask) -> Void) -> Bool { false }
    open func submit(_ taskRequest: BGTaskRequest) throws {}
    open func cancel(taskRequestWithIdentifier identifier: String) {}
    open func cancelAllTaskRequests() {}
    open func pendingTaskRequests() async -> [BGTaskRequest] { [] }
}
// MODULE: MetricKit
@_exported import Foundation
import os
public func mxSignpost(_ type: OSSignpostType, dso: UnsafeRawPointer = #dsohandle, log: OSLog, name: StaticString, signpostID: OSSignpostID = .exclusive) {}
open class MXMetric: NSObject, @unchecked Sendable {}
open class MXCPUMetric: MXMetric, @unchecked Sendable { open var cumulativeCPUTime: Measurement<UnitDuration> { fatalError() } }
open class MXGPUMetric: MXMetric, @unchecked Sendable { open var cumulativeGPUTime: Measurement<UnitDuration> { fatalError() } }
open class MXAppRunTimeMetric: MXMetric, @unchecked Sendable {
    open var cumulativeForegroundTime: Measurement<UnitDuration> { fatalError() }
    open var cumulativeBackgroundTime: Measurement<UnitDuration> { fatalError() }
}
open class MXMemoryMetric: MXMetric, @unchecked Sendable { open var peakMemoryUsage: Measurement<UnitInformationStorage> { fatalError() } }
open class MXDiskIOMetric: MXMetric, @unchecked Sendable { open var cumulativeLogicalWrites: Measurement<UnitInformationStorage> { fatalError() } }
open class MXSignpostIntervalData: NSObject, @unchecked Sendable { open var cumulativeCPUTime: Measurement<UnitDuration>? { nil } }
open class MXSignpostMetric: MXMetric, @unchecked Sendable {
    open var signpostName: String { "" }
    open var signpostCategory: String { "" }
    open var totalCount: Int { 0 }
    open var signpostIntervalData: MXSignpostIntervalData? { nil }
}
open class MXMetricPayload: NSObject, @unchecked Sendable {
    open var cpuMetrics: MXCPUMetric? { nil }
    open var gpuMetrics: MXGPUMetric? { nil }
    open var applicationTimeMetrics: MXAppRunTimeMetric? { nil }
    open var memoryMetrics: MXMemoryMetric? { nil }
    open var diskIOMetrics: MXDiskIOMetric? { nil }
    open var signpostMetrics: [MXSignpostMetric]? { nil }
    open func jsonRepresentation() -> Data { Data() }
    open var timeStampBegin: Date { Date() }
    open var timeStampEnd: Date { Date() }
}
open class MXDiagnosticPayload: NSObject, @unchecked Sendable {
    open func jsonRepresentation() -> Data { Data() }
    open var timeStampBegin: Date { Date() }
    open var timeStampEnd: Date { Date() }
}
public protocol MXMetricManagerSubscriber: NSObjectProtocol {
    func didReceive(_ payloads: [MXMetricPayload])
    func didReceive(_ payloads: [MXDiagnosticPayload])
}
extension MXMetricManagerSubscriber {
    public func didReceive(_ payloads: [MXMetricPayload]) {}
    public func didReceive(_ payloads: [MXDiagnosticPayload]) {}
}
open class MXMetricManager: NSObject, @unchecked Sendable {
    open class var shared: MXMetricManager { fatalError() }
    open func add(_ subscriber: any MXMetricManagerSubscriber) {}
    open func remove(_ subscriber: any MXMetricManagerSubscriber) {}
    open var pastPayloads: [MXMetricPayload] { [] }
    open var pastDiagnosticPayloads: [MXDiagnosticPayload] { [] }
    open class func makeLogHandle(category: String) -> OSLog { OSLog(subsystem: "", category: category) }
}
public enum MXSignpostEventType: Sendable { case begin, end, event }
// MODULE: StoreKit
@_exported import Foundation
public enum VerificationResult<SignedType: Sendable>: Sendable {
    case unverified(SignedType, VerificationError)
    case verified(SignedType)
    public enum VerificationError: Error, Sendable { case revokedCertificate, invalidCertificateChain, invalidDeviceVerification, invalidEncoding, invalidSignature, missingRequiredProperties }
    public var payloadValue: SignedType { get throws { fatalError() } }
    public var unsafePayloadValue: SignedType { fatalError() }
    public var signedDate: Date { Date() }
    public var jwsRepresentation: String { "" }
}
public struct AppTransaction: Sendable {
    public static var shared: VerificationResult<AppTransaction> { get async throws { fatalError() } }
    public static func refresh() async throws -> VerificationResult<AppTransaction> { fatalError() }
    public var originalAppVersion: String { "" }
    public var originalPurchaseDate: Date { Date() }
    public var signedDate: Date { Date() }
}
public struct Transaction: Identifiable, Hashable, Sendable {
    public var id: UInt64 { 0 }
    public var originalID: UInt64 { 0 }
    public var productID: String { "" }
    public var purchaseDate: Date { Date() }
    public var signedDate: Date { Date() }
    public var originalPurchaseDate: Date { Date() }
    public var revocationDate: Date? { nil }
    public var expirationDate: Date? { nil }
    public var productType: Product.ProductType { .nonConsumable }
    public var ownershipType: OwnershipType { .purchased }
    public var environment: AppStore.Environment { .production }
    public func finish() async {}
    public static var updates: Transactions { Transactions() }
    public static var all: Transactions { Transactions() }
    public static var currentEntitlements: Transactions { Transactions() }
    public static var unfinished: Transactions { Transactions() }
    public static func latest(for productID: String) async -> VerificationResult<Transaction>? { nil }
    public static func currentEntitlement(for productID: String) async -> VerificationResult<Transaction>? { nil }
    public struct OwnershipType: Hashable, Sendable { public static let purchased = OwnershipType(); public static let familyShared = OwnershipType() }
    public struct Transactions: AsyncSequence, Sendable {
        public typealias Element = VerificationResult<Transaction>
        public struct AsyncIterator: AsyncIteratorProtocol {
            public mutating func next() async -> VerificationResult<Transaction>? { nil }
        }
        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator() }
    }
}
public struct Product: Identifiable, Hashable, Sendable {
    public var id: String { "" }
    public var displayName: String { "" }
    public var description: String { "" }
    public var displayPrice: String { "" }
    public var price: Decimal { 0 }
    public var type: ProductType { .nonConsumable }
    public var priceFormatStyle: Decimal.FormatStyle.Currency { fatalError() }
    public static func products<Identifiers: Collection>(for identifiers: Identifiers) async throws -> [Product] where Identifiers.Element == String { [] }
    public func purchase(options: Set<PurchaseOption> = []) async throws -> PurchaseResult { .pending }
    public struct ProductType: Hashable, Sendable, RawRepresentable {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let consumable = ProductType(rawValue: "consumable")
        public static let nonConsumable = ProductType(rawValue: "nonConsumable")
        public static let autoRenewable = ProductType(rawValue: "autoRenewable")
        public static let nonRenewable = ProductType(rawValue: "nonRenewable")
    }
    public enum PurchaseResult: Sendable {
        case success(VerificationResult<Transaction>)
        case userCancelled
        case pending
    }
    public struct PurchaseOption: Hashable, Sendable {}
    public enum PurchaseError: Error, Sendable { case invalidQuantity, productUnavailable, purchaseNotAllowed, ineligibleForOffer, invalidOfferIdentifier, invalidOfferPrice, invalidOfferSignature, missingOfferParameters }
}
public enum StoreKitError: Error, Sendable { case unknown, userCancelled, networkError(URLError), systemError(any Error), notAvailableInStorefront, notEntitled, unsupported }
public enum AppStore {
    public static func sync() async throws {}
    public enum Environment: Hashable, Sendable { case production, sandbox, xcode }
}
// Auto-renewable subscriptions (the three tiers, 20 November 2026): the iOS 26 SDK's names and shapes for what
// `StoreKitPurchaseStore` reads. `Transaction.offer` is iOS 17.2+ (`offerType` is deprecated there, so the app never names it).
extension Transaction {
    public var subscriptionGroupID: String? { nil }
    public var isUpgraded: Bool { false }
    public var offer: Offer? { nil }
    public struct OfferType: Hashable, Sendable, RawRepresentable {
        public var rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let introductory = OfferType(rawValue: 1)
        public static let promotional = OfferType(rawValue: 2)
        public static let code = OfferType(rawValue: 3)
        public static let winBack = OfferType(rawValue: 4)
    }
    public struct Offer: Hashable, Sendable {
        public var id: String? { nil }
        public var type: Transaction.OfferType { .introductory }
    }
}
extension Product {
    public var subscription: Product.SubscriptionInfo? { nil }
    public struct SubscriptionPeriod: Hashable, Sendable {
        public enum Unit: Hashable, Sendable { case day, week, month, year }
        public var unit: Product.SubscriptionPeriod.Unit { .day }
        public var value: Int { 0 }
    }
    public struct SubscriptionOffer: Hashable, Sendable {
        public struct PaymentMode: Hashable, Sendable, RawRepresentable {
            public var rawValue: String
            public init(rawValue: String) { self.rawValue = rawValue }
            public static let freeTrial = PaymentMode(rawValue: "FREE_TRIAL")
            public static let payAsYouGo = PaymentMode(rawValue: "PAY_AS_YOU_GO")
            public static let payUpFront = PaymentMode(rawValue: "PAY_UP_FRONT")
        }
        public var id: String? { nil }
        public var price: Decimal { 0 }
        public var displayPrice: String { "" }
        public var period: Product.SubscriptionPeriod { fatalError() }
        public var periodCount: Int { 1 }
        public var paymentMode: Product.SubscriptionOffer.PaymentMode { .freeTrial }
    }
    public struct SubscriptionInfo: Hashable, Sendable {
        public var introductoryOffer: Product.SubscriptionOffer? { nil }
        public var promotionalOffers: [Product.SubscriptionOffer] { [] }
        public var subscriptionGroupID: String { "" }
        public var subscriptionPeriod: Product.SubscriptionPeriod { fatalError() }
        public var isEligibleForIntroOffer: Bool { get async { false } }
        public static func isEligibleForIntroOffer(for groupID: String) async -> Bool { false }
        public var status: [Product.SubscriptionInfo.Status] { get async throws { [] } }
        public static func status(for groupID: String) async throws -> [Product.SubscriptionInfo.Status] { [] }
        public struct RenewalState: Hashable, Sendable, RawRepresentable {
            public var rawValue: Int
            public init(rawValue: Int) { self.rawValue = rawValue }
            public static let subscribed = RenewalState(rawValue: 1)
            public static let expired = RenewalState(rawValue: 2)
            public static let inBillingRetryPeriod = RenewalState(rawValue: 3)
            public static let inGracePeriod = RenewalState(rawValue: 4)
            public static let revoked = RenewalState(rawValue: 5)
        }
        public struct RenewalInfo: Hashable, Sendable {
            public var originalTransactionID: UInt64 { 0 }
            public var currentProductID: String { "" }
            public var willAutoRenew: Bool { false }
            public var autoRenewPreference: String? { nil }
            public var isInBillingRetry: Bool { false }
            public var gracePeriodExpirationDate: Date? { nil }
            public var signedDate: Date { Date() }
        }
        public struct Status: Sendable {
            public var state: Product.SubscriptionInfo.RenewalState { .subscribed }
            public var transaction: VerificationResult<Transaction> { fatalError() }
            public var renewalInfo: VerificationResult<Product.SubscriptionInfo.RenewalInfo> { fatalError() }
        }
    }
}
