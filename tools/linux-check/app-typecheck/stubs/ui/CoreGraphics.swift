// CoreGraphics stub: Linux Foundation already has CGFloat / CGPoint / CGSize / CGRect; add the rest this repository names.
@_exported import Foundation
@_exported import AppleFoundation
public struct CGVector: Sendable, Equatable, Hashable {
    public var dx: CGFloat
    public var dy: CGFloat
    public init() { dx = 0; dy = 0 }
    public init(dx: CGFloat, dy: CGFloat) { self.dx = dx; self.dy = dy }
    public init(dx: Double, dy: Double) { self.dx = CGFloat(dx); self.dy = CGFloat(dy) }
    public init(dx: Int, dy: Int) { self.dx = CGFloat(dx); self.dy = CGFloat(dy) }
    public static let zero = CGVector()
}
public struct CGAffineTransform: Sendable, Equatable, Hashable {
    public var a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat
    public init() { a = 1; b = 0; c = 0; d = 1; tx = 0; ty = 0 }
    public init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) { self.a = a; self.b = b; self.c = c; self.d = d; self.tx = tx; self.ty = ty }
    public init(translationX tx: CGFloat, y ty: CGFloat) { self.init(a: 1, b: 0, c: 0, d: 1, tx: tx, ty: ty) }
    public init(scaleX sx: CGFloat, y sy: CGFloat) { self.init(a: sx, b: 0, c: 0, d: sy, tx: 0, ty: 0) }
    public init(rotationAngle angle: CGFloat) { self.init(a: cos(angle), b: sin(angle), c: -sin(angle), d: cos(angle), tx: 0, ty: 0) }
    public static let identity = CGAffineTransform()
    public var isIdentity: Bool { self == .identity }
    public func translatedBy(x tx: CGFloat, y ty: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: tx, y: ty).concatenating(self) }
    public func scaledBy(x sx: CGFloat, y sy: CGFloat) -> CGAffineTransform { CGAffineTransform(scaleX: sx, y: sy).concatenating(self) }
    public func rotated(by angle: CGFloat) -> CGAffineTransform { CGAffineTransform(rotationAngle: angle).concatenating(self) }
    public func concatenating(_ t2: CGAffineTransform) -> CGAffineTransform {
        CGAffineTransform(
            a: a * t2.a + b * t2.c, b: a * t2.b + b * t2.d, c: c * t2.a + d * t2.c, d: c * t2.b + d * t2.d,
            tx: tx * t2.a + ty * t2.c + t2.tx, ty: tx * t2.b + ty * t2.d + t2.ty
        )
    }
    public func inverted() -> CGAffineTransform {
        let whole: CGFloat = a * d - b * c
        guard whole != 0 else { return self }
        return CGAffineTransform(
            a: d / whole, b: -b / whole, c: -c / whole, d: a / whole, tx: (c * ty - d * tx) / whole, ty: (b * tx - a * ty) / whole
        )
    }
}
extension CGPoint {
    public func applying(_ t: CGAffineTransform) -> CGPoint { CGPoint(x: t.a * x + t.c * y + t.tx, y: t.b * x + t.d * y + t.ty) }
}
extension CGSize {
    public func applying(_ t: CGAffineTransform) -> CGSize { CGSize(width: t.a * width + t.c * height, height: t.b * width + t.d * height) }
}
extension CGRect {
    public func applying(_ t: CGAffineTransform) -> CGRect {
        guard !isNull else { return self }
        let corners: [CGPoint] = [(minX, minY), (maxX, minY), (minX, maxY), (maxX, maxY)].map { CGPoint(x: $0.0, y: $0.1).applying(t) }
        let left: CGFloat = corners.map(\.x).min()!, right: CGFloat = corners.map(\.x).max()!
        let top: CGFloat = corners.map(\.y).min()!, bottom: CGFloat = corners.map(\.y).max()!
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}
public enum CGLineCap: Int32, Sendable { case butt, round, square }
public enum CGLineJoin: Int32, Sendable { case miter, round, bevel }
public enum CGPathFillRule: Int, Sendable { case winding, evenOdd }

public final class CGImage: @unchecked Sendable {
    public let width: Int
    public let height: Int
    /// Eight bits a channel, red, green, blue and premultiplied alpha, the top row first; nil for a picture file (ImageIO here reads its
    /// size alone).
    let pixels: [UInt8]?
    /// Not in the SDK: how the stand-ins for ImageIO and `CGContext` make one.
    @_spi(StandIn) public init(standInWidth width: Int, height: Int, pixels: [UInt8]? = nil) { self.width = width; self.height = height; self.pixels = pixels }
    public var bytesPerRow: Int { width * 4 }
    public var bitsPerPixel: Int { 32 }
    public var bitsPerComponent: Int { 8 }
    public var dataProvider: CGDataProvider? { pixels.map { CGDataProvider(Data($0)) } }
    /// The picture's own colour space (7 December 2026: `SceneDrawnFigureTests` averages the hill's wash in it, unconverted).
    public var colorSpace: CGColorSpace? { nil }
    public func cropping(to rect: CGRect) -> CGImage? { nil }
}
public enum CGColorSpaceModel: Int32, Sendable {
    case unknown = -1, monochrome, rgb, cmyk, lab, deviceN, indexed, pattern, XYZ
}
public final class CGColorSpace: @unchecked Sendable {
    public init?(name: CFString) {}
    public var model: CGColorSpaceModel { .rgb }
    public static let sRGB: CFString = "kCGColorSpaceSRGB" as NSString
    public static let displayP3: CFString = "kCGColorSpaceDisplayP3" as NSString
}
public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { CGColorSpace(name: CGColorSpace.sRGB)! }
public typealias CFString = NSString
/// On Darwin `CFData` bridges to `Data`; here the alias makes `data as Data?` an identity.
public typealias CFData = Data
public final class CGDataProvider: @unchecked Sendable {
    public let data: CFData?
    init(_ data: Data) { self.data = data }
}
public enum CGImageAlphaInfo: UInt32, Sendable {
    case none = 0, premultipliedLast, premultipliedFirst, last, first, noneSkipLast, noneSkipFirst, alphaOnly
}
public final class CGColor: @unchecked Sendable {
    let channels: [CGFloat]
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { channels = [red * alpha, green * alpha, blue * alpha, alpha] }
}
/// A bitmap that fills and copies whole pixels, eight bits a channel with alpha last: enough for the pictures the tests make
/// themselves. No paths, no blending of a half-covered pixel, no colour management; y runs up from the lower edge, as in CoreGraphics.
public final class CGContext: @unchecked Sendable {
    private let width: Int
    private let height: Int
    private let bytesPerRow: Int
    private let bytes: UnsafeMutablePointer<UInt8>
    private let owns: Bool
    private var colour = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
    public init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) {
        guard width > 0, height > 0, bitsPerComponent == 8, bitmapInfo & 0x1f == CGImageAlphaInfo.premultipliedLast.rawValue else { return nil }
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow == 0 ? width * 4 : bytesPerRow
        owns = data == nil
        bytes = data?.assumingMemoryBound(to: UInt8.self) ?? .allocate(capacity: self.bytesPerRow * height)
        if owns { bytes.initialize(repeating: 0, count: self.bytesPerRow * height) }
    }
    deinit { if owns { bytes.deallocate() } }
    /// Every pixel whose centre lies in `rect`; `paint` is given its place in the rect, from its upper left corner, in 0 to 1.
    private func each(in rect: CGRect, _ paint: (UnsafeMutablePointer<UInt8>, CGPoint) -> Void) {
        let columns = max(0, Int((rect.minX - 0.5).rounded(.up)))..<max(0, min(width, Int((rect.maxX - 0.5).rounded(.up))))
        let rows = max(0, Int((rect.minY - 0.5).rounded(.up)))..<max(0, min(height, Int((rect.maxY - 0.5).rounded(.up))))
        for row in rows {
            for column in columns {
                let place = CGPoint(x: (CGFloat(column) + 0.5 - rect.minX) / rect.width, y: 1 - (CGFloat(row) + 0.5 - rect.minY) / rect.height)
                paint(bytes + (height - 1 - row) * bytesPerRow + column * 4, place)
            }
        }
    }
    public func clear(_ rect: CGRect) { each(in: rect) { pixel, _ in for channel in 0..<4 { pixel[channel] = 0 } } }
    public func setFillColor(_ color: CGColor) { colour = color }
    public func fill(_ rect: CGRect) {
        let source: [CGFloat] = colour.channels
        each(in: rect) { pixel, _ in
            for channel in 0..<4 {
                let under: CGFloat = CGFloat(pixel[channel]) / 255 * (1 - source[3])
                pixel[channel] = UInt8(((source[channel] + under) * 255).rounded())
            }
        }
    }
    /// The nearest pixel of the image for each of the rect's; nothing for an image that has no pixels here.
    public func draw(_ image: CGImage, in rect: CGRect, byTiling: Bool = false) {
        guard let pixels = image.pixels else { return }
        each(in: rect) { pixel, place in
            let column: Int = min(image.width - 1, Int(place.x * CGFloat(image.width)))
            let row: Int = min(image.height - 1, Int(place.y * CGFloat(image.height)))
            let from: Int = (row * image.width + column) * 4
            let clear: CGFloat = 1 - CGFloat(pixels[from + 3]) / 255
            for channel in 0..<4 { pixel[channel] = UInt8((CGFloat(pixels[from + channel]) + CGFloat(pixel[channel]) * clear).rounded()) }
        }
    }
    public func makeImage() -> CGImage? {
        var pixels = [UInt8]()
        pixels.reserveCapacity(width * height * 4)
        for row in 0..<height { pixels.append(contentsOf: UnsafeBufferPointer(start: bytes + row * bytesPerRow, count: width * 4)) }
        return CGImage(standInWidth: width, height: height, pixels: pixels)
    }
}
