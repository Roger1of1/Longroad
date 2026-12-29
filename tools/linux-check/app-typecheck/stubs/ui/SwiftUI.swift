// SwiftUI 替身（只为在 Linux 上做类型检查）：只声明 Shared/Notebook 与 App/Notebook 用到的接口，签名按 iOS 18/26 SDK 写。
@_exported import Foundation
@_exported import CoreGraphics
@_exported import Observation

// MARK: - 基础协议

@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Self.Body { get }
}

extension Never: View {
    public typealias Body = Never
    public var body: Never { fatalError() }
}

public protocol DynamicProperty {}

// `Animatable` as the SDK declares it (10 November 2026, the notebook's motion: the settling number is a `View & Animatable`):
// a nonisolated requirement, so a main-actor view's `animatableData` has to be `nonisolated`, as on the Mac. Shapes and layouts
// that declare none take `EmptyAnimatableData` through the constrained extension, as in the SDK (`SwiftUIMore5.swift`).
public protocol Animatable {
    associatedtype AnimatableData: VectorArithmetic
    var animatableData: Self.AnimatableData { get set }
}

@MainActor @resultBuilder public struct ViewBuilder {
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock<each Content: View>(_ content: repeat each Content) -> TupleView<(repeat each Content)> {
        TupleView((repeat each content))
    }
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }
    public static func buildIf<Content: View>(_ content: Content?) -> Content? { content }
    public static func buildEither<T: View, F: View>(first: T) -> _ConditionalContent<T, F> { _ConditionalContent() }
    public static func buildEither<T: View, F: View>(second: F) -> _ConditionalContent<T, F> { _ConditionalContent() }
    public static func buildLimitedAvailability<Content: View>(_ content: Content) -> AnyView { AnyView(content) }
}

public struct TupleView<T>: View {
    nonisolated public init(_ value: T) {}
    public var body: Never { fatalError() }
}

public struct _ConditionalContent<T: View, F: View>: View {
    nonisolated public init() {}
    public var body: Never { fatalError() }
}

public struct AnyView: View {
    nonisolated public init<V: View>(_ view: V) {}
    public var body: Never { fatalError() }
}

public struct EmptyView: View {
    nonisolated public init() {}
    public var body: Never { fatalError() }
}

extension Optional: View where Wrapped: View {
    public typealias Body = Never
    public var body: Never { fatalError() }
}

/// 修饰后的视图（替身里所有修饰都返回它）。
public struct _Modified<Content>: View {
    nonisolated public init() {}
    public var body: Never { fatalError() }
}

public struct ModifiedContent<Content, Modifier>: View {
    nonisolated public init(content: Content, modifier: Modifier) {}
    public var body: Never { fatalError() }
}

// MARK: - 几何与对齐

public struct Angle: Sendable {
    public static func degrees(_ degrees: Double) -> Angle { Angle() }
}

public struct UnitPoint: Sendable {
    public static let top = UnitPoint()
    public static let bottom = UnitPoint()
    public static let center = UnitPoint()
    public static let leading = UnitPoint()
    public static let trailing = UnitPoint()
    public static let topLeading = UnitPoint()
    public static let topTrailing = UnitPoint()
    public static let bottomLeading = UnitPoint()
    public static let bottomTrailing = UnitPoint()
    public static let zero = UnitPoint()
}

public struct HorizontalAlignment: Equatable, Sendable {
    public static let leading = HorizontalAlignment()
    public static let center = HorizontalAlignment()
    public static let trailing = HorizontalAlignment()
}

public struct VerticalAlignment: Equatable, Sendable {
    public static let top = VerticalAlignment()
    public static let center = VerticalAlignment()
    public static let bottom = VerticalAlignment()
    public static let firstTextBaseline = VerticalAlignment()
    public static let lastTextBaseline = VerticalAlignment()
}

public struct Alignment: Equatable, Sendable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment
    nonisolated public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)
}

public struct ViewDimensions {
    public var width: CGFloat { 0 }
    public var height: CGFloat { 0 }
    public subscript(guide: HorizontalAlignment) -> CGFloat { 0 }
    public subscript(guide: VerticalAlignment) -> CGFloat { 0 }
}

public enum Edge: Int8, CaseIterable, Sendable {
    case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public init(_ e: Edge) { self.rawValue = 1 << e.rawValue }
        public static let top = Set(.top)
        public static let leading = Set(.leading)
        public static let bottom = Set(.bottom)
        public static let trailing = Set(.trailing)
        public static let all: Set = [.top, .leading, .bottom, .trailing]
        public static let horizontal: Set = [.leading, .trailing]
        public static let vertical: Set = [.top, .bottom]
    }
}

public enum VerticalEdge: Sendable { case top, bottom }

public struct EdgeInsets: Equatable, Sendable {
    public var top: CGFloat
    public var leading: CGFloat
    public var bottom: CGFloat
    public var trailing: CGFloat
    nonisolated public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) {
        self.top = top; self.leading = leading; self.bottom = bottom; self.trailing = trailing
    }
    nonisolated public init() { self.init(top: 0, leading: 0, bottom: 0, trailing: 0) }
}

public enum Axis: Sendable {
    case horizontal, vertical
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1)
        public static let vertical = Set(rawValue: 2)
    }
}

public struct SafeAreaRegions: OptionSet, Sendable {
    public let rawValue: UInt
    nonisolated public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let all = SafeAreaRegions(rawValue: 3)
    public static let container = SafeAreaRegions(rawValue: 1)
    public static let keyboard = SafeAreaRegions(rawValue: 2)
}

public enum TextAlignment: Sendable { case leading, center, trailing }

public enum BlendMode: Sendable { case normal, multiply, screen, destinationOut, plusLighter }

public enum ColorScheme: Sendable, Equatable { case light, dark }

public enum ColorSchemeContrast: Sendable, Equatable { case standard, increased }

public enum DynamicTypeSize: Sendable, Comparable {
    case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge, accessibility1, accessibility2, accessibility3, accessibility4, accessibility5
    public var isAccessibilitySize: Bool { self >= .accessibility1 }
}

public enum Visibility: Sendable { case automatic, visible, hidden }

public struct ScrollIndicatorVisibility: Sendable {
    public static let automatic = ScrollIndicatorVisibility()
    public static let visible = ScrollIndicatorVisibility()
    public static let hidden = ScrollIndicatorVisibility()
    public static let never = ScrollIndicatorVisibility()
}

public struct ScrollBounceBehavior: Sendable {
    public static let automatic = ScrollBounceBehavior()
    public static let always = ScrollBounceBehavior()
    public static let basedOnSize = ScrollBounceBehavior()
}

public struct PresentationDetent: Hashable, Sendable {
    public static let medium = PresentationDetent()
    public static let large = PresentationDetent()
    public static func fraction(_ fraction: CGFloat) -> PresentationDetent { PresentationDetent() }
    public static func height(_ height: CGFloat) -> PresentationDetent { PresentationDetent() }
}

public struct PresentationContentInteraction: Equatable, Sendable {
    public static var automatic: PresentationContentInteraction { PresentationContentInteraction() }
    public static var resizes: PresentationContentInteraction { PresentationContentInteraction() }
    public static var scrolls: PresentationContentInteraction { PresentationContentInteraction() }
}

public struct AccessibilityTraits: SetAlgebra, Sendable {
    nonisolated public init() {}
    public static let isButton = AccessibilityTraits()
    public static let isHeader = AccessibilityTraits()
    public static let isSelected = AccessibilityTraits()
    public static let isImage = AccessibilityTraits()
    public static let isToggle = AccessibilityTraits()
    public func union(_ other: AccessibilityTraits) -> AccessibilityTraits { self }
    public func intersection(_ other: AccessibilityTraits) -> AccessibilityTraits { self }
    public func symmetricDifference(_ other: AccessibilityTraits) -> AccessibilityTraits { self }
    public func contains(_ member: AccessibilityTraits) -> Bool { false }
    nonisolated public mutating func insert(_ newMember: AccessibilityTraits) -> (inserted: Bool, memberAfterInsert: AccessibilityTraits) { (false, self) }
    nonisolated public mutating func remove(_ member: AccessibilityTraits) -> AccessibilityTraits? { nil }
    nonisolated public mutating func update(with newMember: AccessibilityTraits) -> AccessibilityTraits? { nil }
    nonisolated public mutating func formUnion(_ other: AccessibilityTraits) {}
    nonisolated public mutating func formIntersection(_ other: AccessibilityTraits) {}
    nonisolated public mutating func formSymmetricDifference(_ other: AccessibilityTraits) {}
    public static func == (lhs: AccessibilityTraits, rhs: AccessibilityTraits) -> Bool { true }
    public typealias Element = AccessibilityTraits
    public typealias ArrayLiteralElement = AccessibilityTraits
}

public struct AccessibilityChildBehavior: Sendable {
    public static let ignore = AccessibilityChildBehavior()
    public static let contain = AccessibilityChildBehavior()
    public static let combine = AccessibilityChildBehavior()
}

// MARK: - 环境

public struct EnvironmentValues {
    nonisolated public init() {}
    /// What was set for a key of the repository's own (`SwiftUIMore3.swift`, the subscript).
    var held: [ObjectIdentifier: Any] = [:]
    public var colorScheme: ColorScheme { get { .light } set {} }
    public var colorSchemeContrast: ColorSchemeContrast { .standard }
    public var dynamicTypeSize: DynamicTypeSize { get { .large } set {} }
    public var isEnabled: Bool { get { true } set {} }
    public var accessibilityReduceMotion: Bool { false }
    public var accessibilityReduceTransparency: Bool { false }
    public var dismiss: DismissAction { DismissAction() }
    public var openURL: OpenURLAction { get { OpenURLAction() } set {} }
    public var locale: Locale { get { Locale.current } set {} }
    public var calendar: Calendar { get { Calendar.current } set {} }
    public var scenePhase: ScenePhase { get { .active } set {} }
    public var isPresented: Bool { false }
}

@propertyWrapper public struct Environment<Value>: DynamicProperty {
    nonisolated public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {}
    nonisolated public init(_ objectType: Value.Type) where Value: AnyObject & Observation.Observable {}
    public var wrappedValue: Value { fatalError() }
}

@propertyWrapper public struct ScaledMetric<Value: BinaryFloatingPoint>: DynamicProperty {
    nonisolated public init(wrappedValue: Value, relativeTo textStyle: Font.TextStyle) { self.wrappedValue = wrappedValue }
    nonisolated public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public var wrappedValue: Value
}

@propertyWrapper public struct State<Value>: DynamicProperty {
    final class Box { var value: Value; init(_ value: Value) { self.value = value } }
    let box: Box
    nonisolated public init(wrappedValue: Value) { box = Box(wrappedValue) }
    nonisolated public init(initialValue value: Value) { box = Box(value) }
    public var wrappedValue: Value { get { box.value } nonmutating set { box.value = newValue } }
    public var projectedValue: Binding<Value> { Binding(get: { box.value }, set: { box.value = $0 }) }
}

@propertyWrapper @dynamicMemberLookup public struct Binding<Value> {
    let get: () -> Value
    let set: (Value) -> Void
    nonisolated public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) { self.get = get; self.set = set }
    nonisolated public init(projectedValue: Binding<Value>) { self = projectedValue }
    public var wrappedValue: Value { get { get() } nonmutating set { set(newValue) } }
    public var projectedValue: Binding<Value> { self }
    public static func constant(_ value: Value) -> Binding<Value> { Binding(get: { value }, set: { _ in }) }
    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> {
        Binding<Subject>(get: { wrappedValue[keyPath: keyPath] }, set: { wrappedValue[keyPath: keyPath] = $0 })
    }
}

// MARK: - 字与颜色

public struct Font: Sendable, Hashable {
    public enum TextStyle: Sendable, Hashable, CaseIterable {
        case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2
    }
    public static func custom(_ name: String, size: CGFloat, relativeTo textStyle: Font.TextStyle) -> Font { Font() }
}

public protocol ShapeStyle: Sendable {}

public struct Color: View, ShapeStyle, Hashable {
    nonisolated public init(_ name: String, bundle: Bundle? = nil) {}
    public func opacity(_ opacity: Double) -> Color { self }
    public static let clear = Color("clear")
    public static let black = Color("black")
    public static let white = Color("white")
    public static let primary = Color("primary")
    public var body: Never { fatalError() }
}

public struct LinearGradient: View, ShapeStyle {
    nonisolated public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {}
    public var body: Never { fatalError() }
}

public struct EllipticalGradient: View, ShapeStyle {
    nonisolated public init(
        stops: [Gradient.Stop], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5
    ) {}
    public var body: Never { fatalError() }
}

public struct LocalizedStringKey: ExpressibleByStringInterpolation, Equatable, Sendable {
    nonisolated public init(_ value: String) {}
    nonisolated public init(stringLiteral value: String) {}
    nonisolated public init(stringInterpolation: StringInterpolation) {}
    /// 与 SDK 同样的插值重载：没有「任意类型」的兜底（`Text("\(枚举)")` 在真机上编不过）。
    public struct StringInterpolation: StringInterpolationProtocol {
        nonisolated public init(literalCapacity: Int, interpolationCount: Int) {}
        nonisolated public mutating func appendLiteral(_ literal: String) {}
        nonisolated public mutating func appendInterpolation(_ string: String) {}
        nonisolated public mutating func appendInterpolation<T: _FormatSpecifiable>(_ value: T) {}
        nonisolated public mutating func appendInterpolation<T: _FormatSpecifiable>(_ value: T, specifier: String) {}
        nonisolated public mutating func appendInterpolation<F: FormatStyle>(_ input: F.FormatInput, format: F)
            where F.FormatInput: Equatable, F.FormatOutput == String {}
        nonisolated public mutating func appendInterpolation(_ text: Text) {}
        nonisolated public mutating func appendInterpolation(_ image: Image) {}
        nonisolated public mutating func appendInterpolation<Subject: ReferenceConvertible>(_ subject: Subject, formatter: Formatter? = nil) {}
        nonisolated public mutating func appendInterpolation<Subject: NSObject>(_ subject: Subject, formatter: Formatter? = nil) {}
        nonisolated public mutating func appendInterpolation(_ date: Date, style: Text.DateStyle) {}
    }
}

public protocol _FormatSpecifiable: Equatable {}
extension Int: _FormatSpecifiable {}
extension Int8: _FormatSpecifiable {}
extension Int16: _FormatSpecifiable {}
extension Int32: _FormatSpecifiable {}
extension Int64: _FormatSpecifiable {}
extension UInt: _FormatSpecifiable {}
extension UInt8: _FormatSpecifiable {}
extension UInt16: _FormatSpecifiable {}
extension UInt32: _FormatSpecifiable {}
extension UInt64: _FormatSpecifiable {}
extension Float: _FormatSpecifiable {}
extension Double: _FormatSpecifiable {}
extension CGFloat: _FormatSpecifiable {}

public struct Text: View, Equatable, Sendable {
    public enum DateStyle: Sendable { case time, date, relative, offset, timer }
    nonisolated public init(_ key: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil) {}
    nonisolated public init(verbatim content: String) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ content: S) {}
    nonisolated public init<F: FormatStyle>(_ input: F.FormatInput, format: F) where F.FormatInput: Equatable, F.FormatOutput == String {}
    nonisolated public init(_ date: Date, style: Text.DateStyle) {}
    public var body: Never { fatalError() }
    public func font(_ font: Font?) -> Text { self }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> Text { self }
    public func tracking(_ tracking: CGFloat) -> Text { self }
    public func kerning(_ kerning: CGFloat) -> Text { self }
}

public struct Image: View, Equatable, Sendable {
    public enum TemplateRenderingMode: Sendable { case template, original }
    public enum ResizingMode: Sendable { case tile, stretch }
    nonisolated public init(decorative name: String, bundle: Bundle? = nil) {}
    nonisolated public init(_ name: String, bundle: Bundle? = nil) {}
    public func renderingMode(_ renderingMode: Image.TemplateRenderingMode?) -> Image { self }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: Image.ResizingMode = .stretch) -> Image { self }
    public var body: Never { fatalError() }
}

// MARK: - 形状


public struct StrokeStyle: Sendable, Equatable {
    public var lineWidth: CGFloat = 1
    public var lineCap: CGLineCap = .butt
    public var lineJoin: CGLineJoin = .miter
    public var miterLimit: CGFloat = 10
    public var dash: [CGFloat] = []
    public var dashPhase: CGFloat = 0
    nonisolated public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10,
                dash: [CGFloat] = [], dashPhase: CGFloat = 0) {}
}

public struct FillStyle: Sendable, Equatable {
    nonisolated public init(eoFill: Bool = false, antialiased: Bool = true) {}
}

public enum RoundedCornerStyle: Sendable { case circular, continuous }

public struct Path: Shape {
    nonisolated public init() {}
    nonisolated public mutating func move(to end: CGPoint) {}
    nonisolated public mutating func addLine(to end: CGPoint) {}
    nonisolated public mutating func addLines(_ lines: [CGPoint]) {}
    nonisolated public mutating func addRect(_ rect: CGRect, transform: CGAffineTransform = .identity) {}
    nonisolated public mutating func addRoundedRect(in rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous,
                                        transform: CGAffineTransform = .identity) {}
    nonisolated public mutating func closeSubpath() {}
    nonisolated public func path(in rect: CGRect) -> Path { self }
}

public struct CGAffineTransformStub: Sendable {
    public static let identity = CGAffineTransformStub()
}

public protocol Shape: Sendable, Animatable, View {
    nonisolated func path(in rect: CGRect) -> Path
}

public protocol InsettableShape: Shape {}

public struct _ShapeView<Content: Shape>: View {
    public var body: Never { fatalError() }
}

extension Shape {
    public var body: _ShapeView<Self> { _ShapeView() }
    public func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> some View { _Modified<Self>() }
    public func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> some View { _Modified<Self>() }
    public func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> some View { _Modified<Self>() }
}

extension InsettableShape {
    public func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View {
        _Modified<Self>()
    }
    public func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> some View {
        _Modified<Self>()
    }
}

public struct Rectangle: InsettableShape {
    nonisolated public init() {}
    nonisolated public func path(in rect: CGRect) -> Path { Path() }
}

public struct RoundedRectangle: InsettableShape {
    nonisolated public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}
    nonisolated public func path(in rect: CGRect) -> Path { Path() }
}

extension Shape where Self == Rectangle {
    public static var rect: Rectangle { Rectangle() }
}
extension Shape where Self == RoundedRectangle {
    public static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> Self { RoundedRectangle(cornerRadius: cornerRadius, style: style) }
}

// MARK: - 容器

public struct HStack<Content: View>: View {
    nonisolated public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct VStack<Content: View>: View {
    nonisolated public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct ZStack<Content: View>: View {
    nonisolated public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct ViewThatFits<Content: View>: View {
    nonisolated public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct ScrollView<Content: View>: View {
    nonisolated public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct Spacer: View {
    nonisolated public init(minLength: CGFloat? = nil) {}
    public var body: Never { fatalError() }
}

public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: View {
    nonisolated public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) {}
    public var body: Never { fatalError() }
}

extension ForEach where Data == Range<Int>, ID == Int {
    nonisolated public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) {}
}

extension ForEach where ID == Data.Element.ID, Data.Element: Identifiable {
    nonisolated public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {}
}

public struct GridItem: Sendable {
    public enum Size: Sendable {
        case fixed(CGFloat)
        case flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity)
        case adaptive(minimum: CGFloat, maximum: CGFloat = .infinity)
    }
    nonisolated public init(_ size: GridItem.Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) {}
}

public struct LazyVGrid<Content: View>: View {
    nonisolated public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

// MARK: - 按钮与标签

public struct ButtonRole: Equatable, Sendable {
    public static let destructive = ButtonRole()
    public static let cancel = ButtonRole()
}

public struct Button<Label: View>: View {
    // 真机上 `let action: () -> Void` 原样交给 Button(action:) 零警告（SettingsButton、LockedOverlay 等已在 Mac 上编过），替身照此放宽。
    nonisolated public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {}
    nonisolated public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {}
    public var body: Never { fatalError() }
}

extension Button where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, action: @escaping () -> Void) {}
    nonisolated public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping () -> Void) {}
}

public struct ButtonStyleConfiguration {
    public struct Label: View {
        public var body: Never { fatalError() }
    }
    public let role: ButtonRole?
    public let label: ButtonStyleConfiguration.Label
    public let isPressed: Bool
}

@MainActor @preconcurrency public protocol ButtonStyle {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency func makeBody(configuration: Self.Configuration) -> Self.Body
    typealias Configuration = ButtonStyleConfiguration
}

@MainActor @preconcurrency public protocol PrimitiveButtonStyle {
    associatedtype Body: View
}

public struct PlainButtonStyle: PrimitiveButtonStyle {
    public typealias Body = Never
    nonisolated public init() {}
}

extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    public static var plain: PlainButtonStyle { PlainButtonStyle() }
}

public struct BorderlessButtonStyle: PrimitiveButtonStyle {
    public typealias Body = Never
    nonisolated public init() {}
}

extension PrimitiveButtonStyle where Self == BorderlessButtonStyle {
    public static var borderless: BorderlessButtonStyle { BorderlessButtonStyle() }
}

public struct LabelStyleConfiguration {
    public struct Title: View {
        public var body: Never { fatalError() }
    }
    public struct Icon: View {
        public var body: Never { fatalError() }
    }
    public var title: LabelStyleConfiguration.Title { Title() }
    public var icon: LabelStyleConfiguration.Icon { Icon() }
}

@MainActor @preconcurrency public protocol LabelStyle {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency func makeBody(configuration: Self.Configuration) -> Self.Body
    typealias Configuration = LabelStyleConfiguration
}

public struct Label<Title: View, Icon: View>: View {
    nonisolated public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {}
    public var body: Never { fatalError() }
}

// MARK: - 修饰

@MainActor @preconcurrency public protocol ViewModifier {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency func body(content: Self.Content) -> Self.Body
    typealias Content = _ViewModifier_Content<Self>
}

/// `ProjectionTransform` (iOS 13): its nine numbers, the identity to begin with.
@frozen public struct ProjectionTransform: Equatable, Sendable {
    public var m11: CGFloat = 1, m12: CGFloat = 0, m13: CGFloat = 0
    public var m21: CGFloat = 0, m22: CGFloat = 1, m23: CGFloat = 0
    public var m31: CGFloat = 0, m32: CGFloat = 0, m33: CGFloat = 1
    public init() {}
}

public struct _ViewModifier_Content<Modifier: ViewModifier>: View {
    public var body: Never { fatalError() }
}

extension View {
    public func modifier<T>(_ modifier: T) -> ModifiedContent<Self, T> { ModifiedContent(content: self, modifier: modifier) }

    public func padding(_ insets: EdgeInsets) -> some View { _Modified<Self>() }
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { _Modified<Self>() }
    public func padding(_ length: CGFloat) -> some View { _Modified<Self>() }

    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { _Modified<Self>() }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil,
                      idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        _Modified<Self>()
    }
    public func fixedSize() -> some View { _Modified<Self>() }
    public func fixedSize(horizontal: Bool, vertical: Bool) -> some View { _Modified<Self>() }
    public func layoutPriority(_ value: Double) -> some View { _Modified<Self>() }
    public func layoutValue<K: LayoutValueKey>(key: K.Type, value: K.Value) -> some View { _Modified<Self>() }
    public func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping @Sendable (ViewDimensions) -> CGFloat) -> some View { _Modified<Self>() }
    public func alignmentGuide(_ g: HorizontalAlignment, computeValue: @escaping @Sendable (ViewDimensions) -> CGFloat) -> some View { _Modified<Self>() }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { _Modified<Self>() }
    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View { _Modified<Self>() }
    public func transformEffect(_ transform: CGAffineTransform) -> some View { _Modified<Self>() }
    /// `View.projectionEffect(_:)` (iOS 13).
    public func projectionEffect(_ transform: ProjectionTransform) -> some View { _Modified<Self>() }
    public func scaledToFit() -> some View { _Modified<Self>() }
    public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { _Modified<Self>() }
    public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
                                       @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }

    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _Modified<Self>() }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }
    public func overlay<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _Modified<Self>() }
    public func border<S: ShapeStyle>(_ content: S, width: CGFloat = 1) -> some View { _Modified<Self>() }
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View { _Modified<Self>() }
    public func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View { _Modified<Self>() }
    /// `View.contentShape(_:_:eoFill:)` (iOS 15).
    public func contentShape<S: Shape>(_ kind: ContentShapeKinds, _ shape: S, eoFill: Bool = false) -> some View { _Modified<Self>() }
    public func shadow(color: Color = Color("shadow"), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { _Modified<Self>() }
    public func opacity(_ opacity: Double) -> some View { _Modified<Self>() }
    /// `View.hidden()` (iOS 13).
    public func hidden() -> some View { _Modified<Self>() }
    /// `View.blur(radius:opaque:)` (iOS 13).
    public func blur(radius: CGFloat, opaque: Bool = false) -> some View { _Modified<Self>() }
    public func blendMode(_ blendMode: BlendMode) -> some View { _Modified<Self>() }

    public func font(_ font: Font?) -> some View { _Modified<Self>() }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View { _Modified<Self>() }
    public func tint(_ tint: Color?) -> some View { _Modified<Self>() }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View { _Modified<Self>() }
    public func lineSpacing(_ lineSpacing: CGFloat) -> some View { _Modified<Self>() }
    public func tracking(_ tracking: CGFloat) -> some View { _Modified<Self>() }
    public func kerning(_ kerning: CGFloat) -> some View { _Modified<Self>() }

    public func allowsHitTesting(_ enabled: Bool) -> some View { _Modified<Self>() }
    public func disabled(_ disabled: Bool) -> some View { _Modified<Self>() }
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View { _Modified<Self>() }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View { _Modified<Self>() }
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View { _Modified<Self>() }
    public func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View {
        _Modified<Self>()
    }
    public func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View {
        _Modified<Self>()
    }
    public func preferredColorScheme(_ colorScheme: ColorScheme?) -> some View { _Modified<Self>() }
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View { _Modified<Self>() }

    public func accessibilityHidden(_ hidden: Bool) -> some View { _Modified<Self>() }
    public func accessibilityLabel(_ label: Text) -> some View { _Modified<Self>() }
    public func accessibilityLabel(_ key: LocalizedStringKey) -> some View { _Modified<Self>() }
    public func accessibilityIdentifier(_ identifier: String) -> some View { _Modified<Self>() }
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { _Modified<Self>() }
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> some View { _Modified<Self>() }

    public func sheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil,
                                     @ViewBuilder content: @escaping () -> Content) -> some View { _Modified<Self>() }
    public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View { _Modified<Self>() }
    public func presentationContentInteraction(_ behavior: PresentationContentInteraction) -> some View { _Modified<Self>() }
    public func presentationBackground<S: ShapeStyle>(_ style: S) -> some View { _Modified<Self>() }
    public func presentationBackground<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        _Modified<Self>()
    }
    public func presentationCornerRadius(_ cornerRadius: CGFloat?) -> some View { _Modified<Self>() }
    public func presentationDragIndicator(_ visibility: Visibility) -> some View { _Modified<Self>() }
}

// MARK: - 预览（替身：#Preview 由类型检查脚本换成函数）

public struct PreviewTraitStub {}

/// The direction of a VoiceOver swipe on an adjustable element (`accessibilityAdjustableAction`).
public enum AccessibilityAdjustmentDirection: Sendable {
    case increment, decrement
}
