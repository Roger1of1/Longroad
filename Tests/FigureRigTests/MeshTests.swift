import Foundation
import Testing
@testable import FigureRig

/// The figure as fixed triangle meshes (`FigureMesh`, the GPU mesh plan's phase P1): the mesh's structure, its agreement with the
/// parts lab and with today's strips, its triangles where the pose folds, how neighbouring parts meet, its smoothness, and the
/// goldens. Measured numbers (Linux, `tools/figure-rig/mesh-probe/run.sh accuracy | flips | seams`) are in
/// docs/research/2026-11-02-mesh-p1.md.
@Suite("FigureRig meshes")
struct MeshTests {

    /// Home's walk (young, Steady, 5°, strips at 3 px) after 8 s, `frames` frames at `rate`.
    static func walk(rate: Double, frames: Int, from first: Int = 1) -> [FigureRig] {
        var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
        rig.advance(to: 8)
        return (first..<(first + frames)).map { f in
            rig.advance(to: 8 + Double(f) / rate)
            return rig
        }
    }

    /// A clip on the DEBUG preview's stage, every 1/`rate` s from `from` for `frames` frames.
    static func stage(_ clip: String, rate: Double, from: Double, frames: Int) -> [FigureActionStage] {
        let t0 = 800_000_000.0
        var stage = FigureActionStage(program: .clip(clip), parameters: WalkParameters(), clips: .bundled, states: FigureStates.bundled,
                                      stripTolerance: 3, time: t0)
        var out: [FigureActionStage] = []
        let first = Int((from * rate).rounded())
        for f in 1..<(first + frames) {
            stage.advance(to: t0 + Double(f) / rate)
            if f >= first { out.append(stage) }
        }
        return out
    }

    /// The skin a stage's mesh frame is made from (as `FigureActionStage.meshFrame` makes it), with the ground offset.
    static func skin(_ stage: FigureActionStage) -> (FigureSkin, Vec2) {
        let p = stage.engineNow(), frame = p.interpolated()
        let at = FigureGround.point(along: stage.offset(of: p), slopeDegrees: p.slopeDegrees)
        return (FigureSkin(joints: frame.joints, flex: p.parameters.flex, hairRotation: frame.hairRotation, tuftRotation: frame.tuftRotation, skeleton: .reference),
                Vec2(x: at.x, y: at.y))
    }

    static func point(_ v: SIMD2<Float>) -> Vec2 { Vec2(x: Double(v.x), y: Double(v.y)) }

    /// A part-space point as the mesh draws it this frame (the triangle holding it, its vertices blended).
    static func drawn(_ mesh: FigureMesh, _ frame: FigureMeshFrame, part k: Int, _ local: Vec2) -> Vec2? {
        guard let w = mesh.locate(part: k, local) else { return nil }
        return point(frame.positions[w.0]) * w.3 + point(frame.positions[w.1]) * w.4 + point(frame.positions[w.2]) * w.5
    }

    /// Where the continuous bend puts a part-space point, and its area scale there (1 px steps; negative where it folds).
    static func continuous(_ skin: FigureSkin, _ part: FigurePart, _ local: Vec2, offset: Vec2 = .zero) -> (Vec2, Double) {
        let box = part.artBox
        func place(_ q: Vec2) -> Vec2 {
            let rest = StripLayout.rest(q, box: box)
            let binding = part == .hair ? FigureSkin.hairBinding(at: rest, .reference) : FigureSkin.binding(part, at: rest, .reference)
            return skin.joints.toFigure.apply(skin.deform(rest, binding)) + offset
        }
        let p = place(local)
        return (p, (place(local + Vec2(x: 1, y: 0)) - p).cross(place(local + Vec2(x: 0, y: 1)) - p))
    }

    // MARK: - Structure

    @Test("the standard mesh: graded cells trimmed to the paint, UInt16 indices, every triangle positive in part space, along the bone, watertight")
    func structure() {
        let mesh = FigureMesh.standard
        #expect(mesh.parts.map(\.part) == FigureSkin.drawOrder)
        #expect(mesh.vertexCount < 65_536 && mesh.indices.allSatisfy { Int($0) < mesh.vertexCount })
        // Measured: 2,754 vertices and 4,620 triangles (untrimmed, the plan's 3,593 and 6,308).
        #expect(mesh.vertexCount > 2_000 && mesh.vertexCount < 3_600, "\(mesh.vertexCount) vertices")
        #expect(mesh.triangleCount > 3_500 && mesh.triangleCount < 6_400, "\(mesh.triangleCount) triangles")
        var next = 0, nextIndex = 0
        for part in mesh.parts {
            #expect(part.vertices.lowerBound == next && part.indices.lowerBound == nextIndex, "\(part.part): contiguous")
            next = part.vertices.upperBound
            nextIndex = part.indices.upperBound
            let bends = FigureSkin.bends(part.part) || part.part == .hair
            #expect(part.bends == bends, "\(part.part)")
            if !bends {
                #expect(part.vertices.count == 4 && part.triangleCount == 2, "\(part.part): one quad")
                continue
            }
            let side = FigureMesh.Cells.graded.side(part.part)
            #expect(part.cellWidth <= side + 1e-9 && part.cellHeight <= side + 1e-9, "\(part.part): cells within \(side) px")
            // Every vertex inside the box, every index within the part.
            for v in part.vertices {
                let p = mesh.local[v]
                #expect(p.x >= 0 && p.y >= 0 && Double(p.x) <= part.box.width + 1e-3 && Double(p.y) <= part.box.height + 1e-3)
            }
            var edges: [Int: [Bool]] = [:]   // undirected edge (low * n + high) -> its directions (low to high?)
            let paint = StripLayout.PaintIndex(FigureRigArt.paint(part.part))
            let line = FigureSkin.restAxis(part.part, .reference) ?? FigureSkin.hairAxis(.reference)!
            let alongRows = abs(line.to.y - line.from.y) >= abs(line.to.x - line.from.x)
            var lastAlong = -1
            var t = part.indices.lowerBound
            while t < part.indices.upperBound {
                let k = [Int(mesh.indices[t]), Int(mesh.indices[t + 1]), Int(mesh.indices[t + 2])]
                #expect(k.allSatisfy { part.vertices.contains($0) }, "\(part.part): a triangle reaches outside its part")
                let a = Self.point(mesh.local[k[0]]), b = Self.point(mesh.local[k[1]]), c = Self.point(mesh.local[k[2]])
                let area = (b - a).cross(c - a)
                #expect(abs(area / (part.cellWidth * part.cellHeight) - 1) < 1e-3, "\(part.part): a triangle of half a cell, positive")
                // Along the bone: the cell's index along it never goes back.
                let centroid = (a + b + c) * (1.0 / 3)
                let along = alongRows ? Int(centroid.y / part.cellHeight) : Int(centroid.x / part.cellWidth)
                #expect(along >= lastAlong, "\(part.part): triangles out of order along the bone")
                lastAlong = along
                for (p, q) in [(k[0], k[1]), (k[1], k[2]), (k[2], k[0])] {
                    edges[min(p, q) * mesh.vertexCount + max(p, q), default: []].append(p < q)
                }
                t += 3
            }
            for (key, directions) in edges {
                #expect(directions.count <= 2, "\(part.part): an edge in \(directions.count) triangles")
                if directions.count == 2 {
                    #expect(directions[0] != directions[1], "\(part.part): neighbours wound alike")
                } else {
                    // A boundary edge: on the box's edge, or beside a cell left out because no paint lies within the margin.
                    let p = Self.point(mesh.local[key / mesh.vertexCount]), q = Self.point(mesh.local[key % mesh.vertexCount])
                    let middle = (p + q) * 0.5, horizontal = abs(p.y - q.y) < 1e-6
                    let onBox = horizontal ? (middle.y < 1e-3 || middle.y > part.box.height - 1e-3) : (middle.x < 1e-3 || middle.x > part.box.width - 1e-3)
                    if !onBox {
                        let m = FigureMesh.defaultTrimMargin
                        let probes = horizontal ? [middle + Vec2(x: 0, y: part.cellHeight / 2), middle - Vec2(x: 0, y: part.cellHeight / 2)]
                            : [middle + Vec2(x: part.cellWidth / 2, y: 0), middle - Vec2(x: part.cellWidth / 2, y: 0)]
                        let empty = probes.contains { c in
                            mesh.locate(part: mesh.parts.firstIndex { $0.part == part.part }!, c) == nil
                                && !paint.anyPaint(RigRect(x: c.x - part.cellWidth / 2 - m + 0.01, y: c.y - part.cellHeight / 2 - m + 0.01,
                                                           width: part.cellWidth + 2 * m - 0.02, height: part.cellHeight + 2 * m - 0.02))
                        }
                        #expect(empty, "\(part.part): a boundary edge inside the paint at \(middle)")
                    }
                }
            }
            // Every painted cell's centre is covered.
            let mask = FigureRigArt.paint(part.part), cell = FigureRigArt.paintCell
            let index = mesh.parts.firstIndex { $0.part == part.part }!
            for row in 0..<mask.rows {
                for column in 0..<mask.columns where mask.isPainted(column: column, row: row) {
                    let q = Vec2(x: min((Double(column) + 0.5) * cell, part.box.width), y: min((Double(row) + 0.5) * cell, part.box.height))
                    #expect(mesh.locate(part: index, q) != nil, "\(part.part): paint at \(q) outside the mesh")
                }
            }
        }
        #expect(next == mesh.vertexCount && nextIndex == mesh.indices.count)
        // Texture coordinates: the part-space point across the image's rect (here the box itself: 0 to 1).
        let uv = mesh.textureCoordinates { RigRect(x: 0, y: 0, width: $0.artBox.width, height: $0.artBox.height) }
        for part in mesh.parts {
            for v in part.vertices {
                #expect(abs(Double(uv[v].x) * part.box.width - Double(mesh.local[v].x)) < 1e-3)
                #expect(abs(Double(uv[v].y) * part.box.height - Double(mesh.local[v].y)) < 1e-3)
            }
        }
    }

    @Test("the parts lab's grid (22 px cells, untrimmed, the hair rigid) lands every vertex within 0.02 px of the lab's skinned meshes")
    func labParity() throws {
        let fixture = try LabFixture.load()
        let mesh = FigureMesh(cells: .uniform(22), hairBends: false, trimMargin: nil)
        var cases = 0
        for labCase in fixture.cases {
            guard let labMesh = labCase.mesh else { continue }
            cases += 1
            var rig = FigureRig(parameters: fixture.parameters(labCase))
            rig.advance(to: Double(labMesh.step) / fixture.stepHz)
            let frame = mesh.frame(FigureSkin(joints: rig.skeleton(), flex: 0.8, skeleton: .reference))
            var worst = 0.0
            for part in mesh.parts {
                let lab = try #require(labMesh.parts[part.part.rawValue])
                #expect(lab.vertices == part.vertices.count, "\(part.part)")
                for (k, v) in part.vertices.enumerated() {
                    let p = frame.positions[v]
                    worst = max(worst, hypot(Double(p.x) - lab.positions[2 * k], Double(p.y) - lab.positions[2 * k + 1]))
                }
            }
            #expect(worst < LabGoldenTests.meshTolerance, "\(labCase.walk), \(labCase.slopeDegrees)°: largest vertex difference \(worst) px")
        }
        #expect(cases == 3)
    }

    // MARK: - Against the strips

    @Test("a mesh frame draws what the strips draw: the same parts in the same order, attachments and rigid maps (walk, blend, every clip, hand-over)")
    func drawList() {
        func same(_ frame: FigureMeshFrame, _ pose: FigurePose, _ label: String) {
            #expect(frame.items.map(\.part) == pose.parts.map(\.part), "\(label): order")
            #expect(frame.items.map(\.attachment) == pose.parts.map(\.attachment), "\(label): attachments")
            #expect(frame.positions.count == FigureMesh.standard.vertexCount)
            for (item, part) in zip(frame.items, pose.parts) {
                #expect(item.isDrawable, "\(label): \(item.part)")
                #expect(item.meshPart == FigureMesh.standard.parts.firstIndex { $0.part == item.part })
                guard let map = item.map else { continue }   // a bending part: its vertices are checked elsewhere
                #expect(part.strips.count == 1, "\(label): \(item.part)")
                let t = part.strips[0].transform
                let error = [map.a - t.a, map.b - t.b, map.c - t.c, map.d - t.d, (map.tx - t.tx) / 1000, (map.ty - t.ty) / 1000].map(abs).max()!
                #expect(error < 1e-9, "\(label): \(item.part)'s map differs from its strip's by \(error)")
            }
        }
        for rig in Self.walk(rate: 30, frames: 4) { same(rig.meshFrame(), rig.pose(), "walk") }
        // Two walks blended (RigPoseSource's walk change).
        var other = FigureRig(parameters: WalkParameters(labBody: 3, labSpirit: 0, slopeDegrees: 5), stripTolerance: 3)
        other.advance(to: 8.4)
        let rig = Self.walk(rate: 30, frames: 12).last!
        let blend = rig.frame().blended(to: other.frame(), weight: 0.4)
        same(rig.meshFrame(blend), rig.pose(blend), "walk blend")
        // Every bundled clip on the preview's stage, a frame every 0.4 s: draw orders, part swaps and blinks.
        var orders = Set<[FigurePart]>(), swapped = 0
        for name in FigureClipLibrary.bundled.names {
            for stage in Self.stage(name, rate: 2.5, from: 0.4, frames: 8) {
                let frame = stage.meshFrame()
                same(frame, stage.pose(), name)
                orders.insert(frame.items.map(\.part))
                swapped += frame.items.filter { $0.attachment != nil }.count
            }
        }
        #expect(orders.count > 1, "some clip reorders the parts")
        #expect(swapped > 0, "some clip swaps a part's art")
        // The stretch's hand-over to the walk.
        var player = FigureActionPlayer(parameters: WalkParameters(), time: 0)
        let played = player.play(clip: "stretch")
        #expect(played)
        _ = player.advance(to: 2)
        same(player.meshFrame(handingOverTo: rig, weight: 0.4), player.pose(handingOverTo: rig, weight: 0.4), "hand-over")
    }

    @Test("a bending part's vertices lie where the strips draw the same paint, within their tolerance (walk)")
    func nearTheStrips() {
        let mesh = FigureMesh.standard
        for rig in Self.walk(rate: 30, frames: 33).enumerated().filter({ $0.offset % 4 == 0 }).map(\.element) {
            let frame = rig.meshFrame(), pose = rig.pose()
            var worst = 0.0
            for part in mesh.parts where part.bends {
                guard let strips = pose.parts.first(where: { $0.part == part.part })?.strips, strips.count > 1 else { continue }
                for v in part.vertices {
                    let q = Self.point(mesh.local[v])
                    // The strip that wins the point (the last whose slice holds it), unless it lies in a fold.
                    guard let strip = strips.last(where: { $0.source.x <= q.x && q.x <= $0.source.x + $0.source.width
                        && $0.source.y <= q.y && q.y <= $0.source.y + $0.source.height }), strip.areaScale > FigureMesh.creaseArea,
                        Self.continuous(rig.meshSkin, part.part, q).1 > FigureMesh.creaseArea else { continue }
                    worst = max(worst, (strip.transform.apply(q) - Self.point(frame.positions[v])).length)
                }
            }
            // Strips at 3 px stray up to about 4 px from the bend outside folds (the plan's M2: the shoe's crease up to 9.9).
            #expect(worst < 10.5, "a vertex \(worst) px from the strips")
        }
    }

    @Test("a mesh frame is a function of its pose: the same time gives the same frame, at any frame rate")
    func determinism() {
        let a = Self.walk(rate: 30, frames: 15).last!, b = Self.walk(rate: 60, frames: 30).last!
        #expect(a.time == b.time)
        #expect(a.meshFrame() == b.meshFrame())
        #expect(a.meshFrame() == a.meshFrame())
        let s30 = Self.stage("wave", rate: 30, from: 1, frames: 1)[0], s60 = Self.stage("wave", rate: 60, from: 1, frames: 1)[0]
        #expect(s30.meshFrame() == s60.meshFrame())
        // The positions do not depend on which mesh instance is asked: a fresh build is the same, bit for bit.
        let fresh = FigureMesh()
        #expect(fresh.local == FigureMesh.standard.local && fresh.indices == FigureMesh.standard.indices)
        #expect(s30.meshFrame(fresh) == s30.meshFrame())
    }

    // MARK: - Folds, seams, smoothness

    /// Sequences the fold and seam checks run: Home's walk, sitting down and picking up.
    static let folding: [(String, [(FigureMeshFrame, FigureSkin, Vec2)])] = {
        let walk = MeshTests.walk(rate: 30, frames: 33).map { ($0.meshFrame(), $0.meshSkin, Vec2.zero) }
        func clip(_ name: String, from: Double, frames: Int) -> [(FigureMeshFrame, FigureSkin, Vec2)] {
            MeshTests.stage(name, rate: 15, from: from, frames: frames).map { stage in
                let (skin, offset) = MeshTests.skin(stage)
                return (stage.meshFrame(), skin, offset)
            }
        }
        return [("walk", walk), ("sit_idle", clip("sit_idle", from: 0.2, frames: 45)), ("pick_up", clip("pick_up", from: 0.2, frames: 45))]
    }()

    @Test("triangles flip only where the continuous bend folds the paint over; a folding part's layers split along the bone")
    func flipsOnlyInFolds() {
        let mesh = FigureMesh.standard
        var flipped = 0, folding = 0
        for (name, frames) in Self.folding {
            for (frame, skin, _) in frames {
                for (k, part) in mesh.parts.enumerated() where part.bends {
                    var t = part.indices.lowerBound
                    while t < part.indices.upperBound {
                        let v = [Int(mesh.indices[t]), Int(mesh.indices[t + 1]), Int(mesh.indices[t + 2])]
                        let p = v.map { Self.point(frame.positions[$0]) }
                        if (p[1] - p[0]).cross(p[2] - p[0]) <= 0 {
                            flipped += 1
                            let corners = v.map { Self.point(mesh.local[$0]) }
                            let centroid = (corners[0] + corners[1] + corners[2]) * (1.0 / 3)
                            let scale = (corners + [centroid]).map { Self.continuous(skin, part.part, $0).1 }.min()!
                            #expect(scale < FigureMesh.creaseArea, "\(name): \(part.part) flips where the bend keeps \(scale) of the area")
                        }
                        t += 3
                    }
                    let item = frame.items.first { $0.meshPart == k }!
                    #expect(item.layers.first?.lowerBound == part.indices.lowerBound && item.layers.last?.upperBound == part.indices.upperBound)
                    if item.folds {
                        folding += 1
                        #expect(item.layers.count == 2 && item.layers[0].upperBound == item.layers[1].lowerBound)
                        #expect(part.rowStarts.contains(item.layers[1].lowerBound), "\(name): a split inside a row of cells")
                    }
                }
            }
        }
        // Measured: the walk's shoes crease at push-off, the knees and elbows fold seated and picking up.
        #expect(flipped > 0 && folding > 0)
    }

    @Test("neighbouring parts meet where the continuous bend puts them: no seam opens wider than 4 px beyond it (strips: up to 10)")
    func seams() {
        let mesh = FigureMesh.standard
        let joints: [(FigurePart, FigurePart)] = [
            (.thighNear, .shinNear), (.thighFar, .shinFar), (.shinNear, .shoeNear), (.shinFar, .shoeFar), (.upperArmNear, .forearmNear),
            (.upperArmFar, .forearmFar), (.forearmNear, .handNear), (.forearmFar, .handFar), (.torso, .thighNear), (.torso, .thighFar),
            (.torso, .neck), (.scarfCollar, .scarfTail), (.face, .hair),
        ]
        var worst = 0.0, checked = 0
        for (a, b) in joints {
            let ia = mesh.parts.firstIndex { $0.part == a }!, ib = mesh.parts.firstIndex { $0.part == b }!
            let boxA = a.artBox, boxB = b.artBox
            // PSD points (8 px grid) painted in both parts.
            var points: [Vec2] = []
            let maskA = FigureRigArt.paint(a), maskB = FigureRigArt.paint(b), cell = FigureRigArt.paintCell
            for y in stride(from: max(boxA.y, boxB.y) + 2, to: min(boxA.y + boxA.height, boxB.y + boxB.height), by: 8) {
                for x in stride(from: max(boxA.x, boxB.x) + 2, to: min(boxA.x + boxA.width, boxB.x + boxB.width), by: 8)
                where maskA.isPainted(column: Int((x - boxA.x) / cell), row: Int((y - boxA.y) / cell))
                    && maskB.isPainted(column: Int((x - boxB.x) / cell), row: Int((y - boxB.y) / cell)) {
                    points.append(Vec2(x: x, y: y))
                }
            }
            #expect(!points.isEmpty, "\(a) and \(b) overlap")
            for (_, frames) in Self.folding {
                for (frame, skin, offset) in frames {
                    for q in points {
                        let la = q - Vec2(x: boxA.x, y: boxA.y), lb = q - Vec2(x: boxB.x, y: boxB.y)
                        let (ca, sa) = Self.continuous(skin, a, la, offset: offset), (cb, sb) = Self.continuous(skin, b, lb, offset: offset)
                        guard sa >= FigureMesh.creaseArea, sb >= FigureMesh.creaseArea,
                              let pa = Self.drawn(mesh, frame, part: ia, la), let pb = Self.drawn(mesh, frame, part: ib, lb) else { continue }
                        worst = max(worst, (pa - pb).length - (ca - cb).length)
                        checked += 1
                    }
                }
            }
        }
        // Measured (the probe's seams, 4 px grid): at most 3.1 px (pick_up, the far knee next to its fold); strips up to 9.8.
        #expect(checked > 10_000)
        #expect(worst < 4, "a seam opens \(worst) px beyond the continuous bend's")
    }

    @Test("smooth at 240 Hz: a painted point moves off the continuous bend by at most 0.25 px a step, and strays at most 2.5 px outside folds")
    func smooth() {
        let mesh = FigureMesh.standard
        // Points on an 8 px grid over the bending parts' paint.
        var samples: [(Int, FigurePart, Vec2)] = []
        for (k, part) in mesh.parts.enumerated() where part.bends {
            let mask = FigureRigArt.paint(part.part), cell = FigureRigArt.paintCell
            for row in stride(from: 0, to: mask.rows, by: 2) {
                for column in stride(from: 0, to: mask.columns, by: 2) where mask.isPainted(column: column, row: row) {
                    samples.append((k, part.part, Vec2(x: (Double(column) + 0.5) * cell, y: (Double(row) + 0.5) * cell)))
                }
            }
        }
        let walk = Self.walk(rate: 240, frames: 30).map { ($0.meshFrame(), $0.meshSkin, Vec2.zero) }
        let sit = Self.stage("sit_idle", rate: 240, from: 0.6, frames: 30).map { stage in
            let (skin, offset) = Self.skin(stage)
            return (stage.meshFrame(), skin, offset)
        }
        for (name, frames) in [("walk", walk), ("sit_idle", sit)] {
            var previous: [Vec2?] = []
            var jump = 0.0, error = 0.0
            for (frame, skin, offset) in frames {
                let errors: [Vec2?] = samples.map { k, part, q in
                    let (exact, scale) = Self.continuous(skin, part, q, offset: offset)
                    guard let p = Self.drawn(mesh, frame, part: k, q) else { return nil }
                    if abs(scale) >= 0.3 { error = max(error, (p - exact).length) }
                    return p - exact
                }
                for (a, b) in zip(errors, previous) { if let a, let b { jump = max(jump, (a - b).length) } }
                previous = errors
            }
            // Measured (the probe's 4 px grid, the plan's M2): 0.11 px a step, 2.0 px off in the walk, 0.5 seated.
            #expect(jump < 0.25, "\(name): a point jumps \(jump) px between 240 Hz steps")
            #expect(error < 2.5, "\(name): a point \(error) px off the continuous bend outside folds")
        }
    }
}

extension FigureRig {
    /// The skin `meshFrame()` is made from.
    var meshSkin: FigureSkin { FigureSkin(joints: skeleton(), flex: parameters.flex, skeleton: .reference) }
}

/// The standard mesh's vertices for a few poses (`tools/figure-rig/fixtures/mesh-poses.json`, written by
/// `tools/figure-rig/mesh-probe/run.sh golden`): a change to the cells, the trim, the triangles' order or the deformation shows
/// here. Within 0.01 px (the fixture rounds to 0.01 px; macOS and Linux differ in the last bits of their maths).
@Suite("FigureRig mesh goldens")
struct MeshGoldenTests {
    struct Fixture: Decodable {
        struct Mesh: Decodable {
            let vertices: Int
            let triangles: Int
            let indexHash: String
        }

        struct Item: Decodable {
            let part: String
            let attachment: String?
            let layers: [[Int]]
        }

        struct Pose: Decodable {
            let name: String
            let clip: String?
            let frame: Int
            let items: [Item]
            let positions: [Int]
        }

        let mesh: Mesh
        let poses: [Pose]
    }

    /// FNV-1a over the indices as little-endian UInt16 (as the probe writes it).
    static func indexHash(_ indices: [UInt16]) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for i in indices {
            for byte in [UInt8(i & 0xff), UInt8(i >> 8)] { h = (h ^ UInt64(byte)) &* 0x0000_0100_0000_01b3 }
        }
        return String(h, radix: 16).leftPadded(to: 16)
    }

    @Test("the standard mesh's vertices for eight poses (walk, seated, picking up, the stretch, a wave) within 0.01 px of the goldens")
    func goldens() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("tools/figure-rig/fixtures/mesh-poses.json")
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        let mesh = FigureMesh.standard
        #expect(mesh.vertexCount == fixture.mesh.vertices && mesh.triangleCount == fixture.mesh.triangles)
        #expect(Self.indexHash(mesh.indices) == fixture.mesh.indexHash, "the triangles changed: run tools/figure-rig/mesh-probe/run.sh golden")
        #expect(fixture.poses.count == 8)
        for pose in fixture.poses {
            let frame: FigureMeshFrame
            if let clip = pose.clip {
                var stage = FigureActionStage(program: .clip(clip), parameters: WalkParameters(), clips: .bundled, states: FigureStates.bundled,
                                              stripTolerance: 3, time: 800_000_000)
                for f in 1...pose.frame { stage.advance(to: 800_000_000 + Double(f) / 30) }
                frame = stage.meshFrame()
            } else {
                var rig = FigureRig(parameters: WalkParameters(), stripTolerance: 3)
                rig.advance(to: 8)
                for f in 1...pose.frame { rig.advance(to: 8 + Double(f) / 30) }
                frame = rig.meshFrame()
            }
            #expect(frame.items.map(\.part.rawValue) == pose.items.map(\.part), "\(pose.name): order")
            #expect(frame.items.map(\.attachment) == pose.items.map(\.attachment), "\(pose.name): attachments")
            #expect(frame.items.map { $0.layers.map { [$0.lowerBound, $0.upperBound] } } == pose.items.map(\.layers), "\(pose.name): layers")
            try #require(pose.positions.count == 2 * frame.positions.count, "\(pose.name)")
            var worst = 0.0
            for (k, p) in frame.positions.enumerated() {
                worst = max(worst, hypot(Double(p.x) - Double(pose.positions[2 * k]) / 100, Double(p.y) - Double(pose.positions[2 * k + 1]) / 100))
            }
            #expect(worst < 0.01, "\(pose.name): a vertex \(worst) px from its golden")
        }
    }
}

extension String {
    fileprivate func leftPadded(to length: Int) -> String { String(repeating: "0", count: max(0, length - count)) + self }
}
