// Metal stub (iOS 26 SDK shapes) for Linux type-checking: what SceneRendering's Metal path (`FigureMetalRenderer`, the GPU mesh
// plan's phase P2) and its tests use, with the SDK's exact Swift signatures (implicitly unwrapped descriptor subscripts, optional
// factory results, `throws` on the library and pipeline factories). Nothing here renders.
import Foundation
import AppleFoundation

public enum MTLPixelFormat: UInt, Sendable {
    case invalid = 0
    case rgba8Unorm = 70
    case rgba8Unorm_srgb = 71
    case bgra8Unorm = 80
    case bgra8Unorm_srgb = 81
}

public enum MTLStorageMode: UInt, Sendable { case shared = 0, managed = 1, `private` = 2, memoryless = 3 }

public struct MTLResourceOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let storageModeShared = MTLResourceOptions(rawValue: 0)
    public static let storageModePrivate = MTLResourceOptions(rawValue: 1 << 5)
    public static let cpuCacheModeWriteCombined = MTLResourceOptions(rawValue: 1)
}

public struct MTLTextureUsage: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let shaderRead = MTLTextureUsage(rawValue: 1)
    public static let shaderWrite = MTLTextureUsage(rawValue: 2)
    public static let renderTarget = MTLTextureUsage(rawValue: 4)
}

public enum MTLPrimitiveType: UInt, Sendable { case point = 0, line, lineStrip, triangle, triangleStrip }
public enum MTLIndexType: UInt, Sendable { case uint16 = 0, uint32 }
public enum MTLLoadAction: UInt, Sendable { case dontCare = 0, load, clear }
public enum MTLStoreAction: UInt, Sendable { case dontCare = 0, store }
public enum MTLBlendFactor: UInt, Sendable { case zero = 0, one, sourceColor, oneMinusSourceColor, sourceAlpha, oneMinusSourceAlpha }
public enum MTLBlendOperation: UInt, Sendable { case add = 0, subtract, reverseSubtract, min, max }

public struct MTLClearColor: Sendable {
    public var red: Double, green: Double, blue: Double, alpha: Double
    public init() { red = 0; green = 0; blue = 0; alpha = 0 }
    public init(red: Double, green: Double, blue: Double, alpha: Double) {
        self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
    }
}

public struct MTLOrigin: Sendable {
    public var x: Int, y: Int, z: Int
    public init() { x = 0; y = 0; z = 0 }
    public init(x: Int, y: Int, z: Int) { self.x = x; self.y = y; self.z = z }
}

public struct MTLSize: Sendable {
    public var width: Int, height: Int, depth: Int
    public init() { width = 0; height = 0; depth = 0 }
    public init(width: Int, height: Int, depth: Int) { self.width = width; self.height = height; self.depth = depth }
}

public protocol MTLResource: NSObjectProtocol {
    var label: String? { get set }
    var device: any MTLDevice { get }
}

public protocol MTLBuffer: MTLResource {
    func contents() -> UnsafeMutableRawPointer
    var length: Int { get }
}

public protocol MTLTexture: MTLResource {
    var width: Int { get }
    var height: Int { get }
    var pixelFormat: MTLPixelFormat { get }
    var mipmapLevelCount: Int { get }
}

public protocol MTLFunction: NSObjectProtocol {
    var label: String? { get set }
    var name: String { get }
}

public protocol MTLLibrary: NSObjectProtocol {
    var label: String? { get set }
    func makeFunction(name functionName: String) -> (any MTLFunction)?
}

public protocol MTLRenderPipelineState: NSObjectProtocol {
    var label: String? { get }
}

// No `presentedTime` or `addPresentedHandler`: Xcode 26.3's iOS 26 SDK reports "value of type 'any CAMetalDrawable' has no member
// 'addPresentedHandler'" (the iOS Simulator builds of the round on e9de0a20; the macOS `swift test` compiled it), so the stub
// leaves them out and a use fails here as it fails in the iOS builds. stub-guard.py keeps them out (sdk-absent.txt).
public protocol MTLDrawable: NSObjectProtocol {
    func present()
    var drawableID: Int { get }
}

public typealias MTLCommandBufferHandler = @Sendable (any MTLCommandBuffer) -> Void

public protocol MTLCommandEncoder: NSObjectProtocol {
    var label: String? { get set }
    func endEncoding()
}

public protocol MTLRenderCommandEncoder: MTLCommandEncoder {
    func setRenderPipelineState(_ pipelineState: any MTLRenderPipelineState)
    func setVertexBuffer(_ buffer: (any MTLBuffer)?, offset: Int, index: Int)
    func setVertexBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int)
    func setFragmentBytes(_ bytes: UnsafeRawPointer, length: Int, index: Int)
    func setFragmentTexture(_ texture: (any MTLTexture)?, index: Int)
    func drawPrimitives(type primitiveType: MTLPrimitiveType, vertexStart: Int, vertexCount: Int)
    func drawIndexedPrimitives(
        type primitiveType: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: any MTLBuffer, indexBufferOffset: Int
    )
}

public protocol MTLBlitCommandEncoder: MTLCommandEncoder {
    func copy(
        from sourceBuffer: any MTLBuffer, sourceOffset: Int, sourceBytesPerRow: Int, sourceBytesPerImage: Int, sourceSize: MTLSize,
        to destinationTexture: any MTLTexture, destinationSlice: Int, destinationLevel: Int, destinationOrigin: MTLOrigin
    )
    func copy(
        from sourceTexture: any MTLTexture, sourceSlice: Int, sourceLevel: Int, sourceOrigin: MTLOrigin, sourceSize: MTLSize,
        to destinationBuffer: any MTLBuffer, destinationOffset: Int, destinationBytesPerRow: Int, destinationBytesPerImage: Int
    )
    func generateMipmaps(for texture: any MTLTexture)
}

public enum MTLCommandBufferStatus: UInt, @unchecked Sendable {
    case notEnqueued = 0, enqueued = 1, committed = 2, scheduled = 3, completed = 4, error = 5
}

public protocol MTLCommandBuffer: NSObjectProtocol {
    var label: String? { get set }
    var status: MTLCommandBufferStatus { get }
    func makeRenderCommandEncoder(descriptor renderPassDescriptor: MTLRenderPassDescriptor) -> (any MTLRenderCommandEncoder)?
    func makeBlitCommandEncoder() -> (any MTLBlitCommandEncoder)?
    func present(_ drawable: any MTLDrawable)
    func addCompletedHandler(_ block: @escaping MTLCommandBufferHandler)
    func commit()
    func waitUntilCompleted()
}

public protocol MTLCommandQueue: NSObjectProtocol {
    var label: String? { get set }
    func makeCommandBuffer() -> (any MTLCommandBuffer)?
}

public protocol MTLDevice: NSObjectProtocol {
    var name: String { get }
    func makeCommandQueue() -> (any MTLCommandQueue)?
    func makeLibrary(source: String, options: MTLCompileOptions?) throws -> any MTLLibrary
    func makeRenderPipelineState(descriptor: MTLRenderPipelineDescriptor) throws -> any MTLRenderPipelineState
    func makeBuffer(length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeBuffer(bytes pointer: UnsafeRawPointer, length: Int, options: MTLResourceOptions) -> (any MTLBuffer)?
    func makeTexture(descriptor: MTLTextureDescriptor) -> (any MTLTexture)?
}

public func MTLCreateSystemDefaultDevice() -> (any MTLDevice)? { nil }

open class MTLCompileOptions: NSObject {}

open class MTLTextureDescriptor: NSObject {
    open class func texture2DDescriptor(pixelFormat: MTLPixelFormat, width: Int, height: Int, mipmapped: Bool) -> MTLTextureDescriptor {
        MTLTextureDescriptor()
    }
    open var pixelFormat: MTLPixelFormat = .rgba8Unorm
    open var width: Int = 1
    open var height: Int = 1
    open var mipmapLevelCount: Int = 1
    open var usage: MTLTextureUsage = .shaderRead
    open var storageMode: MTLStorageMode = .shared
}

open class MTLRenderPipelineColorAttachmentDescriptor: NSObject {
    open var pixelFormat: MTLPixelFormat = .invalid
    open var isBlendingEnabled: Bool = false
    open var sourceRGBBlendFactor: MTLBlendFactor = .one
    open var destinationRGBBlendFactor: MTLBlendFactor = .zero
    open var rgbBlendOperation: MTLBlendOperation = .add
    open var sourceAlphaBlendFactor: MTLBlendFactor = .one
    open var destinationAlphaBlendFactor: MTLBlendFactor = .zero
    open var alphaBlendOperation: MTLBlendOperation = .add
}

open class MTLRenderPipelineColorAttachmentDescriptorArray: NSObject {
    open subscript(attachmentIndex: Int) -> MTLRenderPipelineColorAttachmentDescriptor! {
        get { MTLRenderPipelineColorAttachmentDescriptor() }
        set {}
    }
}

open class MTLRenderPipelineDescriptor: NSObject {
    open var label: String?
    open var vertexFunction: (any MTLFunction)?
    open var fragmentFunction: (any MTLFunction)?
    open var colorAttachments: MTLRenderPipelineColorAttachmentDescriptorArray { MTLRenderPipelineColorAttachmentDescriptorArray() }
}

open class MTLRenderPassColorAttachmentDescriptor: NSObject {
    open var texture: (any MTLTexture)?
    open var loadAction: MTLLoadAction = .dontCare
    open var storeAction: MTLStoreAction = .dontCare
    open var clearColor: MTLClearColor = MTLClearColor()
}

open class MTLRenderPassColorAttachmentDescriptorArray: NSObject {
    open subscript(attachmentIndex: Int) -> MTLRenderPassColorAttachmentDescriptor! {
        get { MTLRenderPassColorAttachmentDescriptor() }
        set {}
    }
}

open class MTLRenderPassDescriptor: NSObject {
    open var colorAttachments: MTLRenderPassColorAttachmentDescriptorArray { MTLRenderPassColorAttachmentDescriptorArray() }
}
