@_exported import Foundation
import UIKit
@_exported import CoreGraphics
open class XCTestCase: NSObject {
    open var continueAfterFailure: Bool = true
    open var name: String { "" }
    public func add(_ attachment: XCTAttachment) {}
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
    public func withOffset(_ vector: CGVector) -> XCUICoordinate { self }
    public func press(forDuration duration: TimeInterval, thenDragTo other: XCUICoordinate, withVelocity velocity: XCUIGestureVelocity, thenHoldForDuration holdDuration: TimeInterval) {}
}
@MainActor open class XCUIElement: NSObject {
    public enum ElementType: UInt { case any = 0, other = 1, button = 9, staticText = 48 }
    public var exists: Bool { false }
    public var isHittable: Bool { false }
    public var isEnabled: Bool { false }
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
    public override init() {}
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
