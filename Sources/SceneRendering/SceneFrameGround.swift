import Foundation

// The drawn figure's ground on the scene Home (2 December 2026). The frames are drawn on level ground, their ground point (the
// clip's origin pixel) under the hip; Home's road comes in four slopes (D-UI-24: Go's downhill −6°, Steady's flat ground, Care's
// uphill 11°, Recover's very steep 18°). Roger asked for sitting and walking to meet the ground naturally ("坐着和走路的自然的地面
// 接触"), and on the first try he saw feet in the ground and a hand and a seat over nothing ("脚就穿进了地里，然后手和屁股撑在完全
// 没有的这个地方"). This file is the pure part: how a frame is bent for the slope, dropped onto the line, and its near-ground parts
// brought down onto it. `SceneFigureFrames` decodes the frames and stands each one; the numbers come with each clip in the packer's
// table (tools/drawn-home/pack.py, `grounds()`).

/// A picture as bytes: 8 bits a channel, red, green, blue and alpha, the colours premultiplied by alpha, rows from the top.
/// Positions in it are continuous, x to the right and y down from its top left corner: pixel (i, j) covers [i, i + 1) × [j, j + 1).
public struct SceneFramePixels: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public let bytes: [UInt8]

    /// Nil unless `bytes` holds `width` × `height` pixels, both at least 1.
    public init?(width: Int, height: Int, bytes: [UInt8]) {
        guard width > 0, height > 0, bytes.count == width * height * 4 else { return nil }
        self.width = width
        self.height = height
        self.bytes = bytes
    }
}

/// A frame stood on the ground: its picture and its ground point in it (the point drawn on the figure's ground point at u).
public struct SceneStoodFrame: Sendable, Equatable {
    public let pixels: SceneFramePixels
    public let originX: Double
    public let originY: Double

    public init(pixels: SceneFramePixels, originX: Double, originY: Double) {
        self.pixels = pixels
        self.originX = originX
        self.originY = originY
    }
}

/// How a clip's frames meet the ground, in three steps, each frame on its own:
///
/// 1. **The bend for the slope** (none on level ground). `shear` (standing, walking, running, crouching): the low body follows the
///    ground, a vertical shear about the ground point, the whole slope at `from` pixels over the ground and under, none from `to`
///    (the hip) up, so the feet stand on the line and the body stays upright, as the rig's legs do. `turn` (seated): the figure
///    turns with the ground about its ground point, the whole slope under `from`, `body` of it from `to` up, so the seat, a hand and
///    the feet on the ground all lie on the line and the body leans back a little. Between `from` and `to` the share eases.
/// 2. **The drop** (`drop`): `each` (a pose held in place: seats, stands, a crouch) moves the frame up or down until its lowest
///    ink (alpha at least a half) lies on the line; `raise` (a run) only raises it out of the ground, so its flight stays;
///    `never` (a walk) leaves it where it is drawn. A walk's body rises and falls as drawn: dropping each frame onto its lowest
///    foot would bob the child's head by 21 px where the drawing bobs it by 8 (the far foot is drawn up to 13 px higher, for
///    depth, while it bears the weight), a limp.
/// 3. **The snap** (where `contact` is above 0): each part drawn near the ground (a run of columns whose ink comes within `part`
///    pixels of the line) whose lowest point is at most `contact` pixels off it, over it or under it, comes onto it as one piece:
///    the seated child's seat, drawn 13 px over his level line, his hand 3 px, the older man's stick 4 px; a walk's foot that bears
///    the weight (the child's far foot up to 16 px over the line, the grown-up's foot up to 5 px under it). The part's columns all
///    move alike; the columns beside it, out to `blend` pixels, move less and less; each move fades upward over `fade` pixels from
///    its column's lowest ink, and never takes ink across the line. A walking foot in the air stays in the air: each walk's
///    `contact` is under its swing's lowest (the child 16 px, the older man 11, the grown-up 6).
public struct SceneFrameGround: Sendable, Equatable {
    public enum Bend: String, Sendable, Equatable, CaseIterable {
        case shear
        case turn
    }

    /// Whether a frame moves to bring its lowest ink onto the line (step 2).
    public enum Drop: String, Sendable, Equatable, CaseIterable {
        /// Up or down until its lowest ink lies on the line (a pose held in place).
        case each
        /// Only up, out of the ground (a run, whose flight stays).
        case raise
        /// Not at all (a walk, whose body rises and falls as drawn; the snap brings the foot that bears the weight down).
        case never
    }

    public let bend: Bend
    /// Pixels over the ground under which a frame takes the whole slope.
    public let from: Double
    /// Pixels over the ground from which a frame takes `body` of the slope (the hip for `shear`).
    public let to: Double
    /// The share of the slope the body over `to` takes, 0 to 1 (0 for `shear`: upright).
    public let body: Double
    /// Whether and how a frame moves onto the line (step 2).
    public let drop: Drop
    /// The snap's reach: a part is a run of columns whose ink comes within this many pixels of the line.
    public let part: Double
    /// The snap's catch: a part comes onto the line when its lowest point is at most this many pixels off it (0: no snap).
    public let contact: Double

    /// How far up from a column's lowest ink the snap's move fades out (pixels).
    static let fade: Double = 70
    /// Over how many columns on each side of a part its move eases to none.
    static let blend: Int = 10

    /// Nil for numbers that are not finite, a ramp that does not rise (`to` must be over `from`, `from` at least 0), a share
    /// outside 0 to 1, or a snap whose catch is negative or beyond its reach.
    public init?(bend: Bend, from: Double, to: Double, body: Double, drop: Drop, part: Double, contact: Double) {
        let numbers: [Double] = [from, to, body, part, contact]
        guard numbers.allSatisfy(\.isFinite), from >= 0, to > from, body >= 0, body <= 1, contact >= 0, part >= contact else {
            return nil
        }
        self.bend = bend
        self.from = from
        self.to = to
        self.body = body
        self.drop = drop
        self.part = part
        self.contact = contact
    }

    /// `pixels`, whose ground point is (`originX`, `originY`), stood on ground through that point rising to the right at
    /// `slopeDegrees` (a downhill below 0; level ground is not bent): bent, trimmed to its ink, dropped as `drop` says and snapped.
    /// A picture with no ink is returned as it is.
    public func stand(_ pixels: SceneFramePixels, originX: Double, originY: Double, slopeDegrees: Double) -> SceneStoodFrame {
        let radians: Double = slopeDegrees.isFinite ? slopeDegrees * .pi / 180 : 0
        let tangent: Double = tan(radians)
        var frame = SceneStoodFrame(pixels: pixels, originX: originX, originY: originY)
        if abs(radians) > 1e-9 {
            let bent: SceneStoodFrame
            switch bend {
            case .shear:
                bent = shear(pixels, originX: originX, originY: originY, tangent: tangent)
            case .turn:
                bent = turn(pixels, originX: originX, originY: originY, radians: radians)
            }
            frame = Self.trimmed(bent) ?? frame
        }
        let bottoms: [Double?] = Self.bottoms(frame.pixels)
        guard let lowest = Self.gaps(bottoms, originX: frame.originX, originY: frame.originY, tangent: tangent).compactMap({ $0 }).min()
        else { return frame }
        let moved: Double
        switch drop {
        case .each: moved = lowest
        case .raise: moved = min(lowest, 0)
        case .never: moved = 0
        }
        frame = SceneStoodFrame(pixels: frame.pixels, originX: frame.originX, originY: frame.originY - moved)
        guard contact > 0 else { return frame }
        let gaps: [Double?] = Self.gaps(bottoms, originX: frame.originX, originY: frame.originY, tangent: tangent)
        let moves: [Double] = Self.moves(gaps, part: part, contact: contact)
        guard moves.contains(where: { $0 != 0 }) else { return frame }
        return SceneStoodFrame(
            pixels: Self.snapped(frame.pixels, moves: moves, bottoms: bottoms), originX: frame.originX, originY: frame.originY
        )
    }

    // MARK: - The bend

    /// The low body sheared onto ground whose slope's tangent is `tangent`: each column keeps its x; a pixel `above` the line at
    /// its column moves with the line by the whole slope under `from` and none from `to` up. Padded top and bottom by the most the
    /// line moves across the picture.
    private func shear(_ source: SceneFramePixels, originX: Double, originY: Double, tangent: Double) -> SceneStoodFrame {
        let width: Int = source.width
        let reach: Double = max(originX, Double(width) - originX) * abs(tangent)
        let pad: Int = Int(reach.rounded(.up)) + 2
        let height: Int = source.height + 2 * pad
        // The line's offset at each column's middle (down positive): up on an uphill ahead of the ground point.
        let lifts: [Double] = (0..<width).map { column in -(Double(column) + 0.5 - originX) * tangent }
        var out = [UInt8](repeating: 0, count: width * height * 4)
        source.bytes.withUnsafeBufferPointer { (src: UnsafeBufferPointer<UInt8>) in
            out.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) in
                for row in 0..<height {
                    let y: Double = Double(row) + 0.5 - Double(pad)
                    for column in 0..<width {
                        let lift: Double = lifts[column]
                        let above: Double = originY + lift - y
                        let share: Double = 1 - Self.ease(from, to, above)
                        let sourceY: Double = y - lift * share
                        Self.sampleColumn(src, width: width, height: source.height, column: column, y: sourceY,
                                          into: dst, at: (row * width + column) * 4)
                    }
                }
            }
        }
        return SceneStoodFrame(
            pixels: SceneFramePixels(width: width, height: height, bytes: out) ?? source, originX: originX,
            originY: originY + Double(pad)
        )
    }

    /// The figure turned with ground at `radians` about its ground point: a pixel `above` the line turns by the whole angle under
    /// `from` and by `body` of it from `to` up. Padded on every side by the most a corner can move.
    private func turn(_ source: SceneFramePixels, originX: Double, originY: Double, radians: Double) -> SceneStoodFrame {
        let pad: Int = Int((Double(max(source.width, source.height)) * abs(sin(radians))).rounded(.up)) + 2
        let width: Int = source.width + 2 * pad
        let height: Int = source.height + 2 * pad
        let tangent: Double = tan(radians)
        // The angle's cosine and sine for the ease's value in `steps` steps (the angle is linear in it).
        let steps: Int = 1024
        var cosines: [Double] = []
        var sines: [Double] = []
        cosines.reserveCapacity(steps + 1)
        sines.reserveCapacity(steps + 1)
        for step in 0...steps {
            let eased: Double = Double(step) / Double(steps)
            let angle: Double = radians * (1 - (1 - body) * eased)
            cosines.append(cos(angle))
            sines.append(sin(angle))
        }
        var out = [UInt8](repeating: 0, count: width * height * 4)
        source.bytes.withUnsafeBufferPointer { (src: UnsafeBufferPointer<UInt8>) in
            out.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) in
                for row in 0..<height {
                    let y: Double = Double(row) + 0.5 - Double(pad)
                    let dy: Double = y - originY
                    for column in 0..<width {
                        let x: Double = Double(column) + 0.5 - Double(pad)
                        let dx: Double = x - originX
                        let above: Double = originY - dx * tangent - y
                        let step: Int = Int((Self.ease(from, to, above) * Double(steps)).rounded())
                        let c: Double = cosines[step]
                        let s: Double = sines[step]
                        let sourceX: Double = originX + c * dx - s * dy
                        let sourceY: Double = originY + s * dx + c * dy
                        Self.sample(src, width: source.width, height: source.height, x: sourceX, y: sourceY,
                                    into: dst, at: (row * width + column) * 4)
                    }
                }
            }
        }
        return SceneStoodFrame(
            pixels: SceneFramePixels(width: width, height: height, bytes: out) ?? source, originX: originX + Double(pad),
            originY: originY + Double(pad)
        )
    }

    // MARK: - The line and the snap

    /// Each column's lowest ink: the bottom edge of its lowest pixel whose alpha is at least a half; nil for a column without.
    static func bottoms(_ pixels: SceneFramePixels) -> [Double?] {
        let width: Int = pixels.width
        let height: Int = pixels.height
        return pixels.bytes.withUnsafeBufferPointer { (bytes: UnsafeBufferPointer<UInt8>) -> [Double?] in
            (0..<width).map { (column: Int) -> Double? in
                var row: Int = height - 1
                while row >= 0 {
                    if bytes[(row * width + column) * 4 + 3] >= 128 { return Double(row + 1) }
                    row -= 1
                }
                return nil
            }
        }
    }

    /// How far the line through (`originX`, `originY`) with slope `tangent` lies under each column's lowest ink (pixels; below 0
    /// where ink lies under the line); nil for a column without ink.
    static func gaps(_ bottoms: [Double?], originX: Double, originY: Double, tangent: Double) -> [Double?] {
        bottoms.enumerated().map { (column: Int, bottom: Double?) -> Double? in
            guard let bottom else { return nil }
            let line: Double = originY - (Double(column) + 0.5 - originX) * tangent
            return line - bottom
        }
    }

    /// How far each column's lowest ink moves (the snap; down positive): a part (a run of columns with ink within `part` of the
    /// line, over it or under it) whose lowest gap is more than half a pixel and at most `contact` off the line moves by that gap,
    /// down onto the line from over it or up onto it from under it, all its columns alike, so its shape keeps; the columns beside
    /// it, out to `blend` on each side, move by less, easing to none, so nothing tears where it ends. Where two parts' moves meet,
    /// the larger holds; no column comes down by more than its own gap, and none without ink moves.
    static func moves(_ gaps: [Double?], part: Double, contact: Double) -> [Double] {
        let count: Int = gaps.count
        var out = [Double](repeating: 0, count: count)
        var column: Int = 0
        while column < count {
            guard let gap = gaps[column], gap < part else {
                column += 1
                continue
            }
            let start: Int = column
            var lowest: Double = gap
            while column < count, let next = gaps[column], next < part {
                lowest = min(lowest, next)
                column += 1
            }
            guard abs(lowest) > 0.5, abs(lowest) <= contact else { continue }
            let larger: (Double, Double) -> Double = { held, new in abs(new) > abs(held) ? new : held }
            for index in start..<column { out[index] = larger(out[index], lowest) }
            for distance in 1...blend {
                let eased: Double = lowest * (1 - Self.ease(0, Double(blend), Double(distance)))
                for index in [start - distance, column - 1 + distance] where index >= 0 && index < count {
                    out[index] = larger(out[index], eased)
                }
            }
        }
        return (0..<count).map { (index: Int) -> Double in
            guard let gap = gaps[index] else { return 0 }
            let move: Double = out[index]
            return move > 0 ? min(move, max(gap, 0)) : move
        }
    }

    /// `pixels` with each column's lowest ink moved by its move (down positive), the move fading upward over `fade` pixels from
    /// where that ink lands; taller by the largest move down (rounded up) and a pixel.
    static func snapped(_ pixels: SceneFramePixels, moves: [Double], bottoms: [Double?]) -> SceneFramePixels {
        let width: Int = pixels.width
        let largest: Double = max(moves.max() ?? 0, 0)
        let height: Int = pixels.height + Int(largest.rounded(.up)) + 1
        var out = [UInt8](repeating: 0, count: width * height * 4)
        pixels.bytes.withUnsafeBufferPointer { (src: UnsafeBufferPointer<UInt8>) in
            out.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) in
                for column in 0..<width {
                    let move: Double = moves[column]
                    let bottom: Double = bottoms[column] ?? 0
                    for row in 0..<height {
                        let y: Double = Double(row) + 0.5
                        var sourceY: Double = y
                        if move != 0 {
                            let above: Double = bottom + move - y
                            let share: Double = above < 0 ? 1 : 1 - Self.ease(0, fade, above)
                            sourceY = y - move * share
                        }
                        Self.sampleColumn(src, width: width, height: pixels.height, column: column, y: sourceY,
                                          into: dst, at: (row * width + column) * 4)
                    }
                }
            }
        }
        return SceneFramePixels(width: width, height: height, bytes: out) ?? pixels
    }

    /// `frame` cut to the box round its ink (any alpha), its ground point moved with the cut; nil for a frame without ink.
    static func trimmed(_ frame: SceneStoodFrame) -> SceneStoodFrame? {
        let pixels: SceneFramePixels = frame.pixels
        let width: Int = pixels.width
        var minX: Int = width
        var maxX: Int = -1
        var minY: Int = pixels.height
        var maxY: Int = -1
        pixels.bytes.withUnsafeBufferPointer { (bytes: UnsafeBufferPointer<UInt8>) in
            for row in 0..<pixels.height {
                for column in 0..<width where bytes[(row * width + column) * 4 + 3] > 0 {
                    minX = min(minX, column)
                    maxX = max(maxX, column)
                    minY = min(minY, row)
                    maxY = max(maxY, row)
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let cutWidth: Int = maxX - minX + 1
        let cutHeight: Int = maxY - minY + 1
        var out = [UInt8](repeating: 0, count: cutWidth * cutHeight * 4)
        pixels.bytes.withUnsafeBufferPointer { (bytes: UnsafeBufferPointer<UInt8>) in
            out.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) in
                for row in 0..<cutHeight {
                    let from: Int = ((row + minY) * width + minX) * 4
                    let to: Int = row * cutWidth * 4
                    for index in 0..<(cutWidth * 4) { dst[to + index] = bytes[from + index] }
                }
            }
        }
        guard let cut = SceneFramePixels(width: cutWidth, height: cutHeight, bytes: out) else { return nil }
        return SceneStoodFrame(pixels: cut, originX: frame.originX - Double(minX), originY: frame.originY - Double(minY))
    }

    // MARK: - Sampling

    /// 0 at `lower` and under, 1 at `upper` and over, a smoothstep between (a step at `lower` when the two meet).
    static func ease(_ lower: Double, _ upper: Double, _ value: Double) -> Double {
        guard upper > lower else { return value < lower ? 0 : 1 }
        let t: Double = min(max((value - lower) / (upper - lower), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// The source at (`x`, `y`) (continuous), bilinear between the four pixels whose middles surround it, transparent outside,
    /// written as four bytes at `offset`.
    private static func sample(
        _ src: UnsafeBufferPointer<UInt8>, width: Int, height: Int, x: Double, y: Double,
        into dst: UnsafeMutableBufferPointer<UInt8>, at offset: Int
    ) {
        let fx: Double = x - 0.5
        let fy: Double = y - 0.5
        guard fx > -1, fy > -1, fx < Double(width), fy < Double(height) else { return }
        let x0: Int = Int(fx.rounded(.down))
        let y0: Int = Int(fy.rounded(.down))
        let tx: Double = fx - Double(x0)
        let ty: Double = fy - Double(y0)
        // The four taps one by one (no array: this runs for every pixel of a frame).
        let left: Bool = x0 >= 0
        let right: Bool = x0 + 1 < width
        let top: Bool = y0 >= 0
        let bottom: Bool = y0 + 1 < height
        let topLeft: Int = left && top ? (y0 * width + x0) * 4 : -1
        let topRight: Int = right && top ? (y0 * width + x0 + 1) * 4 : -1
        let bottomLeft: Int = left && bottom ? ((y0 + 1) * width + x0) * 4 : -1
        let bottomRight: Int = right && bottom ? ((y0 + 1) * width + x0 + 1) * 4 : -1
        let wTopLeft: Double = (1 - tx) * (1 - ty)
        let wTopRight: Double = tx * (1 - ty)
        let wBottomLeft: Double = (1 - tx) * ty
        let wBottomRight: Double = tx * ty
        for channel in 0..<4 {
            var value: Double = 0
            if topLeft >= 0 { value += Double(src[topLeft + channel]) * wTopLeft }
            if topRight >= 0 { value += Double(src[topRight + channel]) * wTopRight }
            if bottomLeft >= 0 { value += Double(src[bottomLeft + channel]) * wBottomLeft }
            if bottomRight >= 0 { value += Double(src[bottomRight + channel]) * wBottomRight }
            dst[offset + channel] = byte(value)
        }
    }

    /// The source's `column` at `y` (continuous), linear between the two pixels whose middles surround it, transparent outside,
    /// written as four bytes at `offset`.
    private static func sampleColumn(
        _ src: UnsafeBufferPointer<UInt8>, width: Int, height: Int, column: Int, y: Double,
        into dst: UnsafeMutableBufferPointer<UInt8>, at offset: Int
    ) {
        let fy: Double = y - 0.5
        guard fy > -1, fy < Double(height) else { return }
        let y0: Int = Int(fy.rounded(.down))
        let t: Double = fy - Double(y0)
        for channel in 0..<4 {
            var value: Double = 0
            if y0 >= 0 { value += Double(src[(y0 * width + column) * 4 + channel]) * (1 - t) }
            if y0 + 1 < height { value += Double(src[((y0 + 1) * width + column) * 4 + channel]) * t }
            dst[offset + channel] = byte(value)
        }
    }

    private static func byte(_ value: Double) -> UInt8 {
        UInt8(min(max(value.rounded(), 0), 255))
    }
}
