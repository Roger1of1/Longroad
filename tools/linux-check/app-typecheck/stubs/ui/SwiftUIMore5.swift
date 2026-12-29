// SwiftUI surface, fifth batch (10 November 2026, the notebook's motion; iOS 26 SDK signatures, each with the iOS version that
// introduced it). Evidence: the SDK's SwiftUI and SwiftUICore interfaces as documented by Apple; none of these has been through
// a Mac round yet, so the first round after this lane is their check (docs/specs/notebook-motion.md lists them).
import Foundation
import CoreGraphics

// MARK: - Animatable data (iOS 13)

public protocol VectorArithmetic: AdditiveArithmetic {
    mutating func scale(by rhs: Double)
    var magnitudeSquared: Double { get }
}

extension Double: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= rhs }
    public var magnitudeSquared: Double { self * self }
}

extension Float: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= Float(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}

extension CGFloat: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= CGFloat(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}

@frozen public struct EmptyAnimatableData: VectorArithmetic {
    @inlinable public init() {}
    @inlinable public static var zero: EmptyAnimatableData { EmptyAnimatableData() }
    @inlinable public static func += (lhs: inout EmptyAnimatableData, rhs: EmptyAnimatableData) {}
    @inlinable public static func -= (lhs: inout EmptyAnimatableData, rhs: EmptyAnimatableData) {}
    @inlinable public static func + (lhs: EmptyAnimatableData, rhs: EmptyAnimatableData) -> EmptyAnimatableData { .zero }
    @inlinable public static func - (lhs: EmptyAnimatableData, rhs: EmptyAnimatableData) -> EmptyAnimatableData { .zero }
    @inlinable public mutating func scale(by rhs: Double) {}
    @inlinable public var magnitudeSquared: Double { 0 }
    public static func == (a: EmptyAnimatableData, b: EmptyAnimatableData) -> Bool { true }
}

@frozen public struct AnimatablePair<First, Second>: VectorArithmetic where First: VectorArithmetic, Second: VectorArithmetic {
    public var first: First
    public var second: Second
    @inlinable public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
    @inlinable public static var zero: AnimatablePair<First, Second> { AnimatablePair(First.zero, Second.zero) }
    @inlinable public static func += (lhs: inout AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) {
        lhs.first += rhs.first
        lhs.second += rhs.second
    }
    @inlinable public static func -= (lhs: inout AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) {
        lhs.first -= rhs.first
        lhs.second -= rhs.second
    }
    @inlinable public static func + (lhs: AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) -> AnimatablePair<First, Second> {
        AnimatablePair(lhs.first + rhs.first, lhs.second + rhs.second)
    }
    @inlinable public static func - (lhs: AnimatablePair<First, Second>, rhs: AnimatablePair<First, Second>) -> AnimatablePair<First, Second> {
        AnimatablePair(lhs.first - rhs.first, lhs.second - rhs.second)
    }
    @inlinable public mutating func scale(by rhs: Double) {
        first.scale(by: rhs)
        second.scale(by: rhs)
    }
    @inlinable public var magnitudeSquared: Double { first.magnitudeSquared + second.magnitudeSquared }
    public static func == (a: AnimatablePair<First, Second>, b: AnimatablePair<First, Second>) -> Bool {
        a.first == b.first && a.second == b.second
    }
}

extension Animatable where Self: VectorArithmetic {
    public var animatableData: Self {
        get { self }
        set { self = newValue }
    }
}

extension Animatable where Self.AnimatableData == EmptyAnimatableData {
    public var animatableData: EmptyAnimatableData {
        get { EmptyAnimatableData() }
        set {}
    }
}

// MARK: - A stroke drawn part of the way (iOS 13)

@frozen public struct _TrimmedShape<S>: Shape where S: Shape {
    public var shape: S
    public var startFraction: CGFloat
    public var endFraction: CGFloat
    @inlinable public init(shape: S, startFraction: CGFloat = 0, endFraction: CGFloat = 1) {
        self.shape = shape
        self.startFraction = startFraction
        self.endFraction = endFraction
    }
    nonisolated public func path(in rect: CGRect) -> Path { shape.path(in: rect).trimmedPath(from: startFraction, to: endFraction) }
    public typealias AnimatableData = AnimatablePair<S.AnimatableData, AnimatablePair<CGFloat, CGFloat>>
    nonisolated public var animatableData: AnimatableData {
        get { AnimatablePair(shape.animatableData, AnimatablePair(startFraction, endFraction)) }
        set {
            shape.animatableData = newValue.first
            startFraction = newValue.second.first
            endFraction = newValue.second.second
        }
    }
}

extension Shape {
    /// SDK: `@inlinable public func trim(from startFraction: CGFloat = 0, to endFraction: CGFloat = 1) -> some Shape`.
    @inlinable public func trim(from startFraction: CGFloat = 0, to endFraction: CGFloat = 1) -> some Shape {
        _TrimmedShape(shape: self, startFraction: startFraction, endFraction: endFraction)
    }
}

// MARK: - Haptics through the SDK's own feedback API (iOS 17)

public struct SensoryFeedback: Equatable, Sendable {
    public static let success = SensoryFeedback()
    public static let warning = SensoryFeedback()
    public static let error = SensoryFeedback()
    public static let selection = SensoryFeedback()
    public static let increase = SensoryFeedback()
    public static let decrease = SensoryFeedback()
    public static let start = SensoryFeedback()
    public static let stop = SensoryFeedback()
    public static let alignment = SensoryFeedback()
    public static let levelChange = SensoryFeedback()
    public static let impact = SensoryFeedback()
    public static func impact(weight: SensoryFeedback.Weight = .medium, intensity: Double = 1.0) -> SensoryFeedback { SensoryFeedback() }
    public static func impact(flexibility: SensoryFeedback.Flexibility, intensity: Double = 1.0) -> SensoryFeedback { SensoryFeedback() }
    public struct Weight: Equatable, Sendable {
        public static let light = Weight()
        public static let medium = Weight()
        public static let heavy = Weight()
    }
    public struct Flexibility: Equatable, Sendable {
        public static let rigid = Flexibility()
        public static let solid = Flexibility()
        public static let soft = Flexibility()
    }
}

extension View {
    public func sensoryFeedback<T>(_ feedback: SensoryFeedback, trigger: T) -> some View where T: Equatable { _Modified<Self>() }
    public func sensoryFeedback<T>(
        _ feedback: SensoryFeedback, trigger: T, condition: @escaping (_ oldValue: T, _ newValue: T) -> Bool
    ) -> some View where T: Equatable { _Modified<Self>() }
    public func sensoryFeedback<T>(
        trigger: T, _ feedback: @escaping (_ oldValue: T, _ newValue: T) -> SensoryFeedback?
    ) -> some View where T: Equatable { _Modified<Self>() }
}

// MARK: - A shade lighter or darker (iOS 13)

extension View {
    /// SDK: `@inlinable nonisolated public func brightness(_ amount: Double) -> some View`.
    public func brightness(_ amount: Double) -> some View { _Modified<Self>() }
}

// MARK: - A drag beside a scroll view's own (iOS 13; `some CoordinateSpaceProtocol` iOS 17)

@MainActor @preconcurrency public protocol Gesture<Value> {
    associatedtype Value
    associatedtype Body: Gesture
    @MainActor @preconcurrency var body: Self.Body { get }
}

extension Never: Gesture {
    public typealias Value = Never
}

public struct LocalCoordinateSpace: CoordinateSpaceProtocol {
    public init() {}
}

extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace {
    public static var local: LocalCoordinateSpace { LocalCoordinateSpace() }
}

// A tap heard in the page's own coordinates from inside a scroll view (25 December 2026).
extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    public static func named(_ name: some Hashable) -> NamedCoordinateSpace { NamedCoordinateSpace() }
}
extension View {
    nonisolated public func coordinateSpace(_ name: NamedCoordinateSpace) -> some View { _Modified<Self>() }
    nonisolated public func onTapGesture(
        count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol = .local, perform action: @escaping (CGPoint) -> Void
    ) -> some View { _Modified<Self>() }
}

public struct DragGesture: Gesture {
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var location: CGPoint
        public var startLocation: CGPoint
        public var translation: CGSize { .zero }
        public var velocity: CGSize { .zero }
        public var predictedEndLocation: CGPoint { .zero }
        public var predictedEndTranslation: CGSize { .zero }
    }
    public var minimumDistance: CGFloat
    nonisolated public init(minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol = .local) {
        self.minimumDistance = minimumDistance
    }
    public var body: Never { fatalError() }
}

public struct _EndedGesture<Content>: Gesture where Content: Gesture {
    public typealias Value = Content.Value
    public var body: Never { fatalError() }
}

public struct _ChangedGesture<Content>: Gesture where Content: Gesture, Content.Value: Equatable {
    public typealias Value = Content.Value
    public var body: Never { fatalError() }
}

extension Gesture {
    public func onEnded(_ action: @escaping (Self.Value) -> Void) -> _EndedGesture<Self> { fatalError() }
}

extension Gesture where Self.Value: Equatable {
    public func onChanged(_ action: @escaping (Self.Value) -> Void) -> _ChangedGesture<Self> { fatalError() }
}

public struct GestureMask: OptionSet, Sendable {
    public let rawValue: UInt32
    nonisolated public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let none: GestureMask = []
    public static let gesture = GestureMask(rawValue: 1)
    public static let subviews = GestureMask(rawValue: 2)
    public static let all: GestureMask = [.gesture, .subviews]
}

extension View {
    public func simultaneousGesture<T>(_ gesture: T, including mask: GestureMask = .all) -> some View where T: Gesture { _Modified<Self>() }
}

// The drawn-figure widget prototype's loop (18 November 2026, `Widget/DrawnFigure/`), as the iOS 26 SDK's SwiftUI interface
// declares them: `static func custom(_ name: String, fixedSize: CGFloat) -> Font` (iOS 14), `var isLuminanceReduced: Bool
// { get set }` (iOS 16) and `var layoutDirection: LayoutDirection { get set }` with `enum LayoutDirection { case leftToRight,
// rightToLeft }` (iOS 13); the standalone widget MVP (examples/widget-animation-mvp/Shared/RunnerGlyph.swift) built against the
// SDK with the first and the last.
extension Font {
    public static func custom(_ name: String, fixedSize: CGFloat) -> Font { Font() }
}

public enum LayoutDirection: Hashable, CaseIterable, Sendable {
    case leftToRight, rightToLeft
}

extension EnvironmentValues {
    public var isLuminanceReduced: Bool { get { false } set {} }
    public var layoutDirection: LayoutDirection { get { .leftToRight } set {} }
}

// MARK: - The Notebook pulled up by hand (26 November 2026, `App/Home/Scene/NotebookPull.swift`)
//
// As the iOS 26 SDK's SwiftUI interface declares them: `@propertyWrapper @frozen struct GestureState<Value>: DynamicProperty`
// (iOS 13) with `init(wrappedValue:)`, `init(wrappedValue:resetTransaction:)`, a read-only `wrappedValue` and a `projectedValue`
// of its own type; `Gesture.updating(_:body:)` returning `GestureStateGesture<Self, State>` (iOS 13); `View.gesture(_:including:)`
// (iOS 13); `struct Transaction` with `init()`, `init(animation:)`, `animation` and `disablesAnimations`, and
// `withTransaction(_:_:)` (iOS 13); `struct UnevenRoundedRectangle: Shape` with its four radii and style (iOS 16).

@propertyWrapper public struct GestureState<Value>: DynamicProperty {
    nonisolated public init(wrappedValue: Value) { fatalError() }
    nonisolated public init(wrappedValue: Value, resetTransaction: Transaction) { fatalError() }
    public var wrappedValue: Value { fatalError() }
    public var projectedValue: GestureState<Value> { self }
}

public struct Transaction {
    nonisolated public init() {}
    nonisolated public init(animation: Animation?) {}
    public var animation: Animation? { get { nil } set {} }
    public var disablesAnimations: Bool { get { false } set {} }
}

public func withTransaction<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows -> Result {
    try body()
}

public struct GestureStateGesture<Base, State>: Gesture where Base: Gesture {
    public typealias Value = Base.Value
    public var body: Never { fatalError() }
}

extension Gesture {
    public func updating<State>(
        _ state: GestureState<State>, body: @escaping (Self.Value, inout State, inout Transaction) -> Void
    ) -> GestureStateGesture<Self, State> { fatalError() }
}

extension View {
    public func gesture<T>(_ gesture: T, including mask: GestureMask = .all) -> some View where T: Gesture { _Modified<Self>() }
}

public struct UnevenRoundedRectangle: Shape {
    nonisolated public init(
        topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0,
        topTrailingRadius: CGFloat = 0, style: RoundedCornerStyle = .continuous
    ) {}
    nonisolated public func path(in rect: CGRect) -> Path { Path() }
}

// MARK: - The moving drawn figure's words as its accessibility label (2 December 2026, `Widget/DrawnFigure/DrawnFigureWidget.swift`)
//
// As the iOS 26 SDK's SwiftUI interface declares them: `struct RedactionReasons: OptionSet` with `rawValue: Int`,
// `init(rawValue:)` and the static members `placeholder` (iOS 14), `privacy` (iOS 15) and `invalidated` (iOS 17); and
// `var redactionReasons: RedactionReasons { get set }` on `EnvironmentValues` (iOS 14).

public struct RedactionReasons: OptionSet, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let placeholder = RedactionReasons(rawValue: 1 << 0)
    public static let privacy = RedactionReasons(rawValue: 1 << 1)
    public static let invalidated = RedactionReasons(rawValue: 1 << 2)
}

extension EnvironmentValues {
    public var redactionReasons: RedactionReasons { get { [] } set {} }
}

// MARK: - A control whose place is a rectangle for fingers (29 December 2026, `Widget/DrawnFigure/TouchTestWidget.swift`)

/// `ContentShapeKinds` (iOS 15), the kinds this code names.
public struct ContentShapeKinds: OptionSet, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let interaction = ContentShapeKinds(rawValue: 1 << 0)
}
