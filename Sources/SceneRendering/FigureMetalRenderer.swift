#if canImport(Metal)
import CoreGraphics
import FigureRig
import Foundation
import ImageIO
import Metal
import Synchronization
#if canImport(QuartzCore)
import QuartzCore
#endif

/// Draws the moving figure's mesh frames with Metal (the GPU mesh plan, docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md,
/// phase P2; the DEBUG switch `-DVFigureRenderer metal`, `SceneFigureRenderer`). A thin encoder: every decision (which part, which
/// image, which triangles, where) is the pure draw list's (`FigureMeshArt.drawList`, FigureRig, tested on Linux); this type only
/// uploads and encodes it.
///
/// - **Made once, off the main thread** (`prepared()`): the shader compiled from source at first use
///   (`makeLibrary(source:options:)`, so `swift build` and `swift test` need no `.metal` step), the pipeline, the part and
///   attachment images decoded into premultiplied, mipmapped textures, the mesh's fixed index buffer and three vertex buffers.
/// - **Colour, as `Canvas`** (the plan's risk 2): `Canvas` blends encoded (non-linear) values. The images are decoded into an
///   sRGB bitmap with premultiplied alpha and uploaded as `rgba8Unorm`, not `rgba8Unorm_srgb`; the target is `bgra8Unorm`, not
///   `_srgb`; the blend is `one, oneMinusSourceAlpha`, as `lab/figure-gl.js` blends. So the GPU blends the same encoded values,
///   and the layer is told they are sRGB (`FigureMetalView`).
/// - **Filtering:** trilinear (`mip_filter::linear`) with a level-of-detail bias of `mipBias`: at Home's density (the images hold
///   about 1.3 texels per device pixel) it samples the full-size image bilinearly, close to the strips' high-quality
///   interpolation, and smaller drawings get the mipmaps. P3's pixel comparison is where to tune it.
/// - **A frame:** one render pass cleared to transparent, one pipeline, one draw call per part (about 20), the vertex data
///   (`FigureMeshVertex`, 16 bytes each, about 44 KB) written into the next of three shared buffers. A frame for which no buffer is
///   free is skipped, never waited for on the main thread. A rigid part that a version 5 deformation bends is a triangle list of
///   its lattice (`FigureMeshDraw.Primitive.vertices`).
final class FigureMetalRenderer: @unchecked Sendable {
    /// The drawable's pixel format (non-sRGB: blending on encoded values, as `Canvas`).
    static let pixelFormat: MTLPixelFormat = .bgra8Unorm
    /// The textures' pixel format (premultiplied, encoded values).
    static let texturePixelFormat: MTLPixelFormat = .rgba8Unorm
    /// Frames in flight: one per vertex buffer.
    static let buffers = 3
    /// The sampler's level-of-detail bias (the shader's `bias`).
    static let mipBias: Float = -0.5

    /// The shader (Metal Shading Language), compiled at first use. `FigureVertex` and `FigureClip` are FigureRig's
    /// `FigureMeshVertex` and `FigureClipTransform` (`MeshDrawListTests.layout` holds their layout).
    static let shaderSource: String = """
    #include <metal_stdlib>
    using namespace metal;

    struct FigureVertex { float2 position; float2 uv; };
    struct FigureClip { float2 x; float2 y; float2 t; };
    struct FigureFragment { float4 position [[position]]; float2 uv; };

    vertex FigureFragment figure_vertex(uint vid [[vertex_id]], const device FigureVertex *vertices [[buffer(0)]],
                                        constant FigureClip &clip [[buffer(1)]]) {
        FigureVertex v = vertices[vid];
        FigureFragment out;
        out.position = float4(clip.x * v.position.x + clip.y * v.position.y + clip.t, 0.0, 1.0);
        out.uv = v.uv;
        return out;
    }

    fragment float4 figure_fragment(FigureFragment in [[stage_in]], texture2d<float> art [[texture(0)]],
                                    constant float &mipBias [[buffer(0)]]) {
        constexpr sampler trilinear(filter::linear, mip_filter::linear, address::clamp_to_edge);
        return art.sample(trilinear, in.uv, bias(mipBias));
    }
    """

    let device: any MTLDevice
    let art: FigureMeshArt
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLRenderPipelineState
    private let indexBuffer: any MTLBuffer
    private let vertexBuffers: [any MTLBuffer]
    private let textures: [FigureMeshArt.Image: any MTLTexture]
    /// Frees a vertex buffer when the GPU is done with it.
    private let free = DispatchSemaphore(value: FigureMetalRenderer.buffers)
    /// The vertex buffer the next frame writes (only `draw`'s caller, the main thread, moves it).
    private let next = Mutex(0)
    /// How long the first-use work took (s), for the frame log.
    let preparationSeconds: Double

    /// Whether this device has Metal (cached).
    static let isSupported: Bool = MTLCreateSystemDefaultDevice() != nil

    /// Whether the renderer could not be made in this process (`prepared()` gave nil: no device, a shader that did not compile,
    /// a buffer or texture that could not be made). The figure layer then stays on `Canvas` (`FigureMetalLayer.isAvailable`), and a
    /// Metal layer already on screen falls back to it (`FigureMetalView`'s `unavailable`), so the figure is never left blank.
    static var isUnavailable: Bool { unavailable.withLock { $0 } }
    private static let unavailable = Mutex(false)

    private static let preparation = Mutex<Task<FigureMetalRenderer?, Never>?>(nil)

    /// The renderer, made once per process off the main thread, or nil where Metal is missing or the shader or the art failed
    /// (the error is printed once). The first call starts the work; every call waits for the same result.
    static func prepared() async -> FigureMetalRenderer? {
        let task: Task<FigureMetalRenderer?, Never> = preparation.withLock { slot in
            if let running = slot { return running }
            let made = Task.detached(priority: .userInitiated) { () -> FigureMetalRenderer? in
                var renderer: FigureMetalRenderer?
                if let device = MTLCreateSystemDefaultDevice() {
                    do {
                        renderer = try FigureMetalRenderer(device: device)
                    } catch {
                        print("[figure-metal] the renderer could not be made: \(error)")
                    }
                }
                if renderer == nil { FigureMetalRenderer.unavailable.withLock { $0 = true } }
                return renderer
            }
            slot = made
            return made
        }
        return await task.value
    }

    enum Failure: Error {
        case noQueue, noFunction(String), noBuffer, noTexture(String), noCommandBuffer
    }

    /// Everything a frame needs, made now (blocking: call it off the main thread). `mesh`: the mesh every frame is of.
    init(device: any MTLDevice, mesh: FigureMesh = .standard) throws {
        let started = Self.now
        self.device = device
        guard let queue = device.makeCommandQueue() else { throw Failure.noQueue }
        self.queue = queue
        let library = try device.makeLibrary(source: Self.shaderSource, options: nil)
        guard let vertex = library.makeFunction(name: "figure_vertex") else { throw Failure.noFunction("figure_vertex") }
        guard let fragment = library.makeFunction(name: "figure_fragment") else { throw Failure.noFunction("figure_fragment") }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.label = "Longroad figure"
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        let color = descriptor.colorAttachments[0]
        color?.pixelFormat = Self.pixelFormat
        color?.isBlendingEnabled = true
        color?.rgbBlendOperation = .add
        color?.alphaBlendOperation = .add
        color?.sourceRGBBlendFactor = .one
        color?.sourceAlphaBlendFactor = .one
        color?.destinationRGBBlendFactor = .oneMinusSourceAlpha
        color?.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)

        let indices: [UInt16] = mesh.indices
        guard let indexBuffer = indices.withUnsafeBytes({ bytes in
            device.makeBuffer(bytes: bytes.baseAddress!, length: bytes.count, options: .storageModeShared)
        }) else { throw Failure.noBuffer }
        indexBuffer.label = "figure indices"
        self.indexBuffer = indexBuffer

        // The images, decoded and uploaded in one command buffer, their mipmaps made on the GPU.
        guard let upload = queue.makeCommandBuffer(), let blit = upload.makeBlitCommandEncoder() else { throw Failure.noCommandBuffer }
        var textures: [FigureMeshArt.Image: any MTLTexture] = [:]
        var keep: [any MTLBuffer] = []
        func add(_ image: FigureMeshArt.Image, resource: String) throws {
            guard let cgImage = Self.loadImage(resource) else { return }
            let (texture, staging) = try Self.texture(cgImage, device: device, blit: blit, label: resource)
            textures[image] = texture
            keep.append(staging)
        }
        for part in FigurePart.allCases {
            try add(.part(part), resource: WatercolorArt.figurePartResource(part))
        }
        for key in FigurePartArt.attachmentKeys {
            try add(.attachment(key), resource: WatercolorArt.figurePartResource(attachment: key))
        }
        blit.endEncoding()
        upload.commit()
        upload.waitUntilCompleted()
        keep.removeAll()
        self.textures = textures
        let art: FigureMeshArt = FigurePartArt.meshArt(loaded: Set(textures.keys), mesh: mesh)
        self.art = art

        let length: Int = art.vertexCapacity * MemoryLayout<FigureMeshVertex>.stride
        var buffers: [any MTLBuffer] = []
        for k in 0..<Self.buffers {
            guard let buffer = device.makeBuffer(length: length, options: .storageModeShared) else { throw Failure.noBuffer }
            buffer.label = "figure vertices \(k)"
            buffers.append(buffer)
        }
        vertexBuffers = buffers
        preparationSeconds = Self.now - started
    }

    /// The host clock (s), for timing the first-use work.
    private static var now: Double {
        #if canImport(QuartzCore)
        CACurrentMediaTime()
        #else
        ProcessInfo.processInfo.systemUptime
        #endif
    }

    /// A bundled PNG (`Resources/<name>.png`), decoded off the main thread (`WatercolorArt`'s cache is the main actor's).
    static func loadImage(_ name: String) -> CGImage? {
        guard let url = Bundle.module.url(forResource: name, withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    /// `image` as a premultiplied, mipmapped texture of encoded sRGB values: drawn into an sRGB bitmap (premultiplied RGBA, rows
    /// top down), copied into a private texture through a staging buffer, its mipmaps made by `blit`. The staging buffer must live
    /// until the blit has run.
    static func texture(
        _ image: CGImage, device: any MTLDevice, blit: any MTLBlitCommandEncoder, label: String
    ) throws -> (texture: any MTLTexture, staging: any MTLBuffer) {
        let width: Int = image.width, height: Int = image.height
        let bytesPerRow: Int = width * 4
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw Failure.noTexture(label) }
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let drawn: Bool = pixels.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw Failure.noTexture(label) }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texturePixelFormat, width: width, height: height, mipmapped: true
        )
        descriptor.usage = .shaderRead
        descriptor.storageMode = .private
        guard let texture = device.makeTexture(descriptor: descriptor),
              let staging = pixels.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) })
        else { throw Failure.noTexture(label) }
        texture.label = label
        blit.copy(
            from: staging, sourceOffset: 0, sourceBytesPerRow: bytesPerRow, sourceBytesPerImage: bytesPerRow * height,
            sourceSize: MTLSize(width: width, height: height, depth: 1), to: texture, destinationSlice: 0, destinationLevel: 0,
            destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0)
        )
        blit.generateMipmaps(for: texture)
        return (texture, staging)
    }

    /// Whether a vertex buffer is free now, without taking it. Frames are encoded on one thread (`draw` on the main thread; the
    /// tests' `pixels` there too) and the GPU only ever frees buffers, so a buffer free now is still free when `encode` takes it.
    private var hasFreeBuffer: Bool {
        guard free.wait(timeout: .now()) == .success else { return false }
        free.signal()
        return true
    }

    /// Writes `frame`'s draw list into the next free vertex buffer and encodes it into `target` on `commandBuffer`: a pass
    /// cleared to transparent, then each draw call with its image. Nil when no vertex buffer is free (the frame is skipped). The
    /// buffer is freed when `commandBuffer` completes.
    private func encode(
        _ frame: FigureMeshFrame, transform: FigureClipTransform, into target: any MTLTexture, on commandBuffer: any MTLCommandBuffer
    ) -> Bool {
        guard free.wait(timeout: .now()) == .success else { return false }
        let index: Int = next.withLock { slot in
            let current = slot
            slot = (slot + 1) % Self.buffers
            return current
        }
        let buffer: any MTLBuffer = vertexBuffers[index]
        let capacity: Int = art.vertexCapacity
        let vertices = UnsafeMutableBufferPointer(
            start: buffer.contents().bindMemory(to: FigureMeshVertex.self, capacity: capacity), count: capacity
        )
        let draws: [FigureMeshDraw] = art.drawList(frame, into: vertices)
        let semaphore: DispatchSemaphore = free
        commandBuffer.addCompletedHandler { @Sendable _ in semaphore.signal() }

        let pass = MTLRenderPassDescriptor()
        let color = pass.colorAttachments[0]
        color?.texture = target
        color?.loadAction = .clear
        color?.storeAction = .store
        color?.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return true }
        encoder.label = "figure"
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBuffer(buffer, offset: 0, index: 0)
        var clip: FigureClipTransform = transform
        encoder.setVertexBytes(&clip, length: MemoryLayout<FigureClipTransform>.stride, index: 1)
        var bias: Float = Self.mipBias
        encoder.setFragmentBytes(&bias, length: MemoryLayout<Float>.stride, index: 0)
        for draw in draws {
            guard let texture = textures[draw.image] else { continue }
            encoder.setFragmentTexture(texture, index: 0)
            switch draw.primitive {
            case .triangles(let range):
                encoder.drawIndexedPrimitives(
                    type: .triangle, indexCount: range.count, indexType: .uint16, indexBuffer: indexBuffer,
                    indexBufferOffset: range.lowerBound * MemoryLayout<UInt16>.stride
                )
            case .quad(let first):
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: first, vertexCount: 4)
            case .vertices(let range):
                encoder.drawPrimitives(type: .triangle, vertexStart: range.lowerBound, vertexCount: range.count)
            }
        }
        encoder.endEncoding()
        return true
    }

    #if canImport(QuartzCore)
    /// Draws `frame` into the layer's next drawable and presents it; `presented` gets the host time at which the GPU finished the
    /// frame, on any thread (the drawable's own presented handler is not available to Swift on `CAMetalDrawable` in the iOS 26 SDK:
    /// Xcode 26.3's iOS Simulator builds report "no member 'addPresentedHandler'", while the macOS `swift test` compiled it;
    /// Instruments' Animation Hitches shows the time on glass).
    /// False when the frame was skipped (no free vertex buffer, no drawable).
    @MainActor
    func draw(
        _ frame: FigureMeshFrame, transform: FigureClipTransform, in layer: CAMetalLayer,
        presented: @escaping @Sendable (Double) -> Void
    ) -> Bool {
        guard let commandBuffer = queue.makeCommandBuffer() else { return false }
        // A free vertex buffer before a drawable: `nextDrawable()` can block the main thread for up to a second while every
        // drawable is in use, and a frame skipped for want of a buffer would throw away the drawable it took.
        guard hasFreeBuffer else { return false }
        guard let drawable = layer.nextDrawable() else { return false }
        guard encode(frame, transform: transform, into: drawable.texture, on: commandBuffer) else { return false }
        // Sendable, so not the main actor's: Metal calls it on a thread of its own, once the GPU has finished the frame.
        commandBuffer.addCompletedHandler { @Sendable buffer in presented(buffer.status == .error ? 0 : CACurrentMediaTime()) }
        commandBuffer.present(drawable)
        commandBuffer.commit()
        return true
    }
    #endif

    /// An offscreen picture of `frame` (`width` × `height` pixels), premultiplied RGBA of encoded sRGB values, rows top down:
    /// SceneRenderingTests compare it with the `Canvas` path's. Blocks until the GPU is done.
    func pixels(_ frame: FigureMeshFrame, transform: FigureClipTransform, width: Int, height: Int) throws -> [UInt8] {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Self.pixelFormat, width: width, height: height, mipmapped: false
        )
        descriptor.usage = .renderTarget
        descriptor.storageMode = .private
        let bytesPerRow: Int = width * 4
        guard let target = device.makeTexture(descriptor: descriptor),
              let readback = device.makeBuffer(length: bytesPerRow * height, options: .storageModeShared),
              let commandBuffer = queue.makeCommandBuffer() else { throw Failure.noTexture("offscreen") }
        guard encode(frame, transform: transform, into: target, on: commandBuffer) else { throw Failure.noBuffer }
        guard let blit = commandBuffer.makeBlitCommandEncoder() else {
            // `encode` took a vertex buffer, which the command buffer frees when it completes: commit it rather than leak the slot.
            commandBuffer.commit()
            throw Failure.noCommandBuffer
        }
        blit.copy(
            from: target, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
            sourceSize: MTLSize(width: width, height: height, depth: 1), to: readback, destinationOffset: 0,
            destinationBytesPerRow: bytesPerRow, destinationBytesPerImage: bytesPerRow * height
        )
        blit.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        // BGRA to RGBA.
        let bgra = UnsafeBufferPointer(start: readback.contents().bindMemory(to: UInt8.self, capacity: bytesPerRow * height),
                                       count: bytesPerRow * height)
        var rgba = [UInt8](repeating: 0, count: bytesPerRow * height)
        for p in stride(from: 0, to: rgba.count, by: 4) {
            rgba[p] = bgra[p + 2]
            rgba[p + 1] = bgra[p + 1]
            rgba[p + 2] = bgra[p]
            rgba[p + 3] = bgra[p + 3]
        }
        return rgba
    }
}
#endif
