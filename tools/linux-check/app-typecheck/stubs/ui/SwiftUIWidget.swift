// 组件与 Live Activity 用到的额外 SwiftUI 接口（签名按 iOS 26 SDK）。
@_exported import AppIntents

extension View {
    public func lineLimit(_ number: Int?) -> some View { _Modified<Self>() }
    public func minimumScaleFactor(_ factor: CGFloat) -> some View { _Modified<Self>() }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View { _Modified<Self>() }
    public func dynamicTypeSize<T: RangeExpression>(_ range: T) -> some View where T.Bound == DynamicTypeSize { _Modified<Self>() }
    public func progressViewStyle<S: ProgressViewStyle>(_ style: S) -> some View { _Modified<Self>() }
}

public protocol ProgressViewStyle {}
public struct CircularProgressViewStyle: ProgressViewStyle { nonisolated public init() {} }
public struct LinearProgressViewStyle: ProgressViewStyle { nonisolated public init() {} }
extension ProgressViewStyle where Self == CircularProgressViewStyle { public static var circular: CircularProgressViewStyle { .init() } }
extension ProgressViewStyle where Self == LinearProgressViewStyle { public static var linear: LinearProgressViewStyle { .init() } }

public struct ProgressView<Label: View, CurrentValueLabel: View>: View {
    nonisolated public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> Label, @ViewBuilder currentValueLabel: () -> CurrentValueLabel) {}
    public var body: Never { fatalError() }
}

extension Button {
    nonisolated public init<I: AppIntent>(intent: I, @ViewBuilder label: () -> Label) {}
}
