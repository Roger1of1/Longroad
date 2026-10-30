import Foundation
@testable import FigureRig

/// Measures how well a frame's strips reproduce the lab's deformation (`FigureSkin.deform`), part by part, in PSD px.
struct StripMeasure {
    /// The largest distance, over the part's painted cells, between where the cell's own tile puts the cell's centre and
    /// where the lab's deformation puts it.
    var fitError = 0.0
    /// The widest sliver left uncovered between two neighbouring tiles, along or across the bone, with each tile's source
    /// reaching the layout's overlap past its sides; 0 or less when every seam is covered.
    var gap = -Double.infinity
    /// Strips in the part.
    var strips = 0
    /// Tiles in a fold of the deformation (their map mirrors the paint or keeps under a tenth of its area); their seams are
    /// not checked.
    var folded = 0

    mutating func merge(_ other: StripMeasure) {
        fitError = max(fitError, other.fitError)
        gap = max(gap, other.gap)
        strips = max(strips, other.strips)
        folded = max(folded, other.folded)
    }

    /// Each bending part's measure for the rig's current frame. `cellStep` measures the fit on every n-th painted cell.
    static func measure(_ rig: FigureRig, layout: StripLayout, cellStep: Int = 1) -> [FigurePart: StripMeasure] {
        let skin = FigureSkin(joints: rig.skeleton(), flex: rig.parameters.flex)
        var result: [FigurePart: StripMeasure] = [:]
        for part in layout.parts where part.bends {
            let placed = layout.strips(for: part, skin).strips
            result[part.part!] = measure(part, placed, layout.leaves(for: part, skin), skin, cellStep: cellStep)
        }
        return result
    }

    static func measure(_ part: StripLayout.Part, _ placed: [StripPose], _ leaves: [StripLayout.Leaf], _ skin: FigureSkin,
                        cellStep: Int = 1) -> StripMeasure {
        var m = StripMeasure()
        m.strips = placed.count
        let isFolded = placed.map { $0.transform.a * $0.transform.d - $0.transform.b * $0.transform.c < StripLayout.foldArea }
        m.folded = isFolded.filter { $0 }.count
        let toFigure = skin.joints.toFigure
        let rows = part.axis == .rows
        let alongUnit = rows ? Vec2(x: 0, y: 1) : Vec2(x: 1, y: 0)
        let acrossUnit = rows ? Vec2(x: 1, y: 0) : Vec2(x: 0, y: 1)
        func span(_ r: RigRect, _ unit: Vec2) -> ClosedRange<Double> { unit.x != 0 ? r.x...(r.x + r.width) : r.y...(r.y + r.height) }
        func linear(_ a: RigAffine, _ v: Vec2) -> Vec2 { Vec2(x: a.a * v.x + a.c * v.y, y: a.b * v.x + a.d * v.y) }

        // Which tile holds each lattice cell.
        var owner = [Int](repeating: -1, count: part.along * part.across)
        for (n, leaf) in leaves.enumerated() {
            for i in leaf.i..<(leaf.i + leaf.size) where i < part.along {
                for j in leaf.j..<(leaf.j + leaf.size) where j < part.across { owner[i * part.across + j] = n }
            }
        }
        func lattice(_ q: Vec2) -> (i: Int, j: Int) {
            let d = q - part.origin
            let along = rows ? d.y : d.x, across = rows ? d.x : d.y
            return (Int((along / StripLayout.unit).rounded(.down)), Int((across / StripLayout.unit).rounded(.down)))
        }

        // Fit: painted cells' centres under their own tile.
        let mask = FigureRigArt.paint(part.part!), cell = FigureRigArt.paintCell
        var counter = 0
        for row in 0..<mask.rows {
            for column in 0..<mask.columns where mask.isPainted(column: column, row: row) {
                counter += 1
                guard counter % cellStep == 0 else { continue }
                let q = Vec2(x: min((Double(column) + 0.5) * cell, part.box.width), y: min((Double(row) + 0.5) * cell, part.box.height))
                let (i, j) = lattice(q)
                guard i >= 0, i < part.along, j >= 0, j < part.across, owner[i * part.across + j] >= 0 else { continue }
                let rest = StripLayout.rest(q, box: part.box)
                let truth = toFigure.apply(skin.deform(rest, FigureSkin.binding(part.part!, at: rest)))
                m.fitError = max(m.fitError, (placed[owner[i * part.across + j]].transform.apply(q) - truth).length)
            }
        }

        // Seams: for each tile, the tiles just past its end edge and its high side, checked at points on each shared lattice
        // unit where there is paint.
        func seam(_ a: Int, _ b: Int, _ from: Vec2, _ to: Vec2, normal: Vec2) {
            guard !isFolded[a], !isFolded[b] else { return }
            let sa = placed[a].source, sb = placed[b].source
            let reach = from.dot(normal)
            // Only where both sources reach the shared line (a source is cut at the image's edge).
            guard span(sa, normal).upperBound >= reach - 1e-9, span(sb, normal).lowerBound <= reach + 1e-9 else { return }
            let forward = linear(placed[b].transform, normal).normalized
            for t in [0.0, 0.5, 1.0] {
                let p = RigMath.lerp(from, to, t)
                guard mask.isPainted(column: Int(p.x / cell), row: Int(p.y / cell))
                    || mask.isPainted(column: Int((p.x - 1) / cell), row: Int((p.y - 1) / cell)) else { continue }
                let coveredTo = placed[a].transform.apply(p + normal * (span(sa, normal).upperBound - reach))
                let coveredFrom = placed[b].transform.apply(p - normal * (reach - span(sb, normal).lowerBound))
                m.gap = max(m.gap, (coveredFrom - coveredTo).dot(forward))
            }
        }
        for (n, leaf) in leaves.enumerated() {
            let end = leaf.i + leaf.size, side = leaf.j + leaf.size
            for j in leaf.j..<side where end < part.along && j < part.across {
                let next = owner[end * part.across + j]
                if next >= 0 { seam(n, next, part.point(end, j), part.point(end, j + 1), normal: alongUnit) }
            }
            for i in leaf.i..<end where side < part.across && i < part.along {
                let next = owner[i * part.across + side]
                if next >= 0 { seam(n, next, part.point(i, side), part.point(i + 1, side), normal: acrossUnit) }
            }
        }
        return m
    }

    /// The walks the strip checks run: the normal walk (set C) on 0° and 5°, the young body going hard on the level and the
    /// old body recovering on the steep slope (the lab's motion-check cases), the round-3 arm swing, and sets A and B.
    static let walks: [WalkParameters] = [
        WalkParameters(slopeDegrees: 5), WalkParameters(slopeDegrees: 0),
        WalkParameters(labBody: 0, labSpirit: 0, slopeDegrees: 0), WalkParameters(labBody: 4, labSpirit: 3, slopeDegrees: 18),
        WalkParameters(arms: .round3, slopeDegrees: 5),
        WalkParameters(gait: .a, slopeDegrees: 5), WalkParameters(gait: .b, slopeDegrees: 5),
    ]

    /// The worst measure per part over one settled cycle of every walk, sampled at `samples` phases; and the strips per pose
    /// (mean and largest).
    static func worst(tolerance: Double = StripLayout.defaultTolerance, samples: Int, cellStep: Int = 1)
        -> (parts: [FigurePart: StripMeasure], meanStrips: Double, maxStrips: Int) {
        let layout = StripLayout(tolerance: tolerance)
        var worst: [FigurePart: StripMeasure] = [:]
        var total = 0, poses = 0, most = 0
        for walk in walks {
            var rig = FigureRig(parameters: walk, stripTolerance: tolerance)
            for i in 0..<samples {
                rig.advance(to: (Double(FigureRig.warmUpCycles) + Double(i) / Double(samples)) * walk.cycleDuration)
                let count = rig.pose().parts.reduce(0) { $0 + $1.strips.count }
                total += count
                poses += 1
                most = max(most, count)
                for (part, m) in measure(rig, layout: layout, cellStep: cellStep) { worst[part, default: StripMeasure()].merge(m) }
            }
        }
        return (worst, Double(total) / Double(poses), most)
    }
}
