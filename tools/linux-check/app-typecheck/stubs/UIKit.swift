// Minimal UIKit stub (iOS 26 SDK shapes) for Linux type-checking. Main-actor isolation matches the SDK.
import Foundation
@_exported import CoreGraphics
// The SDK's UIKit re-exports QuartzCore (`UIView.layer` is a `CALayer`).
@_exported import QuartzCore

@MainActor open class UIResponder: NSObject {}

@MainActor open class UIScene: UIResponder {
    open var activationState: UIScene.ActivationState { .foregroundActive }
    public enum ActivationState: Int, Sendable { case unattached = -1, foregroundActive, foregroundInactive, background }
}

@MainActor open class UIWindowScene: UIScene {
    open var windows: [UIWindow] { [] }
    open var keyWindow: UIWindow? { nil }
}

@MainActor open class UIView: UIResponder {
    public override init() { super.init() }
    public init(frame: CGRect) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    open class var layerClass: AnyClass { CALayer.self }
    open var layer: CALayer { CALayer() }
    open var frame: CGRect = .zero
    open var bounds: CGRect = .zero
    open var window: UIWindow? { nil }
    open var contentScaleFactor: CGFloat = 1
    open var isUserInteractionEnabled: Bool = true
    open var isOpaque: Bool = true
    open var backgroundColor: UIColor?
    open var isAccessibilityElement: Bool = false
    open var traitCollection: UITraitCollection { UITraitCollection() }
    open func didMoveToWindow() {}
    open func layoutSubviews() {}
    open func setNeedsLayout() {}
    open func addGestureRecognizer(_ gestureRecognizer: UIGestureRecognizer) {}
}

@MainActor open class UIScrollView: UIView {}

// Gesture recognizers (17 November 2026, the charts' scrub, `ChartScrubbing.swift`; SDK shapes). The target-action initializer
// takes a `Selector`, which needs the Objective-C runtime: code that makes a recognizer sits under `#if _runtime(_ObjC)` and is
// read, not compiled, here.
@MainActor open class UIGestureRecognizer: NSObject {
    public enum State: Int, @unchecked Sendable { case possible = 0, began, changed, ended, cancelled, failed }
    open var state: UIGestureRecognizer.State { .possible }
    weak open var delegate: (any UIGestureRecognizerDelegate)?
    open var isEnabled: Bool = true
    open var view: UIView? { nil }
    open var cancelsTouchesInView: Bool = true
    open func location(in view: UIView?) -> CGPoint { .zero }
}

@MainActor open class UIPanGestureRecognizer: UIGestureRecognizer {
    open var minimumNumberOfTouches: Int = 1
    open var maximumNumberOfTouches: Int = Int.max
    open func translation(in view: UIView?) -> CGPoint { .zero }
    open func velocity(in view: UIView?) -> CGPoint { .zero }
}

// The SDK's protocol is Objective-C with optional requirements, which Swift on Linux cannot declare: the ones the app implements
// have defaults here, so a conformer may implement them or not.
@MainActor public protocol UIGestureRecognizerDelegate: NSObjectProtocol {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool
}
extension UIGestureRecognizerDelegate {
    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { true }
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

@MainActor open class UIScreen: NSObject {
    open var scale: CGFloat { 3 }
    open var bounds: CGRect { .zero }
}

@MainActor open class UIWindow: UIView {
    @available(iOS, deprecated: 26.0, message: "Use init(windowScene:) instead.")
    public override init() { super.init() }
    public init(windowScene: UIWindowScene) { super.init() }
    public required init?(coder: NSCoder) { super.init(coder: coder) }
    open var isKeyWindow: Bool { false }
    open var windowScene: UIWindowScene? { nil }
    open var screen: UIScreen { UIScreen() }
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
    public static let didReceiveMemoryWarningNotification = Notification.Name("UIApplicationDidReceiveMemoryWarningNotification")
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

extension UIApplication {
    public struct LaunchOptionsKey: Hashable, RawRepresentable, Sendable {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
    }
}

// The app delegate (D1, 8 November 2026). The SDK's protocol is Objective-C with optional requirements, which Swift on Linux
// cannot declare: the one requirement the app implements has a default here, so a conformer may implement it or not.
@MainActor public protocol UIApplicationDelegate: NSObjectProtocol {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool
}
extension UIApplicationDelegate {
    public func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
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
    open class var clear: UIColor { UIColor(white: 0, alpha: 0) }
}

open class UITraitCollection: NSObject, @unchecked Sendable {
    open var userInterfaceStyle: UIUserInterfaceStyle { .light }
    open var displayScale: CGFloat { 3 }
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
    /// The SDK's `UIImage.scale` (UITests/WidgetSimCheckTests: a screenshot's pixels per point).
    open var scale: CGFloat { 1 }
    open func draw(in rect: CGRect) {}
}

/// UIKit's renderer of a picture (UITests/WidgetSimCheckTests: the sheet of how he was drawn). Its format's `scale` is the superclass's
/// neighbour in the SDK too; the context is only passed through.
open class UIGraphicsRendererFormat: NSObject {
    public override init() {}
}

open class UIGraphicsImageRendererFormat: UIGraphicsRendererFormat {
    open var scale: CGFloat = 1
    open var opaque: Bool = false
}

open class UIGraphicsImageRendererContext: NSObject {}

open class UIGraphicsImageRenderer: NSObject {
    public init(size: CGSize) {}
    public init(size: CGSize, format: UIGraphicsImageRendererFormat) {}
    open func image(actions: (UIGraphicsImageRendererContext) -> Void) -> UIImage { UIImage() }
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
