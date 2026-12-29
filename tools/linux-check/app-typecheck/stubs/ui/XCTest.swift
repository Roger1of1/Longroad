@_exported import Foundation
import UIKit
@_exported import CoreGraphics
open class XCTestCase: NSObject {
    open var continueAfterFailure: Bool = true
    open var executionTimeAllowance: TimeInterval = 600
    open var name: String { "" }
    public func add(_ attachment: XCTAttachment) {}
}
/// What Foundation has on Apple's systems and not on Linux: a predicate from a format (the corelibs one is marked unavailable, so this one is
/// taken), and `NSNumber` among its arguments. With them the UI tests type-check without an error here, and go through SIL's diagnostics
/// (`silcheck.sh uitests`, 28 December 2026).
extension NSPredicate {
    public convenience init(format predicateFormat: String, _ args: any CVarArg...) { self.init(value: predicateFormat.isEmpty) }
}
extension NSNumber: @retroactive CVarArg {
    public var _cVarArgEncoding: [Int] { [] }
}
public func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {}
public struct XCTSkip: Error {
    public init(_ message: String? = nil, file: StaticString = #filePath, line: UInt = #line) {}
}
public func XCTSkipUnless(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String? = nil, file: StaticString = #filePath, line: UInt = #line) throws {}
public func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: FloatingPoint>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, accuracy: T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertNotEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertLessThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertLessThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertGreaterThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
open class XCTestExpectation: NSObject, @unchecked Sendable {
    public init(description: String) {}
    open var isInverted: Bool = false
}
open class XCTNSPredicateExpectation: XCTestExpectation, @unchecked Sendable {
    public init(predicate: NSPredicate, object: Any?) { super.init(description: "") }
}
open class XCTWaiter: NSObject {
    public enum Result: Int { case completed = 1, timedOut, incorrectOrder, invertedFulfillment, interrupted }
    public override init() {}
    open func wait(for expectations: [XCTestExpectation], timeout seconds: TimeInterval) -> XCTWaiter.Result { .completed }
}
@MainActor public final class XCUIScreenshot { public var image: UIImage { UIImage() } }
/// The SDK's `XCUIScreen` (UITests/WidgetSimCheckTests: the whole screen's screenshot, SpringBoard included).
@MainActor public final class XCUIScreen {
    public static var main: XCUIScreen { XCUIScreen() }
    public func screenshot() -> XCUIScreenshot { XCUIScreenshot() }
}
open class XCTAttachment: NSObject {
    public enum Lifetime: Int { case keepAlways, deleteOnSuccess }
    @MainActor public init(screenshot: XCUIScreenshot) {}
    public init(string: String) {}
    public init(image: UIImage) {}
    open var name: String?
    open var lifetime: Lifetime = .deleteOnSuccess
}
public struct XCUIGestureVelocity: Sendable { public init(_ v: CGFloat) {}; public static let slow = XCUIGestureVelocity(0), `default` = XCUIGestureVelocity(1), fast = XCUIGestureVelocity(2) }
@MainActor public final class XCUICoordinate {
    public func tap() {}
    public func doubleTap() {}
    public func withOffset(_ vector: CGVector) -> XCUICoordinate { self }
    public func press(forDuration duration: TimeInterval, thenDragTo other: XCUICoordinate, withVelocity velocity: XCUIGestureVelocity, thenHoldForDuration holdDuration: TimeInterval) {}
    /// The SDK's long press and press-and-drag (UITests/WidgetSimCheckTests: SpringBoard's edit mode and the gallery's pages).
    public func press(forDuration duration: TimeInterval) {}
    public func press(forDuration duration: TimeInterval, thenDragTo other: XCUICoordinate) {}
}
/// The SDK's `XCUIElementAttributes` and `XCUIElementSnapshot` (UITests/WidgetSimCheckTests reads SpringBoard's tree in one
/// snapshot), with the members the tests use.
public protocol XCUIElementAttributes {
    var identifier: String { get }
    var frame: CGRect { get }
    var value: Any? { get }
    var label: String { get }
    var elementType: XCUIElement.ElementType { get }
}
public protocol XCUIElementSnapshot: XCUIElementAttributes {
    var children: [any XCUIElementSnapshot] { get }
}
@MainActor open class XCUIElement: NSObject {
    public enum ElementType: UInt { case any = 0, other = 1, button = 9, image = 43, icon = 44, searchField = 45, staticText = 48, menuItem = 54, cell = 75 }
    public var exists: Bool { false }
    public var isHittable: Bool { false }
    public var isEnabled: Bool { false }
    /// `XCUIElementAttributes.isSelected` in the SDK (the sample days to try in "How it works", 25 December 2026).
    public var isSelected: Bool { false }
    public var frame: CGRect { .zero }
    public var identifier: String { "" }
    public var label: String { "" }
    public var value: Any? { nil }
    public var elementType: ElementType { .any }
    public func waitForExistence(timeout: TimeInterval) -> Bool { false }
    public func tap() {}
    public func typeText(_ text: String) {}
    public func swipeUp() {}
    public func coordinate(withNormalizedOffset: CGVector) -> XCUICoordinate { XCUICoordinate() }
    public func press(forDuration duration: TimeInterval) {}
    public func snapshot() throws -> any XCUIElementSnapshot { throw XCTSkip() }
    /// `XCUIElementTypeQueryProvider` in the SDK.
    public var buttons: XCUIElementQuery { XCUIElementQuery() }
    public var staticTexts: XCUIElementQuery { XCUIElementQuery() }
    public var searchFields: XCUIElementQuery { XCUIElementQuery() }
    public var icons: XCUIElementQuery { XCUIElementQuery() }
    public func screenshot() -> XCUIScreenshot { XCUIScreenshot() }
    /// `XCUIElementTypeQueryProvider` in the SDK, which every element (the application included) adopts.
    public func descendants(matching type: XCUIElement.ElementType) -> XCUIElementQuery { XCUIElementQuery() }
}
@MainActor public final class XCUIElementQuery {
    public func matching(identifier: String) -> XCUIElementQuery { self }
    public func matching(_ predicate: NSPredicate) -> XCUIElementQuery { self }
    public var allElementsBoundByIndex: [XCUIElement] { [] }
    public var firstMatch: XCUIElement { XCUIElement() }
}
@MainActor public final class XCUIAccessibilityAuditIssue {
    public var auditType: XCUIAccessibilityAuditType { .contrast }
    public var element: XCUIElement? { nil }
    public var compactDescription: String { "" }
    public var detailedDescription: String { "" }
}
public struct XCUIAccessibilityAuditType: OptionSet, Sendable {
    public let rawValue: UInt64
    public init(rawValue: UInt64) { self.rawValue = rawValue }
    public static let contrast = XCUIAccessibilityAuditType(rawValue: 1)
    public static let textClipped = XCUIAccessibilityAuditType(rawValue: 2)
    public static let dynamicType = XCUIAccessibilityAuditType(rawValue: 4)
    public static let all = XCUIAccessibilityAuditType(rawValue: ~0)
}
@MainActor open class XCUIApplication: XCUIElement {
    /// The SDK's (UITests/WidgetSimCheckTests: whether a touch on a widget brings the app to the front).
    public enum State: UInt { case unknown = 0, notRunning, runningBackgroundSuspended, runningBackground, runningForeground }
    public var state: XCUIApplication.State { .unknown }
    public func wait(for state: XCUIApplication.State, timeout: TimeInterval) -> Bool { false }
    public override init() {}
    public init(bundleIdentifier: String) {}
    public var launchArguments: [String] = []
    public func launch() {}
    public func activate() {}
    public func terminate() {}
    public var windows: XCUIElementQuery { XCUIElementQuery() }
    public func performAccessibilityAudit(for auditTypes: XCUIAccessibilityAuditType = .all, _ issueHandler: ((XCUIAccessibilityAuditIssue) throws -> Bool)? = nil) throws {}
}
@MainActor open class XCUIDevice: NSObject {
    public enum Button: Int, Sendable { case home = 1 }
    open class var shared: XCUIDevice { XCUIDevice() }
    open func press(_ button: XCUIDevice.Button) {}
}
