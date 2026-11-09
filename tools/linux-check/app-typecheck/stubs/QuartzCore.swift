// QuartzCore stub (iOS 26 SDK shapes) for Linux type-checking: the host clock, the layer types and the display link that
// SceneRendering's Metal path (`FigureMetalView`, the GPU mesh plan's phase P2) and `SceneFrameLog` use. UIKit re-exports it, as
// the SDK's UIKit does. `CADisplayLink(target:selector:)` is left out: selectors need the Objective-C runtime, and the code that
// makes a link is under `#if _runtime(_ObjC)`.
import Foundation
import AppleFoundation
import CoreGraphics
import Metal

public func CACurrentMediaTime() -> CFTimeInterval { 0 }

public struct CALayerContentsGravity: Hashable, RawRepresentable, Sendable {
    public var rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let resize = CALayerContentsGravity(rawValue: "resize")
    public static let topLeft = CALayerContentsGravity(rawValue: "topLeft")
    public static let center = CALayerContentsGravity(rawValue: "center")
}

open class CALayer: NSObject {
    public override init() { super.init() }
    open var bounds: CGRect = .zero
    open var position: CGPoint = .zero
    open var frame: CGRect = .zero
    open var isOpaque: Bool = false
    open var opacity: Float = 1
    open var isHidden: Bool = false
    open var contentsScale: CGFloat = 1
    open var contentsGravity: CALayerContentsGravity = .resize
    open var masksToBounds: Bool = false
    open var mask: CALayer?
    open func setNeedsDisplay() {}
}

public protocol CAMetalDrawable: MTLDrawable {
    var texture: any MTLTexture { get }
    var layer: CAMetalLayer { get }
}

open class CAMetalLayer: CALayer {
    open var device: (any MTLDevice)?
    open var pixelFormat: MTLPixelFormat = .bgra8Unorm
    open var framebufferOnly: Bool = true
    open var drawableSize: CGSize = .zero
    open var maximumDrawableCount: Int = 3
    open var presentsWithTransaction: Bool = false
    open var allowsNextDrawableTimeout: Bool = true
    open var colorspace: CGColorSpace?
    open func nextDrawable() -> (any CAMetalDrawable)? { nil }
}

public struct CAFrameRateRange: Equatable, Sendable {
    public var minimum: Float
    public var maximum: Float
    public var preferred: Float?
    public init(minimum: Float, maximum: Float, preferred: Float?) {
        self.minimum = minimum
        self.maximum = maximum
        self.preferred = preferred
    }
    public static let `default` = CAFrameRateRange(minimum: 0, maximum: 0, preferred: 0)
}

open class CADisplayLink: NSObject {
    open var timestamp: CFTimeInterval { 0 }
    open var targetTimestamp: CFTimeInterval { 0 }
    open var duration: CFTimeInterval { 0 }
    open var isPaused: Bool = false
    open var preferredFrameRateRange: CAFrameRateRange = .default
    open func add(to runloop: RunLoop, forMode mode: RunLoop.Mode) {}
    open func remove(from runloop: RunLoop, forMode mode: RunLoop.Mode) {}
    open func invalidate() {}
}
