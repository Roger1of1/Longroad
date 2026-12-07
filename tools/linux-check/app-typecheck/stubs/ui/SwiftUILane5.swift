// 车道 5（引导）用到、车道 4 的替身里没有的 SwiftUI 接口（签名按 iOS 18/26 SDK 写）。
import Foundation

@propertyWrapper public struct AccessibilityFocusState<Value: Hashable>: DynamicProperty {
    @propertyWrapper @frozen public struct Binding {
        public init() {}
        public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
        public var projectedValue: AccessibilityFocusState<Value>.Binding { self }
    }
    public init() {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: AccessibilityFocusState<Value>.Binding { fatalError() }
}


public struct AnyTransition: Sendable {
    public static let opacity = AnyTransition()
    public static let identity = AnyTransition()
    public static func move(edge: Edge) -> AnyTransition { AnyTransition() }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { AnyTransition() }
    public static func modifier<E: ViewModifier>(active: E, identity: E) -> AnyTransition { AnyTransition() }
    public func combined(with other: AnyTransition) -> AnyTransition { AnyTransition() }
}

extension Animation {
    public static func timingCurve(_ p1x: Double, _ p1y: Double, _ p2x: Double, _ p2y: Double, duration: TimeInterval = 0.35) -> Animation {
        Animation()
    }
}

public enum ScrollDismissesKeyboardMode: Sendable {
    case automatic, immediately, interactively, never
}

extension Text {
    public enum Case: Sendable, Hashable {
        case uppercase, lowercase
    }
}

/// SwiftUI's `ContentTransition` (iOS 16+; the drawn widgets' timers, 19 November 2026).
public struct ContentTransition: Sendable, Equatable {
    public static let identity = ContentTransition()
    public static let opacity = ContentTransition()
    public static let interpolate = ContentTransition()
    public static func numericText(countsDown: Bool = false) -> ContentTransition { ContentTransition() }
}

/// SwiftUI's `Transaction` (iOS 13+), the argument of `View.transaction(_:)`. Named apart here because StoreKit's `Transaction`
/// shares this stub module (in the SDK they are `SwiftUI.Transaction` and `StoreKit.Transaction`); code that names the type
/// would not type-check here, so the app's code leaves it to inference.
public struct _SwiftUITransactionStub {
    public var animation: Animation?
    public var disablesAnimations: Bool = false
    public init() {}
}

extension View {
    public func accessibilityFocused(_ condition: AccessibilityFocusState<Bool>.Binding) -> some View { _Modified<Self>() }
    public func transition(_ t: AnyTransition) -> some View { _Modified<Self>() }
    public func contentTransition(_ transition: ContentTransition) -> some View { _Modified<Self>() }
    public func transaction(_ transform: @escaping (inout _SwiftUITransactionStub) -> Void) -> some View { _Modified<Self>() }
    public func zIndex(_ value: Double) -> some View { _Modified<Self>() }
    public func animation<V: Equatable>(_ animation: Animation?, value: V) -> some View { _Modified<Self>() }
    public func onOpenURL(perform action: @escaping (URL) -> Void) -> some View { _Modified<Self>() }
    public func textCase(_ textCase: Text.Case?) -> some View { _Modified<Self>() }
    public func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View { _Modified<Self>() }
}

extension AccessibilityTraits {
    public static let isStaticText = AccessibilityTraits()
}
