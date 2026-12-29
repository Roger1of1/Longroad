// A measuring probe, not product code: the figure's parts as fixed triangle meshes (FigureRig's `FigureMesh`, skinned each frame
// with FigureSkin.deform, as lab/figure-gl.js draws the lab's grid), against today's per-frame strips (StripLayout) and a fixed
// tiling of strips. It reports what each costs on the CPU, how far each strays from the continuous bend and jumps from frame to
// frame, where the mesh's triangles flip and how neighbouring parts meet; it writes the mesh goldens
// (tools/figure-rig/fixtures/mesh-poses.json) and exports frames for render_mesh_pair.py. run.sh builds it inside a scratch copy
// of the FigureRig module (the repository's files linked in) so that it can read FigureRig's internal types; nothing here ships.
// The GPU mesh plan: docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md; phase P1: docs/research/2026-11-02-mesh-p1.md.
import Foundation

public enum MeshProbe {

    // MARK: - Mesh variants

    /// A mesh variant: `cell` > 0, that cell on every bending part (22 px is the lab's grid, at most 28 a side, untrimmed);
    /// 0, the graded cells (`FigureMesh.Cells.graded`), trimmed to the paint unless `trimmed` is false.
    static func mesh(cell: Double, hairBends: Bool, trimmed: Bool = true) -> FigureMesh {
        cell > 0 ? FigureMesh(cells: .uniform(cell, most: 28), hairBends: hairBends, trimMargin: nil)
            : FigureMesh(cells: .graded, hairBends: hairBends, trimMargin: trimmed ? FigureMesh.defaultTrimMargin : nil)
    }

    static func label(_ cell: Double, trimmed: Bool = true) -> String {
        cell > 0 ? String(format: "mesh, %.0f px cells", cell) : trimmed ? "mesh, graded" : "mesh, graded, untrimmed"
    }

    // MARK: - A fixed tiling (strips that are never re-cut)

    /// The tiles of `size` lattice units (8 px each) that hold paint, over every bending part.
    static func fixedTileCount(_ layout: StripLayout, size: Int) -> Int {
        var count = 0
        for part in layout.parts where part.bends {
            guard let paint = part.paint else { continue }
            // In the part's own lattice steps (a shoe's are 4 px since 4 November 2026).
            let size = size * part.smallest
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
        let side = Double(s) * layout.unit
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
        let unit = part.unit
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
                                      binding: hair ? FigureSkin.hairBinding(at: point, .reference) : FigureSkin.binding(part, at: point, .reference)))
                }
            }
        }
        return out
    }

    /// One frame: the posed bones and curves, today's strips for it, and the mesh frame the product API gives.
    struct Frame {
        let time: Double
        let skin: FigureSkin
        let strips: FigurePose
        let mesh: FigureMeshFrame
    }

    static let budgetRule = FigureStripBudget(fine: 3, coarse: 6, high: 300, low: 220, dwell: 0.5, every: 0.1)

    /// Home's walk (young, Steady, 5°) at `rate`, after 8 s, from frame `first`.
    static func walkFrames(rate: Double, seconds: Double, first: Int = 1) -> [Frame] {
        var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
        rig.advance(to: 8)
        return (first...(first - 1 + Int((seconds * rate).rounded()))).map { f in
            rig.advance(to: 8 + Double(f) / rate)
            return Frame(time: Double(f) / rate, skin: FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex, skeleton: .reference), strips: rig.pose(),
                         mesh: rig.meshFrame())
        }
    }

    /// The stage the DEBUG preview plays a clip on (`FigureActionStage`, program `.clip`).
    static func stage(_ name: String) -> FigureActionStage {
        FigureActionStage(program: .clip(name), parameters: WalkParameters(), clips: .bundled, states: FigureStates.bundled,
                          stripTolerance: 3, time: 800_000_000)
    }

    /// A clip as the DEBUG preview plays it, its strips within the app's budget (RigPoseSource.stripBudget), from `from` to
    /// `from + seconds` after the stage starts, every 1/`rate` s.
    static func stageFrames(_ name: String, rate: Double, from: Double, seconds: Double) -> [Frame] {
        let t0 = 800_000_000.0
        var stage = stage(name)
        var budget = budgetRule
        var out: [Frame] = []
        for f in 1...Int(((from + seconds) * rate).rounded()) {
            budget.advance(&stage, to: t0 + Double(f) / rate)
            guard Double(f) / rate >= from - 1e-9 else { continue }
            let player = stage.engineNow()
            let frame = player.interpolated()
            let skin = FigureSkin(joints: frame.joints, flex: player.parameters.flex, hairRotation: frame.hairRotation,
                                  tuftRotation: frame.tuftRotation, skeleton: .reference)
            out.append(Frame(time: Double(f) / rate, skin: skin,
                             strips: player.pose(layout: StripLayout(tolerance: budget.tolerance, hairBends: true)),
                             mesh: FigureActionPlayer.meshFrame(frame, flex: player.parameters.flex, mesh: .standard, skeleton: .reference)))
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
        for (cell, trimmed) in [(22.0, false), (16, false), (11, false), (0, false), (0, true)] {
            for hair in [false, true] {
                let m = mesh(cell: cell, hairBends: hair, trimmed: trimmed)
                print(String(format: "  %@ hair %@  %5d vertices  %5d triangles  %6d bytes of float2 a frame  %6d bytes of UInt16 indices",
                             label(cell, trimmed: trimmed).padding(toLength: 24, withPad: " ", startingAt: 0), hair ? "bends" : "rigid",
                             m.vertexCount, m.triangleCount,
                             m.vertexCount * 8, m.indices.count * 2))
            }
        }
        let standard = FigureMesh.standard
        print("FigureMesh.standard by part (cells across x down, vertices, triangles):")
        for part in standard.parts {
            print(String(format: "  %@ %2d x %-2d  %4d  %4d%@", part.part.rawValue.padding(toLength: 13, withPad: " ", startingAt: 0),
                         part.columns, part.rows, part.vertices.count,
                         part.triangleCount, part.bends ? "" : " (rigid)"))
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

    /// CPU per frame and per second at 30 and 60 fps: today's strips against the mesh (optimized; the median of five runs of
    /// each sequence's mean).
    static func timing() {
        print("CPU (this machine, release build; the median of 5 runs of the mean over each sequence):")
        let reps = 5
        let buffer = UnsafeMutableBufferPointer<SIMD2<Float>>.allocate(capacity: 20_000)
        defer { buffer.deallocate() }
        var sink = 0
        let lab = mesh(cell: 22, hairBends: false), untrimmed = mesh(cell: 0, hairBends: true, trimmed: false)
        let standard = FigureMesh.standard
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
            let bones = walk { rig in sink &+= FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex, skeleton: .reference).bones.count }
            let placed = [lab, untrimmed, standard].map { m in
                walk { rig in
                    sink &+= m.place(FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex, skeleton: .reference), into: buffer).count
                }
            }
            let frame = walk { rig in sink &+= rig.meshFrame(standard).items.count }
            print(String(format: "  walk at %.0f fps, ms a frame (ms a second): simulation alone %.3f (%.1f) | + strips %.3f (%.1f) | + bones and curves only %.3f (%.1f)",
                         fps, advanceOnly, advanceOnly * fps, strips, strips * fps, bones, bones * fps))
            print(String(format: "    + vertices only: lab 22 px %.3f (%.1f) | graded untrimmed %.3f (%.1f) | standard %.3f (%.1f) | + standard meshFrame() with its draw list %.3f (%.1f)",
                         placed[0], placed[0] * fps, placed[1], placed[1] * fps, placed[2], placed[2] * fps, frame, frame * fps))
            for (name, program, length) in [("sit_idle program", FigureActionStage.Program.clip("sit_idle"), 12.0),
                                            ("pick_up", FigureActionStage.Program.clip("pick_up"), 6.0),
                                            ("stretch", FigureActionStage.Program.clip("stretch"), 6.0),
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
                                    sink &+= stage.meshFrame(standard).items.count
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
                print(String(format: "  %@ at %.0f fps, ms a frame (ms a second), the stage's simulation included: strips within the budget %.3f (%.1f) | standard meshFrame() %.3f (%.1f)",
                             name, fps, s, s * fps, m, m * fps))
            }
        }
        if sink == 42 { print("") }
    }

    /// The continuous bend's area scale at a part-space point (1 px steps, part space and figure space both y down): 1 where the
    /// paint only turns, under 1 where it is squeezed, negative where the bend folds it over.
    static func areaScale(_ skin: FigureSkin, _ part: FigurePart, hairBends: Bool, _ local: Vec2) -> Double {
        let box = FigureRigArt.box(part), hair = hairBends && part == .hair
        func place(_ q: Vec2) -> Vec2 {
            let rest = StripLayout.rest(q, box: box)
            return skin.joints.toFigure.apply(skin.deform(rest, hair ? FigureSkin.hairBinding(at: rest, .reference) : FigureSkin.binding(part, at: rest, .reference)))
        }
        let p = place(local)
        return (place(local + Vec2(x: 1, y: 0)) - p).cross(place(local + Vec2(x: 0, y: 1)) - p)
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
            print(String(format: "    %@ jump %@", method.padding(toLength: 22, withPad: " ", startingAt: 0), stats(jumps)))
            print(String(format: "    %@ error: worst point %@ | outside folds %@ | 99th pct %@ | worst parts %@", String(repeating: " ", count: 22),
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
                    // `size` in 8-px units; the part's lattice may step finer (a shoe's: 4 px).
                    let size = size * part.smallest
                    guard let (i, j) = tile(part, s.local, size: size) else { return nil }
                    let key = (s.partIndex * 1000 + i) * 1000 + j
                    if maps[key] == nil {
                        maps[key] = tileMap(part, i: i, j: j, size: size) { ci, cj in
                            let index = ci * (part.across + 1) + cj
                            let corner = part.corners!.corner(index)
                            return toFigure.apply(frame.skin.deform(corner.rest, corner.binding))
                        }
                    }
                    return maps[key]!.apply(s.local)
                }
            }
        }
        let buffer = UnsafeMutableBufferPointer<SIMD2<Float>>.allocate(capacity: 20_000)
        defer { buffer.deallocate() }
        for cell in cells {
            let m = mesh(cell: cell, hairBends: hairBends)
            let held = points.map { m.locate(part: $0.partIndex, $0.local) }
            measure(label(cell)) { frame in
                _ = m.place(frame.skin, into: buffer)
                return held.map { w in
                    guard let w else { return nil }
                    func v(_ k: Int) -> Vec2 { Vec2(x: Double(buffer[k].x), y: Double(buffer[k].y)) }
                    return v(w.0) * w.3 + v(w.1) * w.4 + v(w.2) * w.5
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

    // MARK: - Flips and seams

    /// The sequences the flip and seam reports run: the walk, the sit chain, pick_up, the stretch and wave at 30 fps.
    static func checkSequences() -> [(String, [Frame])] {
        [("walk, 30 fps, 2 s", walkFrames(rate: 30, seconds: 2)),
         ("sit_idle, 30 fps, 0-6 s", stageFrames("sit_idle", rate: 30, from: 0, seconds: 6)),
         ("pick_up, 30 fps, 0-4 s", stageFrames("pick_up", rate: 30, from: 0, seconds: 4)),
         ("stretch, 30 fps, 0-4 s", stageFrames("stretch", rate: 30, from: 0, seconds: 4)),
         ("wave, 30 fps, 0-3 s", stageFrames("wave", rate: 30, from: 0, seconds: 3))]
    }

    /// Triangles whose signed area in figure space is 0 or less, and whether the continuous bend folds there too (its area
    /// scale under `FigureMesh.creaseArea` at a corner or the centroid): the mesh's triangles invert only where the paint itself
    /// folds over, as the lab's do.
    static func flips() {
        let mesh = FigureMesh.standard
        print("Triangles that flip (signed area <= 0), FigureMesh.standard; 'in folds': the continuous bend's area scale is under 0.3 there:")
        for (name, frames) in checkSequences() {
            var flipped = 0, unexplained = 0, framesWithFlips = 0, foldingItems = 0
            var worstUnexplained = 0.0
            var byPart: [String: Int] = [:]
            for frame in frames {
                var any = false
                foldingItems += frame.mesh.items.filter(\.folds).count
                for part in mesh.parts where part.bends {
                    var t = part.indices.lowerBound
                    while t < part.indices.upperBound {
                        let k = (Int(mesh.indices[t]), Int(mesh.indices[t + 1]), Int(mesh.indices[t + 2]))
                        let a = frame.mesh.positions[k.0], b = frame.mesh.positions[k.1], c = frame.mesh.positions[k.2]
                        let area = Double((b - a).x) * Double((c - a).y) - Double((b - a).y) * Double((c - a).x)
                        if area <= 0 {
                            flipped += 1
                            any = true
                            byPart[part.part.rawValue, default: 0] += 1
                            let corners = [k.0, k.1, k.2].map { Vec2(x: Double(mesh.local[$0].x), y: Double(mesh.local[$0].y)) }
                            let centroid = (corners[0] + corners[1] + corners[2]) * (1.0 / 3)
                            let scale = (corners + [centroid]).map { areaScale(frame.skin, part.part, hairBends: true, $0) }.min()!
                            if scale >= FigureMesh.creaseArea {
                                unexplained += 1
                                worstUnexplained = max(worstUnexplained, -area / part.cellArea)
                            }
                        }
                        t += 3
                    }
                }
                if any { framesWithFlips += 1 }
            }
            let parts = byPart.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
            print(String(format: "  %@ %4d frames: %5d flipped triangle-frames in %3d frames (%@); outside folds %d (worst %.3f of a cell); parts folding (two layers) %d",
                         name.padding(toLength: 26, withPad: " ", startingAt: 0), frames.count, flipped, framesWithFlips, parts.isEmpty ? "none" : parts, unexplained, worstUnexplained,
                         foldingItems))
        }
    }

    /// Neighbouring parts at their joints: points painted in both parts (their PSD overlap), placed by each part's mesh, each
    /// part's strips and each part's continuous bend; how much further apart the two parts put the point than the continuous
    /// bend does (the "seam excess"). The continuous bend's own gap is the art's: two parts' bindings differ at a joint.
    static let joints: [(FigurePart, FigurePart)] = [
        (.thighNear, .shinNear), (.thighFar, .shinFar), (.shinNear, .shoeNear), (.shinFar, .shoeFar),
        (.upperArmNear, .forearmNear), (.upperArmFar, .forearmFar), (.forearmNear, .handNear), (.forearmFar, .handFar),
        (.torso, .thighNear), (.torso, .thighFar), (.torso, .neck), (.torso, .upperArmNear), (.torso, .upperArmFar),
        (.neck, .face), (.scarfCollar, .scarfTail), (.face, .hair),
    ]

    /// The PSD points (4 px grid) painted in both parts.
    static func overlap(_ a: FigurePart, _ b: FigurePart) -> [Vec2] {
        let boxA = FigureRigArt.box(a), boxB = FigureRigArt.box(b)
        let maskA = FigureRigArt.paint(a), maskB = FigureRigArt.paint(b), cell = FigureRigArt.paintCell
        func painted(_ mask: PaintMask, _ box: RigRect, _ p: Vec2) -> Bool {
            let x = p.x - box.x, y = p.y - box.y
            guard x >= 0, y >= 0, x < box.width, y < box.height else { return false }
            return mask.isPainted(column: Int(x / cell), row: Int(y / cell))
        }
        var out: [Vec2] = []
        for y in stride(from: max(boxA.y, boxB.y) + 2, to: min(boxA.y + boxA.height, boxB.y + boxB.height), by: 4) {
            for x in stride(from: max(boxA.x, boxB.x) + 2, to: min(boxA.x + boxA.width, boxB.x + boxB.width), by: 4) {
                let p = Vec2(x: x, y: y)
                if painted(maskA, boxA, p) && painted(maskB, boxB, p) { out.append(p) }
            }
        }
        return out
    }

    static func seams() {
        let mesh = FigureMesh.standard
        print("Seams between neighbouring parts (PSD px): how much further apart two parts draw a point of their overlap than the continuous bend does; points where either part folds (area scale under 0.3) left out.")
        for (name, frames) in checkSequences() {
            print("  \(name):")
            for (a, b) in joints {
                let points = overlap(a, b)
                guard !points.isEmpty else { continue }
                let ia = FigureSkin.drawOrder.firstIndex(of: a)!, ib = FigureSkin.drawOrder.firstIndex(of: b)!
                var meshExcess = 0.0, stripExcess = 0.0, continuous = 0.0
                for frame in frames {
                    func meshPlace(_ index: Int, _ q: Vec2) -> Vec2? {
                        let box = mesh.parts[index].box
                        guard let w = mesh.locate(part: index, q - Vec2(x: box.x, y: box.y)) else { return nil }
                        func v(_ k: Int) -> Vec2 { Vec2(x: Double(frame.mesh.positions[k].x), y: Double(frame.mesh.positions[k].y)) }
                        return v(w.0) * w.3 + v(w.1) * w.4 + v(w.2) * w.5
                    }
                    func stripPlace(_ part: FigurePart, _ q: Vec2) -> Vec2? {
                        let box = FigureRigArt.box(part), local = q - Vec2(x: box.x, y: box.y)
                        guard let pose = frame.strips.parts.first(where: { $0.part == part }),
                              let strip = pose.strips.last(where: { $0.source.contains(local) }) else { return nil }
                        return strip.transform.apply(local)
                    }
                    func exact(_ part: FigurePart, _ q: Vec2) -> Vec2 {
                        // A rigid part's binding is its one bone (`FigureSkin.binding`'s default).
                        let rest = RigSkeleton.rest(q)
                        let binding = part == .hair ? FigureSkin.hairBinding(at: rest, .reference) : FigureSkin.binding(part, at: rest, .reference)
                        return frame.skin.joints.toFigure.apply(frame.skin.deform(rest, binding))
                    }
                    for q in points {
                        let la = q - Vec2(x: FigureRigArt.box(a).x, y: FigureRigArt.box(a).y)
                        let lb = q - Vec2(x: FigureRigArt.box(b).x, y: FigureRigArt.box(b).y)
                        if areaScale(frame.skin, a, hairBends: true, la) < 0.3 || areaScale(frame.skin, b, hairBends: true, lb) < 0.3 { continue }
                        let gap = (exact(a, q) - exact(b, q)).length
                        continuous = max(continuous, gap)
                        if let pa = meshPlace(ia, q), let pb = meshPlace(ib, q) { meshExcess = max(meshExcess, (pa - pb).length - gap) }
                        if let pa = stripPlace(a, q), let pb = stripPlace(b, q) { stripExcess = max(stripExcess, (pa - pb).length - gap) }
                    }
                }
                print(String(format: "    %@ %@ %4d points: continuous gap up to %5.2f | excess: strips %5.2f, mesh %5.2f",
                             a.rawValue.padding(toLength: 12, withPad: " ", startingAt: 0), b.rawValue.padding(toLength: 12, withPad: " ", startingAt: 0), points.count, continuous, stripExcess, meshExcess))
            }
        }
    }

    // MARK: - Goldens

    /// The poses the goldens hold: Home's walk at four frames (30 fps after 8 s), and clips on the preview's stage at chosen
    /// frames (30 fps from its start). `golden pick` prints how they were chosen: the walk's frames where each shoe's crease
    /// squeezes most triangles, the frame of each clip with the most squeezed leg triangles or the hands highest.
    struct GoldenPose {
        let name: String
        let clip: String?
        let frame: Int
    }

    static let goldenPoses: [GoldenPose] = [
        GoldenPose(name: "walk, frame 1", clip: nil, frame: 1),
        GoldenPose(name: "walk, one shoe's crease at push-off", clip: nil, frame: 6),
        GoldenPose(name: "walk, frame 14", clip: nil, frame: 14),
        GoldenPose(name: "walk, the other shoe's crease at push-off", clip: nil, frame: 22),
        GoldenPose(name: "sit_idle, sitting down (deepest knee fold)", clip: "sit_idle", frame: 42),
        GoldenPose(name: "pick_up, deepest bend", clip: "pick_up", frame: 27),
        GoldenPose(name: "stretch, hands highest", clip: "stretch", frame: 58),
        GoldenPose(name: "wave, hand highest", clip: "wave", frame: 43),
    ]

    /// A golden pose's mesh frame, made as FigureRigTests' `MeshGoldenTests` makes it.
    static func goldenFrame(_ pose: GoldenPose) -> FigureMeshFrame {
        if let clip = pose.clip {
            var stage = stage(clip)
            for f in 1...pose.frame { stage.advance(to: 800_000_000 + Double(f) / 30) }
            return stage.meshFrame()
        }
        var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
        rig.advance(to: 8)
        for f in 1...pose.frame { rig.advance(to: 8 + Double(f) / 30) }
        return rig.meshFrame()
    }

    /// How the golden frames were chosen: per sequence, the frame (30 fps) where its criterion peaks.
    static func pickGoldens() {
        let mesh = FigureMesh.standard
        /// Triangles of `parts` whose area keeps under `FigureMesh.creaseArea` (folded or squeezed).
        func squeezed(_ frame: FigureMeshFrame, _ parts: [FigurePart]) -> Int {
            var n = 0
            for part in mesh.parts where parts.contains(part.part) {
                var t = part.indices.lowerBound
                while t < part.indices.upperBound {
                    let a = frame.positions[Int(mesh.indices[t])], b = frame.positions[Int(mesh.indices[t + 1])]
                    let c = frame.positions[Int(mesh.indices[t + 2])]
                    let area = Double((b - a).x) * Double((c - a).y) - Double((b - a).y) * Double((c - a).x)
                    if area < FigureMesh.creaseArea * part.cellArea { n += 1 }
                    t += 3
                }
            }
            return n
        }
        /// The top of a rigid part's quad (figure y, up is less).
        func top(_ frame: FigureMeshFrame, _ part: FigurePart) -> Double {
            let k = mesh.parts.firstIndex { $0.part == part }!
            return mesh.parts[k].vertices.map { Double(frame.positions[$0].y) }.min()!
        }
        let walk = walkFrames(rate: 30, seconds: 33.0 / 30)
        let shoes = walk.indices.map { squeezed(walk[$0].mesh, [.shoeNear, .shoeFar]) }
        print("walk (30 fps after 8 s): shoe triangles squeezed under 0.3, by frame: "
              + shoes.enumerated().map { "\($0.offset + 1):\($0.element)" }.joined(separator: " "))
        let legs: [FigurePart] = [.thighNear, .thighFar, .shinNear, .shinFar]
        for (clip, byLegs, seconds) in [("sit_idle", true, 6.0), ("pick_up", true, 4.0), ("stretch", false, 4.0), ("wave", false, 3.0)] {
            let frames = stageFrames(clip, rate: 30, from: 0, seconds: seconds)
            let scores: [Double] = frames.map { byLegs ? Double(squeezed($0.mesh, legs)) : -min(top($0.mesh, .handNear), top($0.mesh, .handFar)) }
            let best = scores.indices.max { scores[$0] < scores[$1] }!
            print(String(format: "%@: %@ peaks at frame %d (%.2f s): %.1f", clip, byLegs ? "squeezed leg triangles" : "the hands' height",
                         best + 1, Double(best + 1) / 30, scores[best]))
        }
    }

    /// FNV-1a over the indices (little-endian UInt16): the mesh's triangles as one number.
    static func indexHash(_ indices: [UInt16]) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for i in indices {
            for byte in [UInt8(i & 0xff), UInt8(i >> 8)] { h = (h ^ UInt64(byte)) &* 0x0000_0100_0000_01b3 }
        }
        return String(format: "%016llx", h)
    }

    /// Writes tools/figure-rig/fixtures/mesh-poses.json (or `path`).
    static func golden(_ path: String) {
        let mesh = FigureMesh.standard
        var poses: [[String: Any]] = []
        for pose in goldenPoses {
            let frame = goldenFrame(pose)
            let items: [[String: Any]] = frame.items.map { item in
                var entry: [String: Any] = ["part": item.part.rawValue, "layers": item.layers.map { [$0.lowerBound, $0.upperBound] }]
                if let attachment = item.attachment { entry["attachment"] = attachment }
                return entry
            }
            var entry: [String: Any] = ["name": pose.name, "frame": pose.frame, "items": items,
                                        "positions": frame.positions.flatMap { [Int((Double($0.x) * 100).rounded()), Int((Double($0.y) * 100).rounded())] }]
            if let clip = pose.clip { entry["clip"] = clip }
            poses.append(entry)
        }
        let document: [String: Any] = [
            "comment": "FigureMesh.standard's vertices (figure space, hundredths of a PSD px, x then y) for a few poses, and each pose's draw list; written by tools/figure-rig/mesh-probe/run.sh golden; checked by Tests/FigureRigTests/MeshTests.swift (MeshGoldenTests) within 0.01 px. Walk: FigureRig(WalkParameters(), stripTolerance 3) advanced to 8 s, then frame by frame at 30 fps. Clip: FigureActionStage(program: .clip, WalkParameters(), bundled clips and states, stripTolerance 3, time 800000000) advanced frame by frame at 30 fps.",
            "mesh": ["vertices": mesh.vertexCount, "triangles": mesh.triangleCount, "indexHash": indexHash(mesh.indices)],
            "poses": poses,
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
            try data.write(to: URL(fileURLWithPath: path))
            print("mesh-probe golden: \(poses.count) poses, \(mesh.vertexCount) vertices each -> \(path) (\(data.count) bytes)")
        } catch {
            print("mesh-probe golden: \(error)")
        }
    }

    // MARK: - Export for render_mesh_pair.py

    /// A pose as the app probe exports it: parts back to front, each strip [sx, sy, sw, sh, a, b, c, d, tx, ty].
    static func json(_ pose: FigurePose) -> [[String: Any]] {
        pose.parts.map { part in
            let strips: [[Double]] = part.strips.map { strip in
                let s = strip.source, m = strip.transform
                return [s.x, s.y, s.width, s.height, m.a, m.b, m.c, m.d, m.tx, m.ty].map { ($0 * 1e4).rounded() / 1e4 }
            }
            var entry: [String: Any] = ["part": part.part.rawValue, "strips": strips]
            if let attachment = part.attachment { entry["attachment"] = attachment }
            return entry
        }
    }

    /// `export OUT.json walk|CLIP [--rate HZ] [--from S] [--seconds S]`: each frame's strips (as the app probe exports them)
    /// and mesh (positions and draw list), with the mesh's static data once.
    static func export(_ arguments: [String]) {
        guard arguments.count >= 2 else { print("usage: export OUT.json walk|CLIP [--rate HZ] [--from S] [--seconds S]"); return }
        func option(_ name: String, _ fallback: Double) -> Double {
            guard let i = arguments.firstIndex(of: name), i + 1 < arguments.count, let v = Double(arguments[i + 1]) else { return fallback }
            return v
        }
        let path = arguments[0], sequence = arguments[1]
        let rate = option("--rate", 30), from = option("--from", 0)
        let frames: [Frame]
        if sequence == "walk" {
            frames = walkFrames(rate: rate, seconds: option("--seconds", 65.0 / 30), first: Int((from * rate).rounded()) + 1)
        } else {
            frames = stageFrames(sequence, rate: rate, from: from, seconds: option("--seconds", 4))
        }
        let mesh = FigureMesh.standard
        let parts: [[String: Any]] = mesh.parts.map {
            ["part": $0.part.rawValue, "bends": $0.bends, "vertices": [$0.vertices.lowerBound, $0.vertices.upperBound],
             "indices": [$0.indices.lowerBound, $0.indices.upperBound]]
        }
        func round(_ v: Float) -> Double { (Double(v) * 1e3).rounded() / 1e3 }
        let out: [[String: Any]] = frames.map { frame in
            let items: [[String: Any]] = frame.mesh.items.map { item in
                var entry: [String: Any] = ["part": item.part.rawValue, "meshPart": item.meshPart, "drawable": item.isDrawable,
                                            "layers": item.layers.map { [$0.lowerBound, $0.upperBound] }]
                if let attachment = item.attachment { entry["attachment"] = attachment }
                if let m = item.map { entry["map"] = [m.a, m.b, m.c, m.d, m.tx, m.ty] }
                return entry
            }
            return ["time": frame.time, "pose": json(frame.strips),
                    "mesh": ["positions": frame.mesh.positions.flatMap { [round($0.x), round($0.y)] }, "items": items]]
        }
        let document: [String: Any] = [
            "state": sequence == "walk" ? "Home's walk: young body, Steady, 5°, set C; strips at 3 px" : "\(sequence) on the preview's stage; strips within the app's budget",
            "fps": rate, "frames": out,
            "mesh": ["parts": parts, "local": mesh.local.flatMap { [round($0.x), round($0.y)] }, "indices": mesh.indices.map(Int.init)],
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
            try data.write(to: URL(fileURLWithPath: path))
            print("mesh-probe export: \(frames.count) frames of \(sequence) -> \(path) (\(data.count) bytes)")
        } catch {
            print("mesh-probe export: \(error)")
        }
    }

    /// `counts`, `time`, `accuracy`, `flips`, `seams`, `golden [OUT]`, `export OUT SEQUENCE ...`, or the first three.
    public static func run(_ arguments: [String]) {
        let mode = arguments.first ?? "all"
        if mode == "all" || mode == "counts" { counts() }
        if mode == "all" || mode == "time" { timing() }
        if mode == "all" || mode == "accuracy" { accuracy() }
        if mode == "flips" { flips() }
        if mode == "seams" { seams() }
        if mode == "golden" && arguments.dropFirst().first == "pick" { pickGoldens(); return }
        if mode == "golden" { golden(arguments.count > 1 ? arguments[1] : "tools/figure-rig/fixtures/mesh-poses.json") }
        if mode == "export" { export(Array(arguments.dropFirst())) }
    }
}

extension RigRect {
    fileprivate func contains(_ p: Vec2) -> Bool { p.x >= x && p.x <= x + width && p.y >= y && p.y <= y + height }
}
