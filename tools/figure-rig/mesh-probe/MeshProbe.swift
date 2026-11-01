// A measuring probe, not product code: the figure's bending parts drawn as fixed triangle meshes (the parts lab's `buildMesh`
// grid, skinned each frame with FigureSkin.deform, as lab/figure-gl.js draws them), against today's per-frame strips
// (StripLayout) and a fixed tiling of strips. It reports what each would cost on the CPU and how far each strays from the
// continuous bend and jumps from frame to frame. run.sh builds it inside a scratch copy of the FigureRig module (the
// repository's files linked in) so that it can read FigureRig's internal types; nothing here ships.
// The GPU mesh and frame-pacing plan: docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md.
import Foundation

public enum MeshProbe {

    // MARK: - Meshes

    /// One part's mesh: a grid of (nx + 1) × (ny + 1) vertices over the part's PSD box, two triangles a cell (the lab's
    /// (a, b, c) and (b, d, c)); a rigid part is one quad on its bone.
    struct PartMesh {
        let part: FigurePart
        let nx: Int
        let ny: Int
        let box: RigRect
        let rigid: BoneID
        let bends: Bool
        let rest: [Vec2]
        let bindings: [FigureSkin.Binding]
        var vertexCount: Int { (nx + 1) * (ny + 1) }
        var triangleCount: Int { 2 * nx * ny }
    }

    /// The cell size a mesh variant gives a part (PSD px). `cell` > 0: the same for every bending part (22 is the lab's);
    /// 0: graded, finer where the bend zones are narrow (the shoe's crease blends over about 22 px, the knee and elbow over
    /// 77 and 38 px).
    static func cellSize(_ part: FigurePart, _ cell: Double) -> Double {
        guard cell <= 0 else { return cell }
        switch part {
        case .shoeNear, .shoeFar: return 7
        case .thighNear, .thighFar, .shinNear, .shinFar, .upperArmNear, .upperArmFar, .forearmNear, .forearmFar: return 14
        default: return 22
        }
    }

    static func label(_ cell: Double) -> String { cell > 0 ? String(format: "mesh, %.0f px cells", cell) : "mesh, graded cells" }

    /// The meshes of the first PSD's 20 parts, back to front. `hairBends`: the hair as a mesh (the action player's
    /// follow-through) or one quad (the walk).
    static func meshes(cell: Double, hairBends: Bool) -> [PartMesh] {
        FigureSkin.drawOrder.map { part in
            let box = FigureRigArt.box(part)
            let hair = hairBends && part == .hair
            let bends = FigureSkin.bends(part) || hair
            let size = cellSize(part, cell)
            let most = cell > 0 ? 28 : 64   // the lab's cap a side, for the lab's grid
            let nx = bends ? max(2, min(most, Int((box.width / size).rounded(.up)))) : 1
            let ny = bends ? max(2, min(most, Int((box.height / size).rounded(.up)))) : 1
            var rest: [Vec2] = []
            var bindings: [FigureSkin.Binding] = []
            for j in 0...ny {
                for i in 0...nx {
                    let local = Vec2(x: box.width * Double(i) / Double(nx), y: box.height * Double(j) / Double(ny))
                    let point = StripLayout.rest(local, box: box)
                    rest.append(point)
                    if bends { bindings.append(hair ? FigureSkin.hairBinding(at: point) : FigureSkin.binding(part, at: point)) }
                }
            }
            return PartMesh(part: part, nx: nx, ny: ny, box: box, rigid: FigureSkin.rigidBone(part), bends: bends, rest: rest,
                            bindings: bindings)
        }
    }

    /// Every vertex in figure space for one frame, as float2: what a Metal vertex buffer would receive.
    static func positions(_ meshes: [PartMesh], _ skin: FigureSkin, into out: UnsafeMutableBufferPointer<SIMD2<Float>>) {
        let toFigure = skin.joints.toFigure
        var k = 0
        for mesh in meshes {
            if mesh.bends {
                for v in 0..<mesh.rest.count {
                    let p = toFigure.apply(skin.deform(mesh.rest[v], mesh.bindings[v]))
                    out[k] = SIMD2<Float>(Float(p.x), Float(p.y))
                    k += 1
                }
            } else {
                let map = StripLayout.partToRest(mesh.box).then(skin.bone(mesh.rigid)).then(toFigure)
                for (x, y) in [(0.0, 0.0), (mesh.box.width, 0.0), (0.0, mesh.box.height), (mesh.box.width, mesh.box.height)] {
                    let p = map.apply(Vec2(x: x, y: y))
                    out[k] = SIMD2<Float>(Float(p.x), Float(p.y))
                    k += 1
                }
            }
        }
    }

    /// The mesh triangle holding a part-space point: three vertex indices within the part and their weights.
    static func weights(_ mesh: PartMesh, _ local: Vec2) -> (Int, Int, Int, Double, Double, Double) {
        let u = local.x / mesh.box.width * Double(mesh.nx), v = local.y / mesh.box.height * Double(mesh.ny)
        let i = min(mesh.nx - 1, max(0, Int(u.rounded(.down)))), j = min(mesh.ny - 1, max(0, Int(v.rounded(.down))))
        let fu = u - Double(i), fv = v - Double(j)
        let a = j * (mesh.nx + 1) + i, b = a + 1, c = a + mesh.nx + 1, d = c + 1
        if fu + fv <= 1 { return (a, b, c, 1 - fu - fv, fu, fv) }
        return (d, c, b, fu + fv - 1, 1 - fu, 1 - fv)
    }

    // MARK: - A fixed tiling (strips that are never re-cut)

    /// The tiles of `size` lattice units (8 px each) that hold paint, over every bending part.
    static func fixedTileCount(_ layout: StripLayout, size: Int) -> Int {
        var count = 0
        for part in layout.parts where part.bends {
            guard let paint = part.paint else { continue }
            for i in stride(from: 0, to: part.along, by: size) {
                for j in stride(from: 0, to: part.across, by: size) where paint.anyPaint(part.rect(i, j, size, margin: 0)) {
                    count += 1
                }
            }
        }
        return count
    }

    /// A tile's map: the affine map closest to the bend at its four corners (as StripLayout places a tile).
    static func tileMap(_ layout: StripLayout.Part, i: Int, j: Int, size s: Int, corner: (Int, Int) -> Vec2) -> RigAffine {
        let side = Double(s) * StripLayout.unit
        let f00 = corner(i, j), f01 = corner(i, j + s), f10 = corner(i + s, j), f11 = corner(i + s, j + s)
        let along = ((f10 - f00) + (f11 - f01)) * (0.5 / side)
        let across = ((f01 - f00) + (f11 - f10)) * (0.5 / side)
        let mean = (f00 + f01 + f10 + f11) * 0.25
        let centre = (layout.point(i, j) + layout.point(i + s, j + s)) * 0.5
        let (xImage, yImage) = layout.axis == .rows ? (across, along) : (along, across)
        return RigAffine(a: xImage.x, b: xImage.y, c: yImage.x, d: yImage.y,
                         tx: mean.x - xImage.x * centre.x - yImage.x * centre.y, ty: mean.y - xImage.y * centre.x - yImage.y * centre.y)
    }

    /// The fixed tile holding a part-space point (its low lattice corner).
    static func tile(_ part: StripLayout.Part, _ local: Vec2, size: Int) -> (Int, Int)? {
        let unit = StripLayout.unit
        let a = (part.axis == .rows ? local.y - part.origin.y : local.x - part.origin.x) / unit
        let c = (part.axis == .rows ? local.x - part.origin.x : local.y - part.origin.y) / unit
        guard a >= 0, c >= 0 else { return nil }
        let i = Int(a.rounded(.down)) / size * size, j = Int(c.rounded(.down)) / size * size
        guard i < part.along, j < part.across else { return nil }
        return (i, j)
    }

    // MARK: - Sample points and frames

    struct Sample {
        let partIndex: Int
        let local: Vec2
        let rest: Vec2
        let binding: FigureSkin.Binding
    }

    /// Points on a 4 px grid over the painted cells of every bending part.
    static func samples(hairBends: Bool) -> [Sample] {
        let layout = StripLayout(tolerance: 3, hairBends: hairBends)
        var out: [Sample] = []
        for (index, part) in FigureSkin.drawOrder.enumerated() {
            let hair = hairBends && part == .hair
            guard FigureSkin.bends(part) || hair, let paint = layout.parts[index].paint else { continue }
            let box = FigureRigArt.box(part)
            for y in stride(from: 2.0, to: box.height, by: 4) {
                for x in stride(from: 2.0, to: box.width, by: 4) where paint.anyPaint(RigRect(x: x - 0.5, y: y - 0.5, width: 1, height: 1)) {
                    let local = Vec2(x: x, y: y)
                    let point = StripLayout.rest(local, box: box)
                    out.append(Sample(partIndex: index, local: local, rest: point,
                                      binding: hair ? FigureSkin.hairBinding(at: point) : FigureSkin.binding(part, at: point)))
                }
            }
        }
        return out
    }

    /// One frame: the posed bones and curves, and today's strips for it.
    struct Frame {
        let skin: FigureSkin
        let strips: FigurePose
    }

    static let budgetRule = FigureStripBudget(fine: 3, coarse: 6, high: 300, low: 220, dwell: 0.5, every: 0.1)

    /// Home's walk (young, Steady, 5°) at `rate`, after 8 s.
    static func walkFrames(rate: Double, seconds: Double) -> [Frame] {
        var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
        rig.advance(to: 8)
        return (1...Int(seconds * rate)).map { f in
            rig.advance(to: 8 + Double(f) / rate)
            return Frame(skin: FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex), strips: rig.pose())
        }
    }

    /// A clip as the DEBUG preview plays it (`FigureActionStage`, program `.clip`), its strips within the app's budget
    /// (RigPoseSource.stripBudget), from `from` to `from + seconds` after the stage starts.
    static func stageFrames(_ name: String, rate: Double, from: Double, seconds: Double) -> [Frame] {
        let t0 = 800_000_000.0
        var stage = FigureActionStage(program: .clip(name), parameters: WalkParameters(), clips: .bundled, states: FigureStates.bundled,
                                      stripTolerance: 3, time: t0)
        var budget = budgetRule
        var out: [Frame] = []
        for f in 1...Int(((from + seconds) * rate).rounded()) {
            budget.advance(&stage, to: t0 + Double(f) / rate)
            guard Double(f) / rate >= from - 1e-9 else { continue }
            let player = stage.engineNow()
            let frame = player.interpolated()
            let skin = FigureSkin(joints: frame.joints, flex: player.parameters.flex, hairRotation: frame.hairRotation,
                                  tuftRotation: frame.tuftRotation)
            out.append(Frame(skin: skin, strips: player.pose(layout: StripLayout(tolerance: budget.tolerance, hairBends: true))))
        }
        return out
    }

    // MARK: - Reports

    static func stats(_ values: [Double]) -> String {
        guard !values.isEmpty else { return "-" }
        let s = values.sorted()
        func q(_ p: Double) -> Double { s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))] }
        return String(format: "median %.2f / p95 %.2f / max %.2f", q(0.5), q(0.95), s[s.count - 1])
    }

    static func seconds(_ d: Duration) -> Double { Double(d.components.seconds) + Double(d.components.attoseconds) * 1e-18 }

    /// The vertices, triangles and strips of each way of drawing.
    static func counts() {
        print("Meshes (a grid over each part's PSD box; a rigid part is one quad):")
        for cell in [22.0, 16.0, 11.0, 0] {
            for hair in [false, true] {
                let m = meshes(cell: cell, hairBends: hair)
                let vertices = m.reduce(0) { $0 + $1.vertexCount }
                print(String(format: "  %-20@ hair %@  %5d vertices  %5d triangles  %6d bytes of float2 a frame", label(cell) as NSString,
                             hair ? "bends" : "rigid", vertices, m.reduce(0) { $0 + $1.triangleCount }, vertices * 8))
            }
        }
        print("Strips a frame if the tiles were fixed (never re-cut):")
        for size in [1, 2, 4] {
            for hair in [false, true] {
                let layout = StripLayout(tolerance: 3, hairBends: hair)
                let rigid = layout.parts.filter { !$0.bends }.count
                print(String(format: "  %3.0f px tiles, hair %@  %5d strips", Double(size) * StripLayout.unit, hair ? "bends" : "rigid",
                             fixedTileCount(layout, size: size) + rigid))
            }
        }
    }

    /// CPU per frame and per second at 30 and 60 fps: today's strips against the mesh's vertices (optimized; the median of
    /// five runs of each sequence's mean).
    static func timing() {
        print("CPU (this machine, release build; the median of 5 runs of the mean over each sequence):")
        let reps = 5
        let buffer = UnsafeMutableBufferPointer<SIMD2<Float>>.allocate(capacity: 20_000)
        defer { buffer.deallocate() }
        var sink = 0
        let walkMeshes = [22.0, 0].map { meshes(cell: $0, hairBends: false) }
        let stageMesh = meshes(cell: 0, hairBends: true)
        for fps in [30.0, 60.0] {
            func walk(_ body: (inout FigureRig) -> Void) -> Double {
                var means: [Double] = []
                for _ in 0..<reps {
                    var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
                    rig.advance(to: 8)
                    var total = 0.0
                    let frames = Int(8 * fps)
                    for f in 1...frames {
                        let clock = ContinuousClock()
                        total += seconds(clock.measure {
                            rig.advance(to: 8 + Double(f) / fps)
                            body(&rig)
                        })
                    }
                    means.append(total / Double(frames))
                }
                return means.sorted()[reps / 2] * 1000
            }
            let advanceOnly = walk { _ in }
            let strips = walk { rig in sink &+= rig.pose().stripCount }
            let bones = walk { rig in sink &+= FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex).bones.count }
            let mesh = walkMeshes.map { m in
                walk { rig in
                    positions(m, FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex), into: buffer)
                    sink &+= Int(buffer[7].x)
                }
            }
            print(String(format: "  walk at %.0f fps, ms a frame (ms a second): simulation alone %.3f (%.1f) | + strips %.3f (%.1f) | + bones and curves only %.3f (%.1f) | + mesh 22 px %.3f (%.1f) | + mesh graded %.3f (%.1f)",
                         fps, advanceOnly, advanceOnly * fps, strips, strips * fps, bones, bones * fps, mesh[0], mesh[0] * fps, mesh[1], mesh[1] * fps))
            for (name, program, length) in [("sit_idle program", FigureActionStage.Program.clip("sit_idle"), 12.0),
                                            ("director tour", FigureActionStage.Program.director, 60.0)] {
                func stage(_ useMesh: Bool) -> Double {
                    var means: [Double] = []
                    for _ in 0..<reps {
                        let t0 = 800_000_000.0
                        var stage = FigureActionStage(program: program, parameters: WalkParameters(), clips: .bundled,
                                                      states: FigureStates.bundled, stripTolerance: 3, time: t0)
                        var budget = budgetRule
                        let frames = Int(length * fps)
                        var total = 0.0
                        for f in 1...frames {
                            let t = t0 + Double(f) / fps
                            let clock = ContinuousClock()
                            total += seconds(clock.measure {
                                if useMesh {
                                    stage.advance(to: t)
                                    let player = stage.engineNow()
                                    let frame = player.interpolated()
                                    positions(stageMesh, FigureSkin(joints: frame.joints, flex: player.parameters.flex,
                                                                    hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation), into: buffer)
                                    sink &+= frame.attachments(.firstPSD).count
                                } else {
                                    budget.advance(&stage, to: t)
                                    sink &+= stage.pose(stripTolerance: budget.tolerance).stripCount
                                }
                            })
                        }
                        means.append(total / Double(frames))
                    }
                    return means.sorted()[reps / 2] * 1000
                }
                let s = stage(false), m = stage(true)
                print(String(format: "  %@ at %.0f fps, ms a frame (ms a second), the stage's simulation included: strips within the budget %.3f (%.1f) | mesh graded %.3f (%.1f)",
                             name, fps, s, s * fps, m, m * fps))
            }
        }
        if sink == 42 { print("") }
    }

    /// How far each way of drawing strays from the continuous bend, and how much that error changes from one frame to the
    /// next (a re-cut shows as a jump that does not shrink at a higher rate; smooth motion of the error shrinks with it).
    static func compare(_ name: String, hairBends: Bool, frames: [Frame], fixedSizes: [Int], cells: [Double]) {
        let points = samples(hairBends: hairBends)
        let layout = StripLayout(tolerance: 3, hairBends: hairBends)
        print("  \(name): \(frames.count) frames, \(points.count) points")
        func measure(_ method: String, _ draw: (Frame) -> [Vec2?]) {
            var previous: [Vec2?]?
            var jumps: [Double] = [], worst: [Double] = [], p99: [Double] = [], unfoldedWorst: [Double] = []
            var byPart: [Int: Double] = [:]
            for frame in frames {
                let toFigure = frame.skin.joints.toFigure
                let exact = points.map { toFigure.apply(frame.skin.deform($0.rest, $0.binding)) }
                // The continuous bend's area scale at the point (1 px steps): under 0.3, in a fold or next to one.
                let folded: [Bool] = points.indices.map { k in
                    let step = 1 / RigSkeleton.unit, s = points[k]
                    let dx = toFigure.apply(frame.skin.deform(s.rest + Vec2(x: step, y: 0), s.binding)) - exact[k]
                    let dy = toFigure.apply(frame.skin.deform(s.rest + Vec2(x: 0, y: -step), s.binding)) - exact[k]
                    return abs(dx.cross(dy)) < 0.3
                }
                let drawn = draw(frame)
                var errors: [Vec2?] = []
                var sizes: [Double] = []
                var unfolded = 0.0
                for k in points.indices {
                    guard let p = drawn[k], p.x.isFinite else { errors.append(nil); continue }
                    let e = p - exact[k]
                    errors.append(e)
                    sizes.append(e.length)
                    if !folded[k] { unfolded = max(unfolded, e.length) }
                    byPart[points[k].partIndex] = max(byPart[points[k].partIndex] ?? 0, e.length)
                }
                sizes.sort()
                worst.append(sizes.last ?? 0)
                p99.append(sizes.isEmpty ? 0 : sizes[Int(Double(sizes.count - 1) * 0.99)])
                unfoldedWorst.append(unfolded)
                if let previous {
                    var jump = 0.0
                    for k in points.indices { if let a = errors[k], let b = previous[k] { jump = max(jump, (a - b).length) } }
                    jumps.append(jump)
                }
                previous = errors
            }
            let parts = byPart.sorted { $0.value > $1.value }.prefix(3).map { String(format: "%@ %.1f", FigureSkin.drawOrder[$0.key].rawValue, $0.value) }
            print(String(format: "    %-20@ jump %@", method as NSString, stats(jumps)))
            print(String(format: "    %-20@ error: worst point %@ | outside folds %@ | 99th pct %@ | worst parts %@", "" as NSString,
                         stats(worst), stats(unfoldedWorst), stats(p99), parts.joined(separator: ", ")))
        }
        // Today: a point is drawn by the last strip whose source holds it (each strip replaces what lies under it).
        measure("strips (today)") { frame in
            points.map { s in
                let part = FigureSkin.drawOrder[s.partIndex]
                guard let pose = frame.strips.parts.first(where: { $0.part == part }),
                      let strip = pose.strips.last(where: { $0.source.contains(s.local) }) else { return nil }
                return strip.transform.apply(s.local)
            }
        }
        for size in fixedSizes {
            measure(String(format: "fixed %.0f px tiles", Double(size) * StripLayout.unit)) { frame in
                let toFigure = frame.skin.joints.toFigure
                var maps: [Int: RigAffine] = [:]
                return points.map { s in
                    let part = layout.parts[s.partIndex]
                    guard let (i, j) = tile(part, s.local, size: size) else { return nil }
                    let key = (s.partIndex * 1000 + i) * 1000 + j
                    if maps[key] == nil {
                        maps[key] = tileMap(part, i: i, j: j, size: size) { ci, cj in
                            let index = ci * (part.across + 1) + cj
                            return toFigure.apply(frame.skin.deform(part.restPoints[index], part.bindings[index]))
                        }
                    }
                    return maps[key]!.apply(s.local)
                }
            }
        }
        for cell in cells {
            let parts = meshes(cell: cell, hairBends: hairBends)
            let held = points.map { weights(parts[$0.partIndex], $0.local) }
            measure(label(cell)) { frame in
                let toFigure = frame.skin.joints.toFigure
                var placed: [Int: [Vec2]] = [:]
                return points.indices.map { k in
                    let index = points[k].partIndex, mesh = parts[index]
                    if placed[index] == nil {
                        placed[index] = mesh.rest.indices.map { toFigure.apply(frame.skin.deform(mesh.rest[$0], mesh.bindings[$0])) }
                    }
                    let v = placed[index]!, w = held[k]
                    return v[w.0] * w.3 + v[w.1] * w.4 + v[w.2] * w.5
                }
            }
        }
    }

    static func accuracy() {
        print("Error against the continuous bend and its change between frames (PSD px; 1 PSD px = 0.095 pt on Home, 0.28 device px at @3x).")
        print("Points: a 4 px grid over the bending parts' paint. Folds: where the bend keeps under 0.3 of the area.")
        compare("Home's walk, 30 fps, 4 s", hairBends: false, frames: walkFrames(rate: 30, seconds: 4), fixedSizes: [4, 2], cells: [22, 11, 0])
        compare("Home's walk, 240 Hz, 1 s", hairBends: false, frames: walkFrames(rate: 240, seconds: 1), fixedSizes: [], cells: [22, 0])
        compare("sit_idle program (sitting down, then idle), 30 fps, 0-6 s", hairBends: true,
                frames: stageFrames("sit_idle", rate: 30, from: 0, seconds: 6), fixedSizes: [4, 2], cells: [22, 11, 0])
        compare("sit_idle program, 240 Hz, 0.3-1.3 s (sitting down)", hairBends: true,
                frames: stageFrames("sit_idle", rate: 240, from: 0.3, seconds: 1), fixedSizes: [], cells: [22, 0])
        compare("pick_up, 30 fps, 0-4 s", hairBends: true, frames: stageFrames("pick_up", rate: 30, from: 0, seconds: 4), fixedSizes: [],
                cells: [22, 0])
        compare("idle_breathe, 30 fps, 1-7 s", hairBends: true, frames: stageFrames("idle_breathe", rate: 30, from: 1, seconds: 6),
                fixedSizes: [], cells: [22, 0])
    }

    /// `counts`, `time`, `accuracy`, or all three.
    public static func run(_ arguments: [String]) {
        let mode = arguments.first ?? "all"
        if mode == "all" || mode == "counts" { counts() }
        if mode == "all" || mode == "time" { timing() }
        if mode == "all" || mode == "accuracy" { accuracy() }
    }
}

extension RigRect {
    fileprivate func contains(_ p: Vec2) -> Bool { p.x >= x && p.x <= x + width && p.y >= y && p.y <= y + height }
}
