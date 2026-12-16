import Foundation
import Testing
@testable import SceneRendering

/// The drawn figure's ground on the scene Home (2 December 2026, `SceneFrameGround`): a frame drawn on level ground is bent for
/// the slope (the low body sheared, a seat turned), dropped onto the line and its near-ground parts snapped onto it. Pictures of
/// coloured blocks stand in for feet, a seat, a hand and a body; each block's lowest ink is measured against the line. The lean
/// (proposed on 5 December 2026; adopted on 6 December, Roger's A: the app's walks and runs lean 0.3° a degree of slope): off,
/// every frame is stood byte for byte as before it; on, a walk leans from its ground point, its feet on the line and a straight
/// stick straight; a frame whose share of it is 0 stands as upright. Foundation only, so it runs on Linux
/// (tools/linux-check/Package.swift.linux).
@Suite("Drawn Home: each frame meets the ground on every slope")
struct SceneFrameGroundTests {

    /// A block of one colour: `x` and `y` its columns and rows (half open), `colour` red, green and blue.
    private struct Block {
        let x: Range<Int>
        let y: Range<Int>
        let colour: (UInt8, UInt8, UInt8)
    }

    private static let foot: (UInt8, UInt8, UInt8) = (255, 0, 0)
    private static let seat: (UInt8, UInt8, UInt8) = (0, 255, 0)
    private static let hand: (UInt8, UInt8, UInt8) = (0, 0, 255)
    private static let body: (UInt8, UInt8, UInt8) = (255, 255, 0)
    private static let stick: (UInt8, UInt8, UInt8) = (255, 0, 255)

    /// A picture `width` × `height` of opaque blocks on transparency.
    private static func picture(width: Int, height: Int, _ blocks: [Block]) -> SceneFramePixels {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for block in blocks {
            for row in block.y {
                for column in block.x {
                    let index: Int = (row * width + column) * 4
                    bytes[index] = block.colour.0
                    bytes[index + 1] = block.colour.1
                    bytes[index + 2] = block.colour.2
                    bytes[index + 3] = 255
                }
            }
        }
        return SceneFramePixels(width: width, height: height, bytes: bytes)!
    }

    /// For each column holding `colour` (alpha at least a half, the colour's own channels at least a half), how far the line
    /// through the frame's ground point at `degrees` lies under that colour's lowest ink (pixels; below 0 under the line).
    private static func gaps(of colour: (UInt8, UInt8, UInt8), in frame: SceneStoodFrame, degrees: Double) -> [Int: Double] {
        let pixels: SceneFramePixels = frame.pixels
        let tangent: Double = tan(degrees * .pi / 180)
        var out: [Int: Double] = [:]
        for column in 0..<pixels.width {
            var row: Int = pixels.height - 1
            while row >= 0 {
                let index: Int = (row * pixels.width + column) * 4
                let channels: [UInt8] = [pixels.bytes[index], pixels.bytes[index + 1], pixels.bytes[index + 2]]
                let wanted: [UInt8] = [colour.0, colour.1, colour.2]
                let matches: Bool = zip(channels, wanted).allSatisfy { got, want in want == 255 ? got >= 128 : got < 128 }
                if pixels.bytes[index + 3] >= 128, matches {
                    let line: Double = frame.originY - (Double(column) + 0.5 - frame.originX) * tangent
                    out[column] = line - Double(row + 1)
                    break
                }
                row -= 1
            }
        }
        return out
    }

    /// Where `colour`'s ink starts, left and top, from the frame's ground point (pixels).
    private static func corner(of colour: (UInt8, UInt8, UInt8), in frame: SceneStoodFrame) -> (x: Double, y: Double)? {
        let pixels: SceneFramePixels = frame.pixels
        var left: Int?
        var top: Int?
        for row in 0..<pixels.height {
            for column in 0..<pixels.width {
                let index: Int = (row * pixels.width + column) * 4
                let same: Bool = pixels.bytes[index] == colour.0 && pixels.bytes[index + 1] == colour.1
                    && pixels.bytes[index + 2] == colour.2 && pixels.bytes[index + 3] == 255
                guard same else { continue }
                left = min(left ?? column, column)
                top = min(top ?? row, row)
            }
        }
        guard let left, let top else { return nil }
        return (Double(left) - frame.originX, Double(top) - frame.originY)
    }

    private static func ground(
        _ bend: SceneFrameGround.Bend, from: Double = 0, to: Double, body: Double = 0, drop: SceneFrameGround.Drop = .each,
        part: Double = 0, contact: Double = 0, lean: SceneFrameGround.Lean = .upright
    ) -> SceneFrameGround {
        SceneFrameGround(bend: bend, from: from, to: to, body: body, drop: drop, part: part, contact: contact, lean: lean)!
    }

    /// For each row holding blue ink (the stick's alone in these pictures, premultiplied, so a soft edge counts by its alpha),
    /// the middle of it, weighted by its blue: to a fraction of a pixel.
    private static func middles(in frame: SceneStoodFrame) -> [Int: Double] {
        let pixels: SceneFramePixels = frame.pixels
        var out: [Int: Double] = [:]
        for row in 0..<pixels.height {
            var sum: Double = 0
            var weight: Double = 0
            for column in 0..<pixels.width {
                let blue: Double = Double(pixels.bytes[(row * pixels.width + column) * 4 + 2])
                sum += blue * (Double(column) + 0.5)
                weight += blue
            }
            // At least three pixels' worth: a row the stick only grazes is left out.
            if weight >= 3 * 255 { out[row] = sum / weight }
        }
        return out
    }

    /// A figure-like picture `width` × `height` whose ground point is (`width` / 2, `height` − 1): a body, two slanted legs, a
    /// stick and two feet, soft-edged over 3 px, every pixel a different colour (gradients across both axes), premultiplied. Only
    /// + − × ÷ and comparisons, so it paints the same bytes on every platform.
    private static func painted(width: Int, height: Int) -> SceneFramePixels {
        let w: Double = Double(width)
        let h: Double = Double(height)
        // How far inside a shape a point is (pixels; below 0 outside): the least of its distances to the shape's edges.
        func inside(_ x: Double, _ y: Double) -> Double {
            var best: Double = -1e9
            // The body: a box over the hip.
            best = max(best, min(x - 0.32 * w, 0.68 * w - x, y - 0.04 * h, 0.52 * h - y))
            // Two legs: bars from the hip slanting to each foot (x moves by `lean` per pixel down).
            for (start, lean) in [(0.40, -0.30), (0.52, 0.28)] {
                let along: Double = y - 0.5 * h
                let centre: Double = start * w + 0.06 * w + lean * along
                best = max(best, min(0.06 * w - abs(x - centre), along, h - 1 - y))
            }
            // A stick from the hand to the ground ahead, slanting forward.
            let stickAlong: Double = y - 0.45 * h
            let stickCentre: Double = 0.78 * w + 0.12 * stickAlong
            best = max(best, min(0.012 * w - abs(x - stickCentre), stickAlong, h - 1 - y))
            // Feet: two flat blocks on the ground.
            best = max(best, min(x - 0.10 * w, 0.30 * w - x, y - 0.90 * h, h - 1 - y))
            best = max(best, min(x - 0.62 * w, 0.84 * w - x, y - 0.88 * h, h - 1 - y))
            return best
        }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for row in 0..<height {
            for column in 0..<width {
                let x: Double = Double(column) + 0.5
                let y: Double = Double(row) + 0.5
                let coverage: Double = min(max((inside(x, y) + 1.5) / 3, 0), 1)
                guard coverage > 0 else { continue }
                let alpha: Double = 255 * coverage
                let red: Double = Double((column * 7 + row * 3) % 256)
                let green: Double = Double((column * 5 + row * 11) % 256)
                let blue: Double = Double((column * 13 + row * 2) % 256)
                let index: Int = (row * width + column) * 4
                bytes[index] = UInt8((red * coverage).rounded())
                bytes[index + 1] = UInt8((green * coverage).rounded())
                bytes[index + 2] = UInt8((blue * coverage).rounded())
                bytes[index + 3] = UInt8(alpha.rounded())
            }
        }
        return SceneFramePixels(width: width, height: height, bytes: bytes)!
    }

    /// FNV-1a over a stood frame: its size, its ground point to a millionth of a pixel and its bytes.
    private static func fingerprint(_ frame: SceneStoodFrame, into hash: inout UInt64) {
        func eat(_ value: UInt64) {
            for shift in stride(from: 0, to: 64, by: 8) {
                hash ^= (value >> UInt64(shift)) & 0xff
                hash = hash &* 0x100_0000_01b3
            }
        }
        eat(UInt64(frame.pixels.width))
        eat(UInt64(frame.pixels.height))
        eat(UInt64(bitPattern: Int64((frame.originX * 1e6).rounded())))
        eat(UInt64(bitPattern: Int64((frame.originY * 1e6).rounded())))
        for byte in frame.pixels.bytes {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
    }

    /// Two feet on the ground either side of the ground point (x 50), a body block well over the hip (60 px over the ground).
    private static let standing: SceneFramePixels = picture(width: 100, height: 101, [
        Block(x: 10..<30, y: 85..<100, colour: foot), Block(x: 70..<90, y: 85..<100, colour: foot),
        Block(x: 35..<65, y: 0..<30, colour: body),
    ])

    @Test("on level ground a frame whose ink stands on the line is left as it is")
    func levelGround() {
        let stood: SceneStoodFrame = Self.ground(.shear, to: 60).stand(Self.standing, originX: 50, originY: 100, slopeDegrees: 0)
        #expect(stood.pixels == Self.standing)
        #expect(stood.originX == 50)
        #expect(stood.originY == 100)
    }

    @Test("a held pose drawn floating is dropped onto the line; a run's flight frame is not, but a run sunk in the ground is raised; a walk is left where it is drawn")
    func drop() {
        let floating: SceneFramePixels = Self.picture(width: 20, height: 40, [Block(x: 5..<15, y: 10..<32, colour: Self.foot)])
        let held: SceneStoodFrame = Self.ground(.shear, to: 60).stand(floating, originX: 10, originY: 40, slopeDegrees: 0)
        #expect(held.originY == 32)
        #expect(Self.gaps(of: Self.foot, in: held, degrees: 0).values.allSatisfy { abs($0) < 1e-9 })
        let run: SceneStoodFrame = Self.ground(.shear, to: 60, drop: .raise).stand(floating, originX: 10, originY: 40, slopeDegrees: 0)
        #expect(run.originY == 40)
        let sunk: SceneStoodFrame = Self.ground(.shear, to: 60, drop: .raise).stand(floating, originX: 10, originY: 29, slopeDegrees: 0)
        #expect(sunk.originY == 32)
        let walk: SceneStoodFrame = Self.ground(.shear, to: 60, drop: .never).stand(floating, originX: 10, originY: 40, slopeDegrees: 0)
        #expect(walk.originY == 40 && walk.pixels == floating)
    }

    @Test("a walk keeps its body where it is drawn: its lowest wide foot comes onto the line from 5 px over it or 4 px under it, past a planted stick lower than it; a foot 25 px up and a second foot 4 px up stay")
    func walk() throws {
        let grounded: SceneFrameGround = Self.ground(.shear, to: 60, drop: .never, part: 15, contact: 6)
        for planted in [5, -4] {
            // The foot bearing the weight (red), the other foot in the air 25 px up (blue), a planted stick on the line (magenta,
            // thin: lower than the foot when the foot is over the line, so the lowest part of all), a second foot just landing
            // 4 px up but higher than the first (green, only for the foot under the line), and the body over the hip.
            let bottom: Int = 100 - planted
            var blocks: [Block] = [
                Block(x: 10..<35, y: (bottom - 12)..<bottom, colour: Self.foot), Block(x: 80..<105, y: 63..<75, colour: Self.hand),
                Block(x: 45..<75, y: 0..<30, colour: Self.body), Block(x: 150..<158, y: 40..<100, colour: Self.stick),
            ]
            if planted < 0 { blocks.append(Block(x: 115..<145, y: 84..<96, colour: Self.seat)) }
            let drawn: SceneFramePixels = Self.picture(width: 170, height: 110, blocks)
            let stood: SceneStoodFrame = grounded.stand(drawn, originX: 60, originY: 100, slopeDegrees: 0)
            #expect(stood.originY == 100, "\(planted): the walk is not dropped")
            let feet: [Int: Double] = Self.gaps(of: Self.foot, in: stood, degrees: 0)
            #expect(!feet.isEmpty && feet.values.allSatisfy { abs($0) <= 0.75 }, "\(planted): the foot \(feet.values.sorted())")
            let air: [Int: Double] = Self.gaps(of: Self.hand, in: stood, degrees: 0)
            #expect(air.values.allSatisfy { abs($0 - 25) <= 0.5 }, "\(planted): the foot in the air \(air.values.sorted())")
            let stick: [Int: Double] = Self.gaps(of: Self.stick, in: stood, degrees: 0)
            #expect(stick.count == 8 && stick.values.allSatisfy { abs($0) <= 0.5 }, "\(planted): the stick \(stick.values.sorted())")
            if planted < 0 {
                let landing: [Int: Double] = Self.gaps(of: Self.seat, in: stood, degrees: 0)
                #expect(landing.values.allSatisfy { abs($0 - 4) <= 0.5 }, "the second foot \(landing.values.sorted())")
            }
            let body: (x: Double, y: Double) = try #require(Self.corner(of: Self.body, in: stood))
            #expect(body.x == -15 && body.y == -100, "\(planted): the body at \(body)")
        }
    }

    @Test("on an 18° uphill, an 11° one and a 6° downhill both feet stand on the line and the body over the hip keeps its place")
    func shear() throws {
        let grounded: SceneFrameGround = Self.ground(.shear, to: 60)
        let level: (x: Double, y: Double) = try #require(Self.corner(of: Self.body, in: SceneStoodFrame(
            pixels: Self.standing, originX: 50, originY: 100
        )))
        for degrees in [18.0, 11, -6] {
            let stood: SceneStoodFrame = grounded.stand(Self.standing, originX: 50, originY: 100, slopeDegrees: degrees)
            let feet: [Int: Double] = Self.gaps(of: Self.foot, in: stood, degrees: degrees)
            #expect(feet.count >= 38, "\(degrees)°: both feet's columns")
            #expect(feet.values.allSatisfy { abs($0) <= 1 }, "\(degrees)°: \(feet.values.sorted())")
            let moved: (x: Double, y: Double) = try #require(Self.corner(of: Self.body, in: stood))
            #expect(moved.x == level.x && abs(moved.y - level.y) <= 0.5, "\(degrees)°: the body at \(moved), level \(level)")
        }
    }

    @Test("a seated frame turns with an 11° and an 18° slope and a 6° downhill: the hand behind, the seat and the feet ahead all lie on the line")
    func turn() {
        // Low slabs, so a turned slab's slanted ends cover few columns; the four columns at each end of a slab are not measured.
        let sitting: SceneFramePixels = Self.picture(width: 140, height: 101, [
            Block(x: 0..<26, y: 95..<100, colour: Self.hand), Block(x: 38..<74, y: 92..<100, colour: Self.seat),
            Block(x: 100..<136, y: 95..<100, colour: Self.foot), Block(x: 45..<65, y: 0..<30, colour: Self.body),
        ])
        let grounded: SceneFrameGround = Self.ground(.turn, from: 20, to: 75, body: 0.4)
        for degrees in [11.0, 18, -6] {
            let stood: SceneStoodFrame = grounded.stand(sitting, originX: 55, originY: 100, slopeDegrees: degrees)
            for (name, colour) in [("hand", Self.hand), ("seat", Self.seat), ("feet", Self.foot)] {
                let gaps: [Int: Double] = Self.gaps(of: colour, in: stood, degrees: degrees)
                let inner: [Double] = gaps.keys.sorted().dropFirst(4).dropLast(4).compactMap { gaps[$0] }
                #expect(inner.count >= 15, "\(degrees)°: the \(name)")
                #expect(inner.allSatisfy { abs($0) <= 1.5 }, "\(degrees)°: the \(name) \(inner.sorted())")
            }
        }
    }

    @Test("the snap brings a hand drawn 4 px over the ground onto it as one piece, faint edge and all, and a part 8 px up half way; leaves a seat drawn 10 px up, a foot 30 px up and a chin far over the ground where they are; sinks nothing")
    func snap() throws {
        // On a line at y 150: a foot on it (red), a hand 4 px over it (blue) with a faint column on its right, a seat 10 px up
        // (green), a chin (yellow) 130 px up in the columns just beside the hand, and a foot in the air 30 px up (red, far right).
        var drawn: SceneFramePixels = Self.picture(width: 170, height: 160, [
            Block(x: 0..<20, y: 135..<150, colour: Self.foot), Block(x: 30..<50, y: 136..<146, colour: Self.hand),
            Block(x: 70..<100, y: 110..<140, colour: Self.seat), Block(x: 52..<58, y: 10..<20, colour: Self.body),
            Block(x: 140..<160, y: 105..<120, colour: Self.foot), Block(x: 120..<130, y: 132..<142, colour: Self.stick),
        ])
        var bytes: [UInt8] = drawn.bytes
        for row in 138..<146 {
            let index: Int = (row * 170 + 50) * 4
            bytes[index] = 0
            bytes[index + 1] = 0
            bytes[index + 2] = 60
            bytes[index + 3] = 60
        }
        drawn = try #require(SceneFramePixels(width: 170, height: 160, bytes: bytes))
        let grounded: SceneFrameGround = Self.ground(.turn, from: 20, to: 75, body: 0.4, part: 15, contact: 6)
        let stood: SceneStoodFrame = grounded.stand(drawn, originX: 10, originY: 150, slopeDegrees: 0)
        let hand: [Int: Double] = Self.gaps(of: Self.hand, in: stood, degrees: 0)
        #expect(hand.count == 20 && hand.values.allSatisfy { abs($0) <= 0.5 }, "the hand \(hand.values.sorted())")
        // The faint column moved with the hand: its lowest faint ink now ends on the line, not 4 px over it.
        var faintBottom: Int?
        for row in 0..<stood.pixels.height where stood.pixels.bytes[(row * stood.pixels.width + 50) * 4 + 3] >= 30 {
            faintBottom = row + 1
        }
        #expect(abs(Double(try #require(faintBottom)) - stood.originY) <= 1, "the faint edge ends at \(String(describing: faintBottom))")
        let seat: [Int: Double] = Self.gaps(of: Self.seat, in: stood, degrees: 0)
        #expect(seat.values.allSatisfy { abs($0 - 10) <= 0.5 }, "the seat stays as drawn \(seat.values.sorted())")
        // A part 8 px up, past the 6 px catch but inside its taper, comes half way.
        let half: [Int: Double] = Self.gaps(of: Self.stick, in: stood, degrees: 0)
        #expect(!half.isEmpty && half.values.allSatisfy { abs($0 - 4) <= 0.5 }, "the part 8 px up \(half.values.sorted())")
        let chin: (x: Double, y: Double) = try #require(Self.corner(of: Self.body, in: stood))
        #expect(chin.x == 42 && chin.y == -140, "the chin at \(chin)")
        let air: [Int: Double] = Self.gaps(of: Self.foot, in: stood, degrees: 0).filter { $0.key >= 140 }
        #expect(air.values.allSatisfy { abs($0 - 30) <= 0.5 }, "the foot in the air \(air.values.sorted())")
        let all: [Double] = SceneFrameGround.gaps(SceneFrameGround.bottoms(stood.pixels), originX: stood.originX,
                                                  originY: stood.originY, tangent: 0).compactMap { $0 }
        #expect((all.min() ?? 0) >= -0.5)
    }

    @Test("the lean off, the default and upright alike, stands every frame byte for byte as before the lean: a painted figure's walk, stand, run and seat on -6°, 0°, 11° and 18°")
    func leanOff() {
        // The fingerprints of the code before the lean (the main line at 0db3657b, 5 December 2026), on the picture floating 4 px
        // over its line so the drop and the snap act too. A change here changes every frame Home draws: it needs SceneRendering's
        // version and fingerprints (CLAUDE.md), not a new value pinned here.
        let picture: SceneFramePixels = Self.painted(width: 150, height: 200)
        let cases: [(name: String, made: (SceneFrameGround.Lean?) -> SceneFrameGround?, expected: UInt64)] = [
            ("walk", { lean in Self.made(.shear, from: 0, to: 94, body: 0, drop: .never, part: 15, contact: 6, lean: lean) },
             0xafca_97c7_6ab7_9aef),
            ("stand", { lean in Self.made(.shear, from: 0, to: 94, body: 0, drop: .each, part: 15, contact: 6, lean: lean) },
             0x9fee_7c00_c268_34d4),
            ("run", { lean in Self.made(.shear, from: 0, to: 94, body: 0, drop: .raise, part: 0, contact: 0, lean: lean) },
             0x7bda_b06d_d820_6ffb),
            ("seat", { lean in Self.made(.turn, from: 40, to: 150, body: 0.4, drop: .each, part: 15, contact: 6, lean: lean) },
             0x4c8e_0839_5650_7fb4),
        ]
        for (name, made, expected) in cases {
            for lean in [nil, SceneFrameGround.Lean.upright] {
                guard let ground = made(lean) else {
                    Issue.record("\(name): the ground was refused")
                    continue
                }
                var hash: UInt64 = 0xcbf2_9ce4_8422_2325
                for degrees in [-6.0, 0, 11, 18] {
                    Self.fingerprint(ground.stand(picture, originX: 75, originY: 203, slopeDegrees: degrees), into: &hash)
                }
                #expect(hash == expected, "\(name), lean \(String(describing: lean)): \(String(hash, radix: 16))")
            }
        }
    }

    /// A ground made with the initializer as callers wrote it before the lean (`lean` nil) or with the lean given.
    private static func made(
        _ bend: SceneFrameGround.Bend, from: Double, to: Double, body: Double, drop: SceneFrameGround.Drop, part: Double,
        contact: Double, lean: SceneFrameGround.Lean?
    ) -> SceneFrameGround? {
        guard let lean else {
            return SceneFrameGround(bend: bend, from: from, to: to, body: body, drop: drop, part: part, contact: contact)
        }
        return SceneFrameGround(bend: bend, from: from, to: to, body: body, drop: drop, part: part, contact: contact, lean: lean)
    }

    @Test("leaned, a walk's feet stay on the line on 18°, 11° and −6°, its body moves ahead by its height × the lean's tangent (back on the downhill, or not at all when the downhill's share is 0), a straight stick from the hand to the ground stays straight, and level ground leans nothing")
    func lean() throws {
        // Two feet either side of the ground point (x 70), a body block high over the hip, and a stick (magenta, 4 px wide) from
        // the hand's height, 80 px up, to the ground ahead.
        let drawn: SceneFramePixels = Self.picture(width: 140, height: 121, [
            Block(x: 30..<50, y: 105..<120, colour: Self.foot), Block(x: 90..<110, y: 105..<120, colour: Self.foot),
            Block(x: 55..<85, y: 0..<30, colour: Self.body), Block(x: 112..<116, y: 40..<120, colour: Self.stick),
        ])
        let level: (x: Double, y: Double) = try #require(Self.corner(of: Self.body, in: SceneStoodFrame(
            pixels: drawn, originX: 70, originY: 120
        )))
        let share = try #require(SceneFrameGround.Lean(uphill: 0.5, downhill: 0.3))
        let grounded: SceneFrameGround = Self.ground(.shear, to: 70, drop: .each, lean: share)
        // On level ground nothing leans: the frame is as drawn.
        let flat: SceneStoodFrame = grounded.stand(drawn, originX: 70, originY: 120, slopeDegrees: 0)
        #expect(flat.pixels == drawn && flat.originX == 70 && flat.originY == 120)
        for degrees in [18.0, 11, -6] {
            let stood: SceneStoodFrame = grounded.stand(drawn, originX: 70, originY: 120, slopeDegrees: degrees)
            // Both soles on the line, all 40 columns; only the front edge of each block, slanted by the lean, rises (2 or 3 columns).
            let feet: [Int: Double] = Self.gaps(of: Self.foot, in: stood, degrees: degrees)
            let soles: [Double] = feet.values.filter { abs($0) <= 1 }
            #expect(soles.count >= 38 && feet.values.allSatisfy { $0 >= -1 }, "\(degrees)°: the feet \(feet.values.sorted())")
            // The body (rows 0 to 29: 120 to 91 px over the ground) moves ahead by its height × tan(the lean); the corner measured
            // is its leftmost ink, its lowest row's on a forward lean (91 px up) and its top row's on a backward one (120 px up).
            let leaning: Double = share.degrees(onSlope: degrees)
            let moved: (x: Double, y: Double) = try #require(Self.corner(of: Self.body, in: stood))
            let ahead: Double = (leaning > 0 ? 91 : 120) * tan(leaning * .pi / 180)
            #expect(abs(moved.x - (level.x + ahead)) <= 1, "\(degrees)°: the body at \(moved.x), \(level.x + ahead) expected")
            #expect(abs(moved.y - level.y) <= 0.5, "\(degrees)°: the body's height \(moved.y)")
            // The stick: every row's middle within half a pixel of the straight line through its two ends (the low body's bend for
            // the slope, which a leaning stick crosses, curves it by a third of a pixel on 18°). It is shorter on an uphill, as it is
            // upright: the bend lifts its foot ahead of the ground point.
            let stick: [Int: Double] = Self.middles(in: stood)
            let rows: [Int] = stick.keys.sorted().dropFirst(2).dropLast(2).map { $0 }
            let top: Int = try #require(rows.first)
            let bottom: Int = try #require(rows.last)
            let topX: Double = try #require(stick[top])
            let bottomX: Double = try #require(stick[bottom])
            let off: Double = rows.compactMap { row -> Double? in
                guard let x = stick[row] else { return nil }
                return abs(x - (topX + (bottomX - topX) * Double(row - top) / Double(bottom - top)))
            }.max() ?? .infinity
            #expect(rows.count >= 55 && off <= 0.5, "\(degrees)°: the stick off straight by \(off) px over \(rows.count) rows")
        }
        // A downhill share of 0 keeps the body upright going down.
        let uphillOnly: SceneFrameGround = Self.ground(.shear, to: 70, drop: .each, lean: try #require(
            SceneFrameGround.Lean(uphill: 0.5, downhill: 0)
        ))
        let down: SceneStoodFrame = uphillOnly.stand(drawn, originX: 70, originY: 120, slopeDegrees: -6)
        let upright: SceneStoodFrame = Self.ground(.shear, to: 70, drop: .each).stand(drawn, originX: 70, originY: 120, slopeDegrees: -6)
        #expect(down == upright)
        // A run's flight frame keeps its height when it leans: the lean moves no ink up or down.
        let flying: SceneFramePixels = Self.picture(width: 60, height: 140, [
            Block(x: 10..<30, y: 100..<112, colour: Self.foot), Block(x: 20..<40, y: 0..<30, colour: Self.body),
        ])
        let run: SceneFrameGround = Self.ground(.shear, to: 70, drop: .raise, lean: share)
        let flight: SceneStoodFrame = run.stand(flying, originX: 30, originY: 139, slopeDegrees: 11)
        let air: [Int: Double] = Self.gaps(of: Self.foot, in: flight, degrees: 11)
        let still: [Int: Double] = Self.gaps(of: Self.foot, in: Self.ground(.shear, to: 70, drop: .raise).stand(
            flying, originX: 30, originY: 139, slopeDegrees: 11
        ), degrees: 11)
        #expect(!air.isEmpty && abs((air.values.min() ?? 0) - (still.values.min() ?? 0)) <= 1,
                "the flight \(air.values.min() ?? 0) px up, \(still.values.min() ?? 0) upright")
    }

    @Test("a frame's share of the lean (6 December 2026): 0 stands it exactly as upright, a half leans it as half the lean would, no frame or one past the weights the whole lean; weights are numbers from 0 to 1")
    func leanWeights() throws {
        let drawn: SceneFramePixels = Self.picture(width: 140, height: 121, [
            Block(x: 30..<50, y: 105..<120, colour: Self.foot), Block(x: 90..<110, y: 105..<120, colour: Self.foot),
            Block(x: 55..<85, y: 0..<30, colour: Self.body),
        ])
        let weighted = try #require(SceneFrameGround.Lean(uphill: 0.5, downhill: 0.5, weights: [1, 0.5, 0]))
        #expect(weighted.weight(frame: 0) == 1 && weighted.weight(frame: 1) == 0.5 && weighted.weight(frame: 2) == 0)
        #expect(weighted.weight(frame: nil) == 1 && weighted.weight(frame: 3) == 1 && weighted.weight(frame: -1) == 1)
        #expect(weighted.degrees(onSlope: 18, frame: 1) == 4.5 && weighted.degrees(onSlope: -6, frame: 2) == 0)
        let grounded: SceneFrameGround = Self.ground(.shear, to: 70, drop: .never, lean: weighted)
        let whole: SceneFrameGround = Self.ground(.shear, to: 70, drop: .never, lean: try #require(
            SceneFrameGround.Lean(uphill: 0.5, downhill: 0.5)
        ))
        let half: SceneFrameGround = Self.ground(.shear, to: 70, drop: .never, lean: try #require(
            SceneFrameGround.Lean(uphill: 0.25, downhill: 0.25)
        ))
        let upright: SceneFrameGround = Self.ground(.shear, to: 70, drop: .never)
        for degrees in [18.0, 11, -6] {
            func stood(_ ground: SceneFrameGround, frame: Int?) -> SceneStoodFrame {
                ground.stand(drawn, originX: 70, originY: 120, slopeDegrees: degrees, frame: frame)
            }
            #expect(stood(grounded, frame: 0) == stood(whole, frame: nil), "\(degrees)°: weight 1")
            #expect(stood(grounded, frame: 1) == stood(half, frame: nil), "\(degrees)°: weight 0.5")
            #expect(stood(grounded, frame: 2) == stood(upright, frame: nil), "\(degrees)°: weight 0")
            #expect(stood(grounded, frame: nil) == stood(whole, frame: nil), "\(degrees)°: no frame")
            #expect(stood(grounded, frame: 2) != stood(grounded, frame: 0), "\(degrees)°: the lean shows")
        }
        #expect(SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3, weights: []) == nil)
        #expect(SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3, weights: [0.5, 1.2]) == nil)
        #expect(SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3, weights: [0.5, -0.1]) == nil)
        #expect(SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3, weights: [.nan]) == nil)
        #expect(SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3, weights: [0.5]) != SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3))
    }

    @Test("the ground's numbers: a ramp that rises, a share from 0 to 1, a catch within the reach; the table refuses any other")
    func numbers() throws {
        #expect(SceneFrameGround(bend: .shear, from: 0, to: 282, body: 0, drop: .each, part: 6, contact: 2) != nil)
        #expect(SceneFrameGround(bend: .shear, from: 10, to: 10, body: 0, drop: .each, part: 6, contact: 2) == nil)
        #expect(SceneFrameGround(bend: .turn, from: 0, to: 100, body: 1.5, drop: .each, part: 6, contact: 2) == nil)
        #expect(SceneFrameGround(bend: .shear, from: 0, to: 100, body: 0, drop: .each, part: 2, contact: 6) == nil)
        #expect(SceneFrameGround(bend: .shear, from: 0, to: .nan, body: 0, drop: .each, part: 6, contact: 2) == nil)
        // The lean: shares from 0 to 1, on a shear only (a seat turns with its own share).
        let lean = try #require(SceneFrameGround.Lean(uphill: 0.3, downhill: 0.15))
        #expect(lean.degrees(onSlope: 18) == 0.3 * 18 && lean.degrees(onSlope: -6) == 0.15 * -6)
        #expect(SceneFrameGround.Lean.upright.degrees(onSlope: 18) == 0)
        #expect(SceneFrameGround.Lean(uphill: 1.2, downhill: 0) == nil)
        #expect(SceneFrameGround.Lean(uphill: 0.3, downhill: -0.1) == nil)
        #expect(SceneFrameGround.Lean(uphill: .nan, downhill: 0) == nil)
        #expect(SceneFrameGround(bend: .shear, from: 0, to: 282, body: 0, drop: .never, part: 15, contact: 6, lean: lean)?.lean == lean)
        #expect(SceneFrameGround(bend: .shear, from: 0, to: 282, body: 0, drop: .never, part: 15, contact: 6)?.lean == .upright)
        #expect(SceneFrameGround(bend: .turn, from: 20, to: 80, body: 0.4, drop: .each, part: 15, contact: 6, lean: lean) == nil)
        func table(_ ground: String) -> Data {
            let clip: String = #"{"file":"f.frames","fps":15,"size":[10,20],"originPx":[5,19],"frames":[[0,4]],"ground":\#(ground)}"#
            return Data(#"{"format":"longroad-drawn-home","version":1,"pixelsPerUnit":0.48,"clips":{"a.walk":\#(clip)}}"#.utf8)
        }
        let read: SceneFrameTable = try SceneFrameTable.read(
            table(#"{"bend":"turn","from":20,"to":80,"body":0.4,"drop":"each","part":40,"contact":18}"#)
        )
        #expect(read.clips["a.walk"]?.ground == SceneFrameGround(bend: .turn, from: 20, to: 80, body: 0.4, drop: .each, part: 40,
                                                                 contact: 18))
        #expect(throws: SceneFrameTable.ReadError.self) {
            try SceneFrameTable.read(table(#"{"bend":"bow","from":0,"to":80,"body":0,"drop":"each","part":6,"contact":2}"#))
        }
        #expect(throws: SceneFrameTable.ReadError.self) {
            try SceneFrameTable.read(table(#"{"bend":"shear","from":90,"to":80,"body":0,"drop":"each","part":6,"contact":2}"#))
        }
        #expect(throws: SceneFrameTable.ReadError.self) {
            try SceneFrameTable.read(table(#"{"bend":"shear","from":0,"to":80,"body":0,"drop":"fall","part":6,"contact":2}"#))
        }
        // A lean (5 December 2026): optional, upright without one; refused out of 0 to 1 or on a seat's turn.
        #expect(read.clips["a.walk"]?.ground?.lean == .upright)
        let leaning: SceneFrameTable = try SceneFrameTable.read(table(
            #"{"bend":"shear","from":0,"to":80,"body":0,"drop":"never","part":15,"contact":6,"lean":{"uphill":0.3,"downhill":0.3}}"#
        ))
        #expect(leaning.clips["a.walk"]?.ground?.lean == SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3))
        #expect(throws: SceneFrameTable.ReadError.self) {
            try SceneFrameTable.read(table(
                #"{"bend":"shear","from":0,"to":80,"body":0,"drop":"never","part":15,"contact":6,"lean":{"uphill":1.5,"downhill":0}}"#
            ))
        }
        #expect(throws: SceneFrameTable.ReadError.self) {
            try SceneFrameTable.read(table(
                #"{"bend":"turn","from":20,"to":80,"body":0.4,"drop":"each","part":15,"contact":6,"lean":{"uphill":0.3,"downhill":0.3}}"#
            ))
        }
        // Its weights (6 December 2026): one a frame of the clip (this one has one), each from 0 to 1.
        let weighing: SceneFrameTable = try SceneFrameTable.read(table(
            #"{"bend":"shear","from":0,"to":80,"body":0,"drop":"never","part":15,"contact":6,"lean":{"uphill":0.3,"downhill":0.3,"weights":[0.5]}}"#
        ))
        #expect(weighing.clips["a.walk"]?.ground?.lean == SceneFrameGround.Lean(uphill: 0.3, downhill: 0.3, weights: [0.5]))
        for weights in ["[0.5,1]", "[1.5]", "[]"] {
            #expect(throws: SceneFrameTable.ReadError.self, "weights \(weights)") {
                try SceneFrameTable.read(table(
                    #"{"bend":"shear","from":0,"to":80,"body":0,"drop":"never","part":15,"contact":6,"lean":{"uphill":0.3,"downhill":0.3,"weights":\#(weights)}}"#
                ))
            }
        }
    }

    @Test("the repository's clips: seats turn, runs leave the ground, walks keep their bodies as drawn, every other clip shears from its age's hip; the walks and runs lean (Roger's A), the child's walk-stop-stretch stands plumb from his last step to his first, and every move plays plumb frames")
    func repositoryGrounds() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let table: SceneFrameTable = try SceneFrameTable.read(Data(contentsOf: root.appendingPathComponent("App/DrawnHome/drawn-home.json")))
        #expect(table.clips.count == 28)
        for (name, clip) in table.clips {
            let ground: SceneFrameGround = try #require(clip.ground, "\(name) has no ground")
            let action: Substring = name.split(separator: ".").last ?? ""
            if action == "seat" || action == "seatYawn" || action == "seatBlink" {
                #expect(ground.bend == .turn && ground.body > 0 && ground.contact > 0, "\(name)")
            } else {
                #expect(ground.bend == .shear && ground.from == 0 && ground.body == 0, "\(name)")
                let age: Substring = name.split(separator: ".").first ?? ""
                let stand: SceneFrameTable.Clip = try #require(table.clips["\(age).stand"])
                #expect(abs(ground.to - 0.47 * stand.originY) <= 0.05, "\(name): the hip \(ground.to)")
            }
            // A stop and a start walk at one end and are not dropped, as the walk is not (16 December 2026).
            let walks: Bool = ["walk", "walkStopStretch", "stop", "start"].contains(action)
            let drop: SceneFrameGround.Drop = action == "run" ? .raise : (walks ? .never : .each)
            #expect(ground.drop == drop, "\(name)")
            #expect(ground.contact == (action == "run" ? 0 : 6), "\(name): the catch")
            // The lean (Roger's A, 6 December 2026; docs/reviews/2026-12-05-slope-lean-proposal.md): 0.3° a degree of slope,
            // forward uphill and back downhill, for the walks and runs; stands, seats, crouches and yawns stand plumb.
            let leans: Bool = walks || action == "run"
            #expect(ground.lean.uphill == (leans ? 0.3 : 0) && ground.lean.downhill == (leans ? 0.3 : 0), "\(name): \(ground.lean)")
            if action == "walkStopStretch" {
                // Plumb from his last step to his first (frames 43 to 76), the whole lean while he walks, eased between.
                let weights: [Double] = try #require(ground.lean.weights, "\(name) has no weights")
                #expect(weights.count == clip.frames.count, "\(name): \(weights.count) weights")
                #expect((43...76).allSatisfy { weights[$0] == 0 }, "\(name): not plumb through the stop and the stretch")
                #expect((0...37).allSatisfy { weights[$0] == 1 } && (81..<weights.count).allSatisfy { weights[$0] == 1 }, "\(name)")
                // Eased: at most a third of the lean from one frame to the next (1.8° on Recover's 18°, at 10 frames a second).
                #expect(zip(weights.dropFirst(), weights).allSatisfy { abs($0 - $1) <= 1.0 / 3 }, "\(name): a jump in the lean")
            } else if action == "stop" || action == "start" {
                // The walk's whole lean at its walking end, plumb where he stands (the rest it joins), eased between.
                let weights: [Double] = try #require(ground.lean.weights, "\(name) has no weights")
                #expect(weights.count == clip.frames.count, "\(name): \(weights.count) weights")
                let walking: Double = action == "stop" ? weights[0] : weights[weights.count - 1]
                let standing: Double = action == "stop" ? weights[weights.count - 1] : weights[0]
                #expect(walking == 1 && standing == 0, "\(name): \(walking) walking, \(standing) standing")
                #expect(zip(weights.dropFirst(), weights).allSatisfy { abs($0 - $1) <= 0.1 }, "\(name): a jump in the lean")
            } else {
                #expect(ground.lean.weights == nil, "\(name)")
            }
        }
        // Each move is an idle, played standing or seated from a plumb rest: every frame it plays stands plumb.
        let moves: SceneMoves = try #require(table.moves)
        for (name, move) in moves.moves {
            let clip: SceneFrameTable.Clip = try #require(table.clips[move.clip], "\(name): no clip \(move.clip)")
            let lean: SceneFrameGround.Lean = clip.ground?.lean ?? .upright
            let frames: ClosedRange<Int> = (move.first ?? 0)...(move.last ?? (clip.frames.count - 1))
            #expect(frames.allSatisfy { lean.degrees(onSlope: 18, frame: $0) == 0 }, "\(name) leans in \(move.clip) \(frames)")
        }
    }
}
