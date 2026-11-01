// Minimal UIKit stub (iOS 26 SDK shapes) for Linux type-checking. Main-actor isolation matches the SDK.
import Foundation
@_exported import CoreGraphics

@MainActor open class UIResponder: NSObject {}

@MainActor open class UIScene: UIResponder {
    open var activationState: UIScene.ActivationState { .foregroundActive }
    public enum ActivationState: Int, Sendable { case unattached = -1, foregroundActive, foregroundInactive, background }
}

@MainActor open class UIWindowScene: UIScene {
    open var windows: [UIWindow] { [] }
    open var keyWindow: UIWindow? { nil }
}

@MainActor open class UIView: UIResponder {}

@MainActor open class UIWindow: UIView {
    @available(iOS, deprecated: 26.0, message: "Use init(windowScene:) instead.")
    public override init() { super.init() }
    public init(windowScene: UIWindowScene) { super.init() }
    open var isKeyWindow: Bool { false }
    open var windowScene: UIWindowScene? { nil }
}

@MainActor open class UIApplication: UIResponder {
    open class var shared: UIApplication { fatalError() }
    public static let openSettingsURLString: String = "app-settings:"
    public static let openNotificationSettingsURLString: String = "app-settings:notifications"
    open var connectedScenes: Set<UIScene> { [] }
    open var applicationState: UIApplication.State { .active }
    open func open(_ url: URL, options: [UIApplication.OpenExternalURLOptionsKey: Any] = [:], completionHandler completion: (@MainActor @Sendable (Bool) -> Void)? = nil) {}
    open func open(_ url: URL, options: [UIApplication.OpenExternalURLOptionsKey: Any] = [:]) async -> Bool { false }
    open func canOpenURL(_ url: URL) -> Bool { false }
    public enum State: Int, Sendable { case active, inactive, background }
    public struct OpenExternalURLOptionsKey: Hashable, RawRepresentable, Sendable {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
    public static let didBecomeActiveNotification = Notification.Name("UIApplicationDidBecomeActiveNotification")
    public static let willEnterForegroundNotification = Notification.Name("UIApplicationWillEnterForegroundNotification")
    public static let didEnterBackgroundNotification = Notification.Name("UIApplicationDidEnterBackgroundNotification")
    public static let protectedDataDidBecomeAvailableNotification = Notification.Name("UIApplicationProtectedDataDidBecomeAvailable")
    public static let protectedDataWillBecomeUnavailableNotification = Notification.Name("UIApplicationProtectedDataWillBecomeUnavailable")
    public static let significantTimeChangeNotification = Notification.Name("UIApplicationSignificantTimeChangeNotification")
    open var isProtectedDataAvailable: Bool { true }
    open func registerForRemoteNotifications() {}
    // Background-task assertions (research BG-2): nonisolated in the SDK, the expiration handler main-actor and Sendable.
    nonisolated open func beginBackgroundTask(withName taskName: String?, expirationHandler handler: (@MainActor @Sendable () -> Void)? = nil) -> UIBackgroundTaskIdentifier { .invalid }
    nonisolated open func endBackgroundTask(_ identifier: UIBackgroundTaskIdentifier) {}
    nonisolated open var backgroundTimeRemaining: TimeInterval { 0 }
}

public struct UIBackgroundTaskIdentifier: RawRepresentable, Hashable, Sendable {
    public var rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let invalid = UIBackgroundTaskIdentifier(rawValue: 0)
}

@MainActor open class UIDevice: NSObject {
    open class var current: UIDevice { fatalError() }
    open var systemVersion: String { "" }
    open var model: String { "" }
    open var name: String { "" }
    open var systemName: String { "" }
    open var userInterfaceIdiom: UIUserInterfaceIdiom { .phone }
}

public enum UIUserInterfaceIdiom: Int, Sendable { case unspecified = -1, phone, pad, tv, carPlay, mac, vision }

open class UIColor: NSObject, @unchecked Sendable {
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}
    public init(white: CGFloat, alpha: CGFloat) {}
    public init?(named name: String) {}
    public init(dynamicProvider: @escaping @Sendable (UITraitCollection) -> UIColor) {}
}

open class UITraitCollection: NSObject, @unchecked Sendable {
    open var userInterfaceStyle: UIUserInterfaceStyle { .light }
}

public enum UIUserInterfaceStyle: Int, Sendable { case unspecified, light, dark }

open class UIFont: NSObject, @unchecked Sendable {
    public init?(name fontName: String, size fontSize: CGFloat) {}
    open class var familyNames: [String] { [] }
    open class func fontNames(forFamilyName familyName: String) -> [String] { [] }
    open class func preferredFont(forTextStyle style: UIFont.TextStyle) -> UIFont { fatalError() }
    open var pointSize: CGFloat { 0 }
    open var fontName: String { "" }
    public struct TextStyle: Hashable, RawRepresentable, Sendable {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let body = TextStyle(rawValue: "body")
        public static let caption1 = TextStyle(rawValue: "caption1")
        public static let largeTitle = TextStyle(rawValue: "largeTitle")
    }
}

open class UIImage: NSObject, @unchecked Sendable {
    public override init() {}
    public init?(named name: String) {}
    public init?(systemName name: String) {}
    public init?(data: Data) {}
    public init(cgImage: CGImage) {}
    open var cgImage: CGImage? { nil }
    open func pngData() -> Data? { nil }
    open var size: CGSize { .zero }
}

@MainActor public enum UIAccessibility {
    public static var isReduceMotionEnabled: Bool { false }
    public static var isVoiceOverRunning: Bool { false }
    public static func post(notification: UIAccessibility.Notification, argument: Any?) {}
    public struct Notification: Hashable, Sendable {
        public static let announcement = Notification()
        public static let screenChanged = Notification()
        public static let layoutChanged = Notification()
    }
}
