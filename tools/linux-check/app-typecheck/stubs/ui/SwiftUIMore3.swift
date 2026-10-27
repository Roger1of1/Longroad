// SwiftUI surface, third batch (iOS 26 SDK signatures).
import Foundation
import CoreGraphics
import CoreText

extension Font {
    public func monospaced() -> Font { self }
    /// A font from a CoreText font (`NotebookFont.LiningRole`: a bundled face with OpenType features).
    nonisolated public init(_ font: CTFont) { self.init() }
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
        get { fatalError() }
        set {}
    }
}
extension Image {
    public enum Orientation: UInt8, Sendable { case up, upMirrored, down, downMirrored, left, leftMirrored, right, rightMirrored }
    nonisolated public init(decorative cgImage: CGImage, scale: CGFloat, orientation: Image.Orientation = .up) { fatalError() }
}
extension View {
    public func saturation(_ amount: Double) -> some View { _Modified<Self>() }
}
extension LinearGradient {
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) { fatalError() }
}
extension View {
    public func mask<Mask: View>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> Mask) -> some View { _Modified<Self>() }
    /// Home's picture painted on the page (D-UI-14 P1): the rim multiplies the picture only.
    public func compositingGroup() -> some View { _Modified<Self>() }
    /// The recessed well's inner shadow (D-UI-15, revised).
    public func blur(radius: CGFloat, opaque: Bool = false) -> some View { _Modified<Self>() }
}
extension Angle {
    public static func radians(_ r: Double) -> Angle { .degrees(r * 180 / .pi) }
}
extension Color {
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    nonisolated public init(_ colorSpace: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) { fatalError() }
}
extension View {
    public func clipped(antialiased: Bool = false) -> some View { _Modified<Self>() }
}
extension UnitPoint {
    public init(x: CGFloat, y: CGFloat) { self.init() }
}
