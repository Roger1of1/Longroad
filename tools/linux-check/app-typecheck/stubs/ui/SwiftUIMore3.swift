// SwiftUI surface, third batch (iOS 26 SDK signatures).
import Foundation
import CoreGraphics
#if canImport(CoreText)
import CoreText
extension Font {
    /// A font from a CoreText font (`NotebookFont.LiningRole`: a bundled face with OpenType features). The tests that run on Linux
    /// (../../../app-tests) are built without CoreText: there are no fonts to measure, and a test asks for it before it measures.
    nonisolated public init(_ font: CTFont) { self.init() }
}
#endif

extension Font {
    public func monospaced() -> Font { self }
}
extension Label where Title == Text, Icon == Image {
    nonisolated public init(_ titleKey: LocalizedStringKey, systemImage name: String) { fatalError() }
    @_disfavoredOverload nonisolated public init<S: StringProtocol>(_ title: S, systemImage name: String) { fatalError() }
    nonisolated public init(_ titleKey: LocalizedStringKey, image name: String) { fatalError() }
}
extension Shape where Self == Capsule {
    public static var capsule: Capsule { Capsule() }
}
extension Shape where Self == Circle {
    public static var circle: Circle { Circle() }
}
extension View {
    @_disfavoredOverload public func accessibilityHint<S: StringProtocol>(_ hint: S) -> some View { _Modified<Self>() }
}

// Watercolor renderer (24 October 2026)
extension EnvironmentValues {
    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get { held[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
        set { held[ObjectIdentifier(key)] = newValue }
    }
}
extension Image {
    public enum Orientation: UInt8, Sendable { case up, upMirrored, down, downMirrored, left, leftMirrored, right, rightMirrored }
    nonisolated public init(decorative cgImage: CGImage, scale: CGFloat, orientation: Image.Orientation = .up) { self.init("") }
}
extension View {
    public func saturation(_ amount: Double) -> some View { _Modified<Self>() }
}
extension LinearGradient {
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) { self.init(colors: [], startPoint: startPoint, endPoint: endPoint) }
}
extension View {
    public func mask<Mask: View>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> Mask) -> some View { _Modified<Self>() }
    /// Home's picture painted on the page (D-UI-14 P1): the rim multiplies the picture only.
    public func compositingGroup() -> some View { _Modified<Self>() }
    /// The picture's light through the day (D-UI-17): the sun's and the figure's multiply. SDK: SwiftUI's
    /// `View.colorMultiply(_ color: Color) -> some View` (iOS 13+, in the iOS 26 SDK's SwiftUI interface).
    public func colorMultiply(_ color: Color) -> some View { _Modified<Self>() }
}
extension Angle {
    public static func radians(_ r: Double) -> Angle { .degrees(r * 180 / .pi) }
}
extension Color {
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    nonisolated public init(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) { self.init("") }
    nonisolated public init(_ colorSpace: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) { self.init("") }
}
extension View {
    public func clipped(antialiased: Bool = false) -> some View { _Modified<Self>() }
}
extension UnitPoint {
    public init(x: CGFloat, y: CGFloat) { self.init() }
}

// The figure drawn from its parts (28 October 2026): images through a graphics context, strip by strip.
extension GraphicsContext {
    public struct ResolvedImage {
        public var size: CGSize { .zero }
        public let baseline: CGFloat = 0
        public var shading: GraphicsContext.Shading?
    }
    public func resolve(_ image: Image) -> GraphicsContext.ResolvedImage { ResolvedImage() }
    public func draw(_ image: GraphicsContext.ResolvedImage, in rect: CGRect, style: FillStyle = FillStyle()) {}
    public func draw(_ image: GraphicsContext.ResolvedImage, at point: CGPoint, anchor: UnitPoint = .center) {}
    public func draw(_ image: Image, in rect: CGRect, style: FillStyle = FillStyle()) {}
    public func draw(_ image: Image, at point: CGPoint, anchor: UnitPoint = .center) {}
    public mutating func concatenate(_ matrix: CGAffineTransform) {}
    /// The widget's light picture lays the pool of shadow plainly (7 December 2026): its pigment multiplied by the hill's colour.
    public struct Filter: Sendable {
        public static func colorMultiply(_ color: Color) -> GraphicsContext.Filter { Filter() }
    }
    public struct FilterOptions: OptionSet, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }
        public init() { rawValue = 0 }
    }
    public mutating func addFilter(_ filter: GraphicsContext.Filter, options: GraphicsContext.FilterOptions = FilterOptions()) {}
    /// The context's own blend modes (the walk, 28 October 2026: a part's strips replace each other with `.copy`).
    public struct BlendMode: RawRepresentable, Equatable {
        public let rawValue: Int32
        public init(rawValue: Int32) { self.rawValue = rawValue }
        public static var normal: GraphicsContext.BlendMode { BlendMode(rawValue: 0) }
        public static var multiply: GraphicsContext.BlendMode { BlendMode(rawValue: 1) }
        public static var screen: GraphicsContext.BlendMode { BlendMode(rawValue: 2) }
        public static var clear: GraphicsContext.BlendMode { BlendMode(rawValue: 16) }
        public static var copy: GraphicsContext.BlendMode { BlendMode(rawValue: 17) }
        public static var sourceIn: GraphicsContext.BlendMode { BlendMode(rawValue: 18) }
        public static var destinationOver: GraphicsContext.BlendMode { BlendMode(rawValue: 21) }
        public static var destinationOut: GraphicsContext.BlendMode { BlendMode(rawValue: 23) }
    }
}
extension Image {
    public enum Interpolation: Sendable, Hashable { case none, low, medium, high }
    public func interpolation(_ interpolation: Image.Interpolation) -> Image { self }
    public func antialiased(_ isAntialiased: Bool) -> Image { self }
}

// Home's walk holds while out of sight (30 October 2026): the figure's clock reads the scroll view's bounds, and the session-end
// sheet reports its height.
public protocol CoordinateSpaceProtocol {}
public struct NamedCoordinateSpace: CoordinateSpaceProtocol, Equatable {
    public static func == (a: Self, b: Self) -> Bool { true }
}
public struct GlobalCoordinateSpace: CoordinateSpaceProtocol {}
extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    public static var scrollView: NamedCoordinateSpace { NamedCoordinateSpace() }
}
extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace {
    public static var global: GlobalCoordinateSpace { GlobalCoordinateSpace() }
}
extension GeometryProxy {
    public func frame(in coordinateSpace: some CoordinateSpaceProtocol) -> CGRect { .zero }
    public func bounds(of coordinateSpace: NamedCoordinateSpace) -> CGRect? { nil }
}
extension View {
    /// The strictest reading of the SDK's signature: a `@Sendable` transform and a `Sendable` value.
    public func onGeometryChange<T: Equatable & Sendable>(
        for type: T.Type, of transform: @escaping @Sendable (GeometryProxy) -> T, action: @escaping (_ newValue: T) -> Void
    ) -> some View { _Modified<Self>() }
    public func presentationDetents(_ detents: Set<PresentationDetent>, selection: Binding<PresentationDetent>) -> some View {
        _Modified<Self>()
    }
}

// "See an example" (31 October 2026): the example covers the page it opens from.
extension View {
    public func fullScreenCover<Content: View>(
        isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content
    ) -> some View { _Modified<Self>() }
}

// Bold Text (3 November 2026): the Field Notebook faces follow the legibility weight (`NotebookFont.role(for:_:)`).
public enum LegibilityWeight: Hashable, Sendable {
    case regular
    case bold
}
extension EnvironmentValues {
    public var legibilityWeight: LegibilityWeight? { get { nil } set {} }
}
