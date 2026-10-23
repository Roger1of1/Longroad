import AppKit
import CoreText

// CoreText verification is a font-payload check, not a WidgetKit frame-rate test.
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let output = root.appendingPathComponent("Evidence/font-renders")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for index in 0..<30 {
    let name = "Longroad2DRun\(index)-Regular"
    let url = root.appendingPathComponent("Resources/Fonts/\(name).ttf")
    var error: Unmanaged<CFError>?
    precondition(CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error))
    let font = CTFontCreateWithName(name as CFString, 420, nil)
    precondition(CTFontCopyPostScriptName(font) as String == name)
    let string = NSAttributedString(string: "24", attributes: [.font: font, .ligature: 1])
    let line = CTLineCreateWithAttributedString(string)
    let runs = CTLineGetGlyphRuns(line) as! [CTRun]
    precondition(CTLineGetGlyphCount(line) == 1, "Seconds pair must form one picture glyph")
    var glyph = CGGlyph()
    CTRunGetGlyphs(runs[0], CFRange(location: 0, length: 1), &glyph)
    let context = CGContext(data: nil, width: 420, height: 420, bitsPerComponent: 8,
                            bytesPerRow: 420 * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(NSColor.white.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: 420, height: 420))
    var point = CGPoint.zero
    CTFontDrawGlyphs(font, &glyph, &point, 1, context)
    let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
    try bitmap.representation(using: .png, properties: [:])!
        .write(to: output.appendingPathComponent("font-\(index).png"))
}
print("30 font names resolved; all seconds pairs shaped to one glyph; 30 CoreText renders written.")
