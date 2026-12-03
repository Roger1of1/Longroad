// SwiftUI surface, sixth batch (3 December 2026, the drawn figure on sloped ground): SwiftUI's Metal shaders, introduced in iOS 17
// (`ShaderLibrary`, `ShaderFunction`, `Shader`, `Shader.Argument`, and the view's `colorEffect`, `distortionEffect` and
// `layerEffect`), with the iOS 26 SDK's signatures as SwiftUI's interface declares them. Used by SceneRendering's
// `SceneStandOnSlope` and `SceneFigureFrames.slopeShaders`, and the app's `DrawnHome`. Only the overloads the code may reach are
// declared (an argument of an image, a colour or data is left out). Not yet through a Mac round: the first round after
// `claude/ground-contact` is their check.
import Foundation
import CoreGraphics

/// A Metal shader library (iOS 17): the app's default one, a bundle's, or one from a metallib's data or file. Its functions are
/// looked up by name (`subscript(dynamicMember:)`, or `ShaderFunction(library:name:)`).
@frozen @dynamicMemberLookup public struct ShaderLibrary: Equatable, @unchecked Sendable {
    public static let `default`: ShaderLibrary = ShaderLibrary(stub: ())
    public static func bundle(_ bundle: Bundle) -> ShaderLibrary { ShaderLibrary(stub: ()) }
    public init(data: Data) {}
    public init(url: URL) {}
    private init(stub: Void) {}
    public subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction(library: self, name: name) }
    public static subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction(library: .default, name: name) }
}

/// A function of a shader library (iOS 17), called with its arguments to make a `Shader`.
@frozen @dynamicCallable public struct ShaderFunction: Equatable {
    public var library: ShaderLibrary
    public var name: String
    public init(library: ShaderLibrary, name: String) {
        self.library = library
        self.name = name
    }
    public func dynamicallyCall(withArguments args: [Shader.Argument]) -> Shader { Shader(function: self, arguments: args) }
}

/// A shader function with its arguments (iOS 17).
@frozen public struct Shader: Equatable, @unchecked Sendable {
    @frozen public struct Argument: Equatable, Sendable {
        private init() {}
        public static func float<T: BinaryFloatingPoint>(_ x: T) -> Shader.Argument { Argument() }
        public static func float2<T: BinaryFloatingPoint>(_ x: T, _ y: T) -> Shader.Argument { Argument() }
        public static func float3<T: BinaryFloatingPoint>(_ x: T, _ y: T, _ z: T) -> Shader.Argument { Argument() }
        public static func float4<T: BinaryFloatingPoint>(_ x: T, _ y: T, _ z: T, _ w: T) -> Shader.Argument { Argument() }
        public static func float2(_ point: CGPoint) -> Shader.Argument { Argument() }
        public static func float2(_ size: CGSize) -> Shader.Argument { Argument() }
        public static func float2(_ vector: CGVector) -> Shader.Argument { Argument() }
        public static func floatArray(_ array: [Float]) -> Shader.Argument { Argument() }
        public static var boundingRect: Shader.Argument { Argument() }
    }

    public var function: ShaderFunction
    public var arguments: [Shader.Argument]
    public var dithersColor: Bool = false
    public init(function: ShaderFunction, arguments: [Shader.Argument]) {
        self.function = function
        self.arguments = arguments
    }
}

extension View {
    /// The shader as a filter on the colour of each pixel (iOS 17).
    public func colorEffect(_ shader: Shader, isEnabled: Bool = true) -> some View { _Modified<Self>() }
    /// The shader as a geometric distortion of where each pixel is drawn from (iOS 17).
    public func distortionEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View { _Modified<Self>() }
    /// The shader over the view's rasterized layer (iOS 17).
    public func layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View { _Modified<Self>() }
}
