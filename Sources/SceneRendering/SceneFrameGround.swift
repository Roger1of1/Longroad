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
/// 3. **The snap** (where `contact` is above 0), a small one: each part drawn near the ground (a run of columns with any ink
///    within `part` pixels of the line) whose lowest strong ink is at most `contact` pixels off it, over it or under it, comes
///    onto it as one piece: the seated child's hand, drawn 3 px over his line, the older man's stick 4 px, the grown-up's
///    walking foot up to 5 px under it. A held pose snaps every such part; a walk only its lowest wide part (at least `wide`
///    columns: the foot bearing the weight, not the older man's planted stick, whose tip rests on the line as drawn, nor a
///    lifting toe), so a swinging foot is never pulled down. A part a little further off moves by less, none from `contact` + `taper` px, so a
///    drawn float crossing the catch from one frame to the next does not pop. The part's columns all move alike, faint ones too; the columns beside it, out to
///    `blend`, move less and less; the move fades upward over `fade` pixels from the part's floor (the line, raised by the
///    part's gap), so nothing far over the ground moves (a chin, a coat, a hand on a stick); no strong ink crosses the line.
///    What the drawings put further off the line stays as drawn until it is redrawn (Roger, 2 December 2026): the far foot,
///    drawn up to 11 px higher for depth; the seated child's seat (13 px) and the older man's (17 px); the child's far foot in
///    his walk (up to 16 px). An outside review found that pulling those by 13 to 16 px stretched socks by a third, and that a
///    fade measured from each column's own lowest ink dragged a chin and a coat edge.
///
/// **The lean** (`lean`; proposed on 5 December 2026, adopted on 6 December as Roger's A, "a看着可以": the app's table gives the
/// walks and runs 0.3 both ways, tools/drawn-home/pack.py's `LEAN`; docs/reviews/2026-12-05-slope-lean-proposal.md): a walk or a
/// run on a slope leans into it, forward up an uphill and back down a downhill, `Lean.uphill` or `Lean.downhill` degrees of lean
/// per degree of slope, as people do (the trunk and pelvis tilt forward more the steeper the climb, back on a
/// descent, and stay plumb when standing: Leroux, Fung and Barbeau, Gait & Posture 15, 2002). Part of step 1, before the
/// `shear`: the whole figure leans from its ground point, a horizontal shear by each pixel's height over the drawn ground's row
/// (the ankle's lean), and the low body is then sheared onto the line as without it. A shear moves no ink up or down, so the
/// feet and everything near the drawn ground stay where they were, and, one shear for the whole figure, it bends nothing: the
/// older man's stick stays one straight stick from his hand to the ground, and the arms, a hand below the hip, the scarf and
/// the coat lean with the body. A lean from the hip instead (the trunk alone, eased in over a band at the hip) read as a bow at
/// the waist and left what hangs below the hip behind: his stick bent in his hand, an arm swinging low bent at the hip line.
/// Stands, seats and crouches stand plumb: `.upright`, the default, leaves every frame exactly as before the lean. A clip that
/// walks and stands takes the lean frame by frame (`Lean.weights`): the child's walk-stop-stretch stands plumb from his last
/// step to his first (its frames 43 to 76, the stretch his standing idle plays among them), the lean easing out and in over
/// the steps on either side; a frame whose share is 0 is stood exactly as with no lean.
public struct SceneFrameGround: Sendable, Equatable {
    public enum Bend: String, Sendable, Equatable, CaseIterable {
        case shear
        case turn
    }

    /// How a frame leans on a slope (the type's note, "The lean"): degrees of lean per degree of slope, forward on an uphill and
    /// back on a downhill, and each frame's share of it; `upright`, none.
    public struct Lean: Sendable, Equatable {
        /// Degrees of forward lean per degree of an uphill, 0 to 1.
        public let uphill: Double
        /// Degrees of backward lean per degree of a downhill, 0 to 1.
        public let downhill: Double
        /// Each frame's share of the lean, 0 to 1, by its index in the clip (6 December 2026: 0 where a clip that walks and
        /// stands stands still); nil, the whole lean in every frame.
        public let weights: [Double]?

        /// No lean on any slope: every frame as it was before the lean.
        public static let upright = Lean(shares: 0, 0, weights: nil)

        /// Nil for a share that is not a number from 0 to 1, or for weights that are empty or not all numbers from 0 to 1.
        public init?(uphill: Double, downhill: Double, weights: [Double]? = nil) {
            guard uphill.isFinite, downhill.isFinite, (0...1).contains(uphill), (0...1).contains(downhill) else { return nil }
            if let weights {
                guard !weights.isEmpty, weights.allSatisfy({ $0.isFinite && (0...1).contains($0) }) else { return nil }
            }
            self.init(shares: uphill, downhill, weights: weights)
        }

        private init(shares uphill: Double, _ downhill: Double, weights: [Double]?) {
            self.uphill = uphill
            self.downhill = downhill
            self.weights = weights
        }

        /// The whole lean on ground rising to the right at `slopeDegrees` (a downhill below 0), degrees: forward (above 0) on an
        /// uphill, back (below 0) on a downhill.
        public func degrees(onSlope slopeDegrees: Double) -> Double {
            slopeDegrees >= 0 ? uphill * slopeDegrees : downhill * slopeDegrees
        }

        /// The lean of the clip's frame `frame` on that ground: the whole lean times the frame's share (`weight(frame:)`).
        public func degrees(onSlope slopeDegrees: Double, frame: Int?) -> Double {
            degrees(onSlope: slopeDegrees) * weight(frame: frame)
        }

        /// The share of the lean the clip's frame `frame` takes: its weight; 1 without weights, for a nil frame or one past them.
        public func weight(frame: Int?) -> Double {
            guard let weights, let frame, weights.indices.contains(frame) else { return 1 }
            return weights[frame]
        }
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
    /// How a frame leans on a slope (`shear` only; `.upright`, the default: as drawn).
    public let lean: Lean

    /// How far up from a part's floor the snap's move fades out (pixels).
    static let fade: Double = 100
    /// The alpha a column's ink needs to belong to a part (faint edges move with it; a part's gap is its strong ink's).
    static let faint: UInt8 = 13
    /// A walk's parts at least this many columns wide are feet; narrower ones (a stick's tip) are never taken for the foot
    /// bearing the weight (the older man walks with his stick planted lower than his far foot).
    static let wide: Int = 25
    /// Over how many pixels past `contact` a part's move eases to none.
    static let taper: Double = 4
    /// Over how many columns on each side of a part its move eases to none.
    static let blend: Int = 10

    /// Nil for numbers that are not finite, a ramp that does not rise (`to` must be over `from`, `from` at least 0), a share
    /// outside 0 to 1, a snap whose catch is negative or beyond its reach, or a lean on a `turn` (a seat turns with its own
    /// `body` share).
    public init?(
        bend: Bend, from: Double, to: Double, body: Double, drop: Drop, part: Double, contact: Double, lean: Lean = .upright
    ) {
        let numbers: [Double] = [from, to, body, part, contact]
        guard numbers.allSatisfy(\.isFinite), from >= 0, to > from, body >= 0, body <= 1, contact >= 0, part >= contact else {
            return nil
        }
        guard bend == .shear || lean == .upright else { return nil }
        self.bend = bend
        self.from = from
        self.to = to
        self.body = body
        self.drop = drop
        self.part = part
        self.contact = contact
        self.lean = lean
    }

    /// `pixels`, whose ground point is (`originX`, `originY`), stood on ground through that point rising to the right at
    /// `slopeDegrees` (a downhill below 0; level ground is not bent): bent (leaned first where `lean` says, by the share of the
    /// clip's frame whose index is `frame`; nil, the whole lean), trimmed to its ink, dropped as `drop` says and snapped. A
    /// picture with no ink is returned as it is.
    public func stand(
        _ pixels: SceneFramePixels, originX: Double, originY: Double, slopeDegrees: Double, frame index: Int? = nil
    ) -> SceneStoodFrame {
        let radians: Double = slopeDegrees.isFinite ? slopeDegrees * .pi / 180 : 0
        let tangent: Double = tan(radians)
        var frame = SceneStoodFrame(pixels: pixels, originX: originX, originY: originY)
        if abs(radians) > 1e-9 {
            let bent: SceneStoodFrame
            switch bend {
            case .shear:
                // Upright (the lean off, or a frame whose share is 0), the frame is sheared exactly as before the lean.
                let leaning: Double = lean.degrees(onSlope: slopeDegrees, frame: index)
                if leaning != 0 {
                    bent = leanedShear(pixels, originX: originX, originY: originY, tangent: tangent,
                                       leanTangent: tan(leaning * .pi / 180))
                } else {
                    bent = shear(pixels, originX: originX, originY: originY, tangent: tangent)
                }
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
        let near: [Bool] = Self.near(frame.pixels, originX: frame.originX, originY: frame.originY, tangent: tangent, within: part)
        let plan: (moves: [Double], floors: [Double]) = Self.moves(
            gaps, near: near, contact: contact, lowestOnly: drop == .never
        )
        guard plan.moves.contains(where: { $0 != 0 }) else { return frame }
        return SceneStoodFrame(
            pixels: Self.snapped(
                frame.pixels, moves: plan.moves, floors: plan.floors, originX: frame.originX, originY: frame.originY, tangent: tangent
            ),
            originX: frame.originX, originY: frame.originY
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

    /// `shear` with the figure leaned first (the type's note, "The lean"): a pixel `height` over the drawn ground's row (its
    /// ground point's, up positive) moves ahead by `height` × `leanTangent` (back for a lean below 0), then the low body follows
    /// the line as in `shear`. Read from the output back: the shear's row in the leaned picture, then the lean's column in the
    /// drawn one, sampled between the four pixels round it. Padded sideways by the most the lean moves a row and top and bottom
    /// by the most the line moves across the padded picture.
    private func leanedShear(
        _ source: SceneFramePixels, originX: Double, originY: Double, tangent: Double, leanTangent: Double
    ) -> SceneStoodFrame {
        let leanReach: Double = max(originY, Double(source.height) - originY) * abs(leanTangent)
        let side: Int = Int(leanReach.rounded(.up)) + 2
        let width: Int = source.width + 2 * side
        let groundX: Double = originX + Double(side)
        let reach: Double = max(groundX, Double(width) - groundX) * abs(tangent)
        let pad: Int = Int(reach.rounded(.up)) + 2
        let height: Int = source.height + 2 * pad
        var out = [UInt8](repeating: 0, count: width * height * 4)
        source.bytes.withUnsafeBufferPointer { (src: UnsafeBufferPointer<UInt8>) in
            out.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) in
                for row in 0..<height {
                    let y: Double = Double(row) + 0.5 - Double(pad)
                    for column in 0..<width {
                        // In the drawn picture's coordinates: the line's offset at this column, as in `shear`.
                        let x: Double = Double(column) + 0.5 - Double(side)
                        let lift: Double = -(x - originX) * tangent
                        let above: Double = originY + lift - y
                        let share: Double = 1 - Self.ease(from, to, above)
                        let leanedY: Double = y - lift * share
                        let sourceX: Double = x - (originY - leanedY) * leanTangent
                        Self.sample(src, width: source.width, height: source.height, x: sourceX, y: leanedY,
                                    into: dst, at: (row * width + column) * 4)
                    }
                }
            }
        }
        return SceneStoodFrame(
            pixels: SceneFramePixels(width: width, height: height, bytes: out) ?? source, originX: groundX,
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

    /// Whether each column has any ink (alpha at least `faint`) less than `within` pixels over the line through (`originX`,
    /// `originY`) with slope `tangent`, or under it: the columns a part may take.
    static func near(
        _ pixels: SceneFramePixels, originX: Double, originY: Double, tangent: Double, within: Double
    ) -> [Bool] {
        let width: Int = pixels.width
        let height: Int = pixels.height
        return pixels.bytes.withUnsafeBufferPointer { (bytes: UnsafeBufferPointer<UInt8>) -> [Bool] in
            (0..<width).map { (column: Int) -> Bool in
                let line: Double = originY - (Double(column) + 0.5 - originX) * tangent
                // The highest row whose bottom edge is less than `within` over the line.
                let first: Int = max(Int((line - within).rounded(.down)), 0)
                guard first < height else { return false }
                for row in first..<height where bytes[(row * width + column) * 4 + 3] >= faint {
                    if line - Double(row + 1) < within { return true }
                }
                return false
            }
        }
    }

    /// The snap's plan, column by column: how far its ink moves (down positive) and the gap of the part's floor it moves with.
    /// A part is a run of `near` columns; its gap is the lowest of its columns' `gaps` (strong ink), and a part without strong
    /// ink is none. With `lowestOnly` (a walk) the only part that may move is the lowest of those at least `wide` columns wide
    /// (the foot bearing the weight; the lowest of all when none is that wide). A part whose
    /// gap is more than half a pixel off the line moves by it, all its columns alike, wholly up to `contact` and less and less
    /// to none at `contact` + `taper`; the columns beside it, out to `blend` on each side, move by less, easing to none. Where
    /// two parts' moves meet, the larger holds; no column's strong ink comes down past the line.
    static func moves(
        _ gaps: [Double?], near: [Bool], contact: Double, lowestOnly: Bool
    ) -> (moves: [Double], floors: [Double]) {
        let count: Int = gaps.count
        var parts: [(start: Int, end: Int, gap: Double)] = []
        var column: Int = 0
        while column < count {
            guard near[column] else {
                column += 1
                continue
            }
            let start: Int = column
            var lowest: Double?
            while column < count, near[column] {
                if let gap = gaps[column] { lowest = min(lowest ?? gap, gap) }
                column += 1
            }
            if let lowest { parts.append((start: start, end: column, gap: lowest)) }
        }
        if lowestOnly, !parts.isEmpty {
            typealias Part = (start: Int, end: Int, gap: Double)
            let feet: [Part] = parts.filter { (part: Part) -> Bool in part.end - part.start >= wide }
            let stance: Part? = (feet.isEmpty ? parts : feet).min { (a: Part, b: Part) -> Bool in a.gap < b.gap }
            parts = stance.map { [$0] } ?? []
        }
        var moves = [Double](repeating: 0, count: count)
        var floors = [Double](repeating: 0, count: count)
        let take: (Int, Double, Double) -> Void = { index, move, floor in
            guard index >= 0, index < count, abs(move) > abs(moves[index]) else { return }
            moves[index] = move
            floors[index] = floor
        }
        for part in parts where abs(part.gap) > 0.5 {
            let share: Double = 1 - Self.ease(contact, contact + taper, abs(part.gap))
            guard share > 0 else { continue }
            let amount: Double = part.gap * share
            for index in part.start..<part.end { take(index, amount, part.gap) }
            for distance in 1...blend {
                let eased: Double = amount * (1 - Self.ease(0, Double(blend), Double(distance)))
                take(part.start - distance, eased, part.gap)
                take(part.end - 1 + distance, eased, part.gap)
            }
        }
        for index in 0..<count where moves[index] > 0 {
            if let gap = gaps[index] { moves[index] = min(moves[index], max(gap, 0)) }
        }
        return (moves, floors)
    }

    /// `pixels` with each column's ink near the ground moved by its move (down positive): wholly under its part's floor (the line
    /// through (`originX`, `originY`) with slope `tangent`, raised by the floor's gap), and less and less over it, to none
    /// `fade` pixels up; taller by the largest move down (rounded up) and a pixel.
    static func snapped(
        _ pixels: SceneFramePixels, moves: [Double], floors: [Double], originX: Double, originY: Double, tangent: Double
    ) -> SceneFramePixels {
        let width: Int = pixels.width
        let largest: Double = max(moves.max() ?? 0, 0)
        let height: Int = pixels.height + Int(largest.rounded(.up)) + 1
        var out = [UInt8](repeating: 0, count: width * height * 4)
        pixels.bytes.withUnsafeBufferPointer { (src: UnsafeBufferPointer<UInt8>) in
            out.withUnsafeMutableBufferPointer { (dst: inout UnsafeMutableBufferPointer<UInt8>) in
                for column in 0..<width {
                    let move: Double = moves[column]
                    let line: Double = originY - (Double(column) + 0.5 - originX) * tangent
                    // Where the part's floor lands: the line, raised by the floor's gap, moved by the column's move.
                    let landed: Double = line - floors[column] + move
                    for row in 0..<height {
                        let y: Double = Double(row) + 0.5
                        var sourceY: Double = y
                        if move != 0 {
                            let above: Double = landed - y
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
