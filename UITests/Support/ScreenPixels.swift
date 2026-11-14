import CoreGraphics
import UIKit
import XCTest

/// The pixels of a screenshot, for what the accessibility audit's own measurement cannot settle: the contrast a text really has
/// on screen (`AccessibilityAuditTests`) and how far a text's ink reaches past its own frame at a large text size ("Text
/// clipped" findings in `AccessibilityAuditTests`, the K probes in `AuditLabTests`).
struct ScreenPixels {
    /// The image, for crops (`crop(_:)`).
    let image: CGImage
    /// Pixels per point.
    let scale: CGFloat
    private let width: Int
    private let height: Int
    private let bytes: [UInt8]

    /// `pointWidth`: how many points the image spans across (the window's width for a screen shot, the element's for an element
    /// shot). Nil when the image cannot be read.
    init?(_ image: CGImage, pointWidth: CGFloat) {
        guard pointWidth > 0, image.width > 0, image.height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width: Int = image.width
        let height: Int = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.image = image
        self.scale = CGFloat(width) / pointWidth
        self.width = width
        self.height = height
        self.bytes = pixels
    }

    /// A screen shot of the app, measured against its window.
    @MainActor
    init?(screenOf app: XCUIApplication) {
        guard let image = app.screenshot().image.cgImage else { return nil }
        self.init(image, pointWidth: app.frame.width)
    }

    /// WCAG 2 relative luminance of an sRGB colour with 8-bit channels.
    static func relativeLuminance(red: UInt8, green: UInt8, blue: UInt8) -> Double {
        func linear(_ channel: UInt8) -> Double {
            let value = Double(channel) / 255
            return value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.212_6 * linear(red) + 0.715_2 * linear(green) + 0.072_2 * linear(blue)
    }

    /// The relative luminance of one pixel.
    func luminance(x: Int, y: Int) -> Double {
        let index: Int = (y * width + x) * 4
        return Self.relativeLuminance(red: bytes[index], green: bytes[index + 1], blue: bytes[index + 2])
    }

    /// The contrast of the lightest against the darkest pixel of the whole image (WCAG 2): in an element shot of a text, its
    /// ink against its background.
    func contrast() -> Double {
        var darkest = 1.0
        var lightest = 0.0
        for y in 0..<height {
            for x in 0..<width {
                let value: Double = luminance(x: x, y: y)
                darkest = min(darkest, value)
                lightest = max(lightest, value)
            }
        }
        return (lightest + 0.05) / (darkest + 0.05)
    }

    /// How far ink reaches past `frame` (points, window coordinates) to the left, to the right and below, within `bounds`
    /// (the window, or the part of it to look at). Ink is a pixel whose luminance differs from the paper's (the median of the
    /// strips looked at) by more than `inkDifference`, which the grid and the rules on the paper do not reach. Only ink that
    /// continues the frame's own counts: a strip ends at the first gap of `gapPoints` without ink, so a neighbour set apart by
    /// a layout gap is not counted.
    func overflow(beyond frame: CGRect, within bounds: CGRect) -> (left: CGFloat, right: CGFloat, bottom: CGFloat) {
        let inner: CGRect = frame.insetBy(dx: min(Self.edgeInset, frame.width / 4), dy: min(Self.edgeInset, frame.height / 4))
        let rows: Range<Int> = pixelRange(inner.minY, inner.maxY, limit: height)
        let columns: Range<Int> = pixelRange(inner.minX, inner.maxX, limit: width)
        let rightStrip: Range<Int> = pixelRange(frame.maxX, bounds.maxX, limit: width)
        let leftStrip: Range<Int> = pixelRange(bounds.minX, frame.minX, limit: width)
        let belowStrip: Range<Int> = pixelRange(frame.maxY, bounds.maxY, limit: height)
        let paper: Double = paperLuminance(rows: rows, columns: rightStrip.isEmpty ? leftStrip : rightStrip)
        let isInk: (Int, Int) -> Bool = { x, y in abs(self.luminance(x: x, y: y) - paper) > Self.inkDifference }
        let right: Int = reach(along: Array(rightStrip)) { x in rows.contains { y in isInk(x, y) } }
        let left: Int = reach(along: Array(leftStrip.reversed())) { x in rows.contains { y in isInk(x, y) } }
        let bottom: Int = reach(along: Array(belowStrip)) { y in columns.contains { x in isInk(x, y) } }
        return (CGFloat(left) / scale, CGFloat(right) / scale, CGFloat(bottom) / scale)
    }

    /// How many points across `rect` (window coordinates) carry ink: a column counts when one of its pixels differs from the
    /// paper (the median of `rect`, which is mostly paper) by more than `inkDifference`, as in `overflow(beyond:within:)`. The
    /// strip of pad between a card's edge and the screen's holds none: the grid, the cards' soft shadows and their edges differ
    /// from the pad by less, text and pencil notes by more.
    func inkWidth(in rect: CGRect) -> CGFloat {
        let rows: Range<Int> = pixelRange(rect.minY, rect.maxY, limit: height)
        let columns: Range<Int> = pixelRange(rect.minX, rect.maxX, limit: width)
        let paper: Double = paperLuminance(rows: rows, columns: columns)
        let inked: Int = columns.filter { x in rows.contains { y in abs(luminance(x: x, y: y) - paper) > Self.inkDifference } }.count
        return CGFloat(inked) / scale
    }

    /// The part of the image under `rect` (points), clamped to the image; nil when nothing is left.
    func crop(_ rect: CGRect) -> CGImage? {
        let pixels = CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale)
            .integral
            .intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard !pixels.isEmpty else { return nil }
        return image.cropping(to: pixels)
    }

    // MARK: - Private

    /// How far inside the frame the strips start across (points): clear of a rule drawn on the frame's edge.
    private static let edgeInset: CGFloat = 2
    /// The luminance difference from the paper that counts as ink: text in any ink token differs by more than 0.3 in both
    /// appearances; the grid and the hairline rules by less.
    private static let inkDifference: Double = 0.3
    /// A gap this wide (points) without ink ends a strip.
    private static let gapPoints: CGFloat = 3

    /// The pixel indices between two point coordinates, clamped to `0..<limit`.
    private func pixelRange(_ from: CGFloat, _ to: CGFloat, limit: Int) -> Range<Int> {
        let lower: Int = max(0, min(limit, Int((from * scale).rounded(.up))))
        let upper: Int = max(lower, min(limit, Int((to * scale).rounded(.down))))
        return lower..<upper
    }

    /// The median luminance of a block of pixels (sampled every other pixel): the paper, since text covers less than half of it.
    private func paperLuminance(rows: Range<Int>, columns: Range<Int>) -> Double {
        var values: [Double] = []
        for y in stride(from: rows.lowerBound, to: rows.upperBound, by: 2) {
            for x in stride(from: columns.lowerBound, to: columns.upperBound, by: 2) {
                values.append(luminance(x: x, y: y))
            }
        }
        guard !values.isEmpty else { return 1 }
        values.sort()
        return values[values.count / 2]
    }

    /// How many lines of `positions` (walked in order, from the frame's edge outwards) the ink reaches, until the first gap of
    /// `gapPoints` without ink.
    private func reach(along positions: [Int], hasInk: (Int) -> Bool) -> Int {
        let gap: Int = max(1, Int((Self.gapPoints * scale).rounded()))
        var reached = 0
        var empty = 0
        for (step, position) in positions.enumerated() {
            if hasInk(position) {
                reached = step + 1
                empty = 0
            } else {
                empty += 1
                if empty >= gap { break }
            }
        }
        return reached
    }
}
