import Foundation
@_spi(StandIn) import CoreGraphics
// Linux stand-ins: on Darwin URL bridges to CFURL; here the alias makes `url as CFURL` an identity.
public typealias CFURL = URL
public typealias CFDictionary = NSDictionary
/// A picture file's size, read from its first bytes (PNG and WebP, what the repository has); its pixels are not decoded.
public final class CGImageSource {
    let width: Int
    let height: Int
    init?(_ data: Data) {
        let head = [UInt8](data.prefix(32))
        func number(_ places: [Int]) -> Int { places.reversed().reduce(0) { $0 << 8 | Int(head[$1]) } }
        func text(_ range: Range<Int>) -> String { String(decoding: head[range], as: UTF8.self) }
        guard head.count == 32 else { return nil }
        if head[0] == 0x89, text(1..<4) == "PNG" {
            width = number([19, 18, 17, 16])
            height = number([23, 22, 21, 20])
        } else if text(0..<4) == "RIFF", text(8..<12) == "WEBP" {
            switch text(12..<16) {
            case "VP8X": width = number([24, 25, 26]) + 1; height = number([27, 28, 29]) + 1
            case "VP8L": let bits = number([21, 22, 23, 24]); width = bits & 0x3fff + 1; height = bits >> 14 & 0x3fff + 1
            case "VP8 ": width = number([26, 27]) & 0x3fff; height = number([28, 29]) & 0x3fff
            default: return nil
            }
        } else {
            return nil
        }
    }
}
public func CGImageSourceCreateWithURL(_ url: CFURL, _ options: CFDictionary?) -> CGImageSource? { (try? Data(contentsOf: url)).flatMap(CGImageSource.init) }
public func CGImageSourceCreateWithData(_ data: CFData, _ options: CFDictionary?) -> CGImageSource? { CGImageSource(data) }
public func CGImageSourceCreateImageAtIndex(_ isrc: CGImageSource, _ index: Int, _ options: CFDictionary?) -> CGImage? {
    CGImage(standInWidth: isrc.width, height: isrc.height)
}
public let kCGImageSourceShouldCacheImmediately: CFString = "kCGImageSourceShouldCacheImmediately" as NSString
public final class CGImageDestination {}
public func CGImageDestinationCreateWithURL(_ url: CFURL, _ type: CFString, _ count: Int, _ options: CFDictionary?) -> CGImageDestination? { nil }
public func CGImageDestinationAddImage(_ idst: CGImageDestination, _ image: CGImage, _ properties: CFDictionary?) {}
public func CGImageDestinationFinalize(_ idst: CGImageDestination) -> Bool { false }
