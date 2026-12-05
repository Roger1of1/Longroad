import Foundation
import Testing
@testable import FigureRig

/// The grown-up's long coat as cloth (14 November 2026, Roger: "it still looks like a puppet"; the lowering and the rise showed a
/// white slit in the skirt, a pointed tail behind, a hem a point over the ground or under it): the skirt's mesh on the real lowering,
/// seat and rise on every slope, and over the whole range of hip heights, leans and thighs with the feet on the ground.
@Suite("The grown-up's coat")
struct CoatTests {
    static let body = FigureBody.bundled("middle")!
    static let K = body.skeleton
    static let box = body.art.image(FigureSlot.skirt.rawValue)!.box
    static let slopes: [Double] = [-6, 0, 11, 18]
    /// Lab units: a quarter of one over the ground is the longest tail, a few thousandths the rounding.
    static let tolerance = 0.003
    /// A flipped cell's share of the skirt that may remain (PSD px squared): the cloth bunched under the belt, hidden by the hip part.
    static let flipped = 120.0

    /// What the skirt does in one pose.
    struct Look {
        /// How far the lowest vertex of the hem row is over the ground (negative: under it), lab units.
        var hem = Double.infinity
        /// How far behind the hip a vertex of the hem lying on the ground reaches.
        var tail = 0.0
        /// The area of the cells that turned over, below the belt (PSD px squared).
        var turned = 0.0
        /// How far the front's turn is past the back's, degrees.
        var opening = 0.0
        var hipHeight = 0.0
        /// The widest gap (PSD px) between the hip part's lower edge and the skirt hanging from it: how far a point 1 px under the edge, across
        /// the part's width, lies from the skirt's cloth.
        var gap = 0.0
    }

    static let grid: (nx: Int, ny: Int) = SlotPoseTests.grid(.skirt, box)

    static func look(_ j: LabJoints, flex: Double) -> Look {
        let skin = FigureSkin(joints: j, flex: flex, skeleton: K)
        let (nx, ny) = grid
        var rest: [Vec2] = [], placed: [Vec2] = []
        for row in 0...ny {
            for column in 0...nx {
                let local = Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny))
                let point = StripLayout.rest(local, box: box)
                rest.append(point)
                placed.append(skin.deform(point, SlotSkin.skirtBinding(at: point, box: box, K)))
            }
        }
        func ground(_ x: Double) -> Double { j.groundY + j.tangent * (x - j.originX) }
        var out = Look()
        out.hipHeight = j.hip.y - ground(j.hip.x)
        let top = rest[0].y
        for column in 0...nx {   // the hem: the bottom row
            let v = placed[ny * (nx + 1) + column], height = v.y - ground(v.x)
            out.hem = min(out.hem, height)
            if height < 0.05 { out.tail = max(out.tail, j.hip.x - v.x) }
        }
        func area(_ a: Vec2, _ b: Vec2, _ c: Vec2) -> Double { ((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)) / 2 }
        for row in 0..<ny {
            for column in 0..<nx {
                let a = row * (nx + 1) + column, b = a + 1, c = a + nx + 1, d = c + 1
                for (p, q, r) in [(a, b, c), (b, d, c)] where min(rest[p].y, rest[q].y, rest[r].y) <= top - 0.42 {
                    let before = area(rest[p], rest[q], rest[r]), after = area(placed[p], placed[q], placed[r])
                    if after * before < 0 { out.turned += abs(after) * RigSkeleton.unit * RigSkeleton.unit }
                }
            }
        }
        // the gap under the belt: the hip part's lower edge against the skirt's upper cells
        let pelvis = body.art.image(FigureSlot.pelvis.rawValue)!.box
        func distance(_ p: Vec2, _ a: Vec2, _ b: Vec2, _ c: Vec2) -> Double {
            func side(_ u: Vec2, _ v: Vec2) -> Double { (v.x - u.x) * (p.y - u.y) - (v.y - u.y) * (p.x - u.x) }
            let s1 = side(a, b), s2 = side(b, c), s3 = side(c, a)
            if (s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0) { return 0 }
            func edge(_ u: Vec2, _ v: Vec2) -> Double {
                let d = v - u, t = max(0, min(1, (p - u).dot(d) / max(d.dot(d), 1e-18)))
                return (p - (u + d * t)).length
            }
            return min(edge(a, b), edge(b, c), edge(c, a))
        }
        for i in 0...16 {
            let local = Vec2(x: pelvis.width * Double(i) / 16, y: pelvis.height + 1)
            let point = StripLayout.rest(local, box: pelvis)
            let target = skin.deform(point, SlotSkin.waistBinding(at: point, K))
            var nearest = Double.infinity
            for row in 0..<min(ny, 14) {
                for column in 0..<nx {
                    let a = row * (nx + 1) + column, b = a + 1, c = a + nx + 1, d = c + 1
                    nearest = min(nearest, distance(target, placed[a], placed[b], placed[c]), distance(target, placed[b], placed[d], placed[c]))
                }
            }
            out.gap = max(out.gap, nearest * RigSkeleton.unit)
        }
        func turn(_ m: RigAffine) -> Double { atan2(-m.c, m.d) / RigMath.degree }
        out.opening = turn(skin.bone(.skirtFront)) - turn(skin.bone(.skirtBack))
        return out
    }

    /// The lowering, the seat and the rise on a slope, every 0.05 s: the joints and the flex to skin them by.
    static func frames(slope: Double) -> [(joints: LabJoints, flex: Double, seconds: Double)] {
        var out: [(LabJoints, Double, Double)] = []
        var down = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: slope),
                                     time: 0, body: body, entry: .fresh)
        for k in 0...140 {
            down.advance(to: Double(k) * 0.05)
            let player = down.engineNow()
            out.append((player.interpolated().joints, player.parameters.flex, Double(k) * 0.05))
        }
        var up = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: slope),
                                   time: 0, body: body, entry: .settled)
        up.advance(to: 2)
        up.leave()
        for k in 0...140 {
            up.advance(to: 2 + Double(k) * 0.05)
            let player = up.engineNow()
            out.append((player.interpolated().joints, player.parameters.flex, 100 + Double(k) * 0.05))
        }
        return out
    }

    @Test("the lowering, the seat and the rise: the hem on the ground line and never under it, no cell turned over, the front only so far open",
          arguments: slopes)
    func lowering(slope: Double) {
        var lowest = Double.infinity, turned = 0.0, opening = 0.0, tail = 0.0, seated = 0, turnedAt = 0.0, hemAt = 0.0, gap = 0.0, gapAt = 0.0
        for frame in Self.frames(slope: slope) {
            let l = Self.look(frame.joints, flex: frame.flex)
            if l.hem < lowest { lowest = l.hem; hemAt = frame.seconds }
            if l.turned > turned { turned = l.turned; turnedAt = frame.seconds }
            if l.gap > gap { gap = l.gap; gapAt = frame.seconds }
            if l.hipHeight < 2.0 { opening = max(opening, l.opening) }
            if l.hipHeight < 0.5 { tail = max(tail, l.tail); seated += 1 }
        }
        print("COAT lowering \(slope)°: gap \(gap) px, hem \(lowest), turned \(turned) px2, opening \(opening)°, tail \(tail), \(seated) seated frames")
        #expect(gap <= 2, "\(slope): a gap of \(gap) px under the belt at \(gapAt)")
        #expect(seated > 40, "\(slope): the seat was reached")
        #expect(lowest > -Self.tolerance, "\(slope): the hem \(lowest) under the ground at \(hemAt)")
        #expect(turned <= Self.flipped, "\(slope): \(turned) px2 of cloth turned over at \(turnedAt)")
        // the front edge may open the 12 degrees of `skirtFlare` (on top of the 34 the coat is cut with) and, while the thigh passes the limit
        // and the front joins the hanging coat, some 5 more (measured 17.2)
        #expect(opening <= 20, "\(slope): the front opened \(opening) degrees past the back")
        #expect(tail <= 0.25 + Self.tolerance, "\(slope): the tail on the ground behind the hip reaches \(tail)")
    }

    /// A pose (the thighs from straight down forward: a leg behind the body while the hips are down is no pose of the coat's): the hip's height, the trunk's lean (degrees forward) and both thighs' angles from straight down (degrees, + forward), the shins
    /// to the ground (the ankle behind the knee); nil when a leg cannot reach (a knee under the ground, a shin too short).
    static func posed(slope: Double, height: Double, lean: Double, thighs: (Double, Double)) -> LabJoints? {
        var player = FigureActionPlayer(parameters: WalkParameters(slopeDegrees: slope), body: body)
        player.placeStanding()
        var j = player.current.joints
        func down(_ angle: Double) -> Vec2 { Vec2(x: sin(angle * RigMath.degree), y: -cos(angle * RigMath.degree)) }
        let pelvis = (j.spineMid - j.hip).length, chest = (j.neck - j.spineMid).length
        let thigh = (j.legs.near.knee - j.hip).length, shin = (j.legs.near.ankle - j.legs.near.knee).length
        let ground = j.groundY + j.tangent * (j.hip.x - j.originX)
        j.hip = Vec2(x: j.hip.x, y: ground + height)
        let spine = Vec2(x: sin(lean * RigMath.degree), y: cos(lean * RigMath.degree))
        j.spineMid = j.hip + spine * pelvis
        j.neck = j.spineMid + spine * chest
        for (side, angle) in [(0, thighs.0), (1, thighs.1)] {
            let kneeHeight = height - thigh * cos(angle * RigMath.degree), c = kneeHeight / shin
            guard kneeHeight >= -0.02, abs(c) <= 1 else { return nil }
            j.legs[side].knee = j.hip + down(angle) * thigh
            j.legs[side].ankle = j.legs[side].knee + down(-acos(c) / RigMath.degree) * shin
        }
        return j
    }

    @Test("every hip height, lean and thigh with the feet on the ground: the hem on the ground line and never under it, no cell turned over, a short tail",
          arguments: [0.0, 18.0])
    func sweep(slope: Double) {
        let flex = WalkParameters().flex
        var count = 0, lowest = Double.infinity, turned = 0.0, tail = 0.0, gap = 0.0
        var worst = "", worstTurn = "", worstGap = ""
        var height = 0.25
        while height <= 2.9 {
            for lean in [-10.0, 15.0, 30.0] {
                for a in stride(from: 0.0, through: 120.0, by: 15.0) {
                    for b in stride(from: 0.0, through: 120.0, by: 15.0) {
                        guard let j = Self.posed(slope: slope, height: height, lean: lean, thighs: (a, b)) else { continue }
                        let l = Self.look(j, flex: flex)
                        count += 1
                        if l.hem < lowest { lowest = l.hem; worst = "\(height), lean \(lean), thighs \(a) / \(b)" }
                        if l.gap > gap { gap = l.gap; worstGap = "\(height), lean \(lean), thighs \(a) / \(b)" }
                        if l.turned > turned { turned = l.turned; worstTurn = "\(height), lean \(lean), thighs \(a) / \(b)" }
                        if height < 0.5 { tail = max(tail, l.tail) }
                    }
                }
            }
            height += 0.2
        }
        print("COAT sweep \(slope)°: \(count) poses, gap \(gap) px at \(worstGap), hem \(lowest), turned \(turned) px2 at \(worstTurn), tail \(tail)")
        #expect(gap <= 2, "\(slope): a gap of \(gap) px under the belt at hips \(worstGap)")
        #expect(count > 600, "\(slope): \(count) poses")
        #expect(lowest > -Self.tolerance, "\(slope): the hem \(lowest) under the ground at hips \(worst)")
        #expect(turned <= Self.flipped, "\(slope): \(turned) px2 of cloth turned over at hips \(worstTurn)")
        #expect(tail <= 0.25 + Self.tolerance, "\(slope): the tail on the ground behind the hip reaches \(tail)")
    }

    /// The elbow of an arm whose hand is below the shoulder stays below it, both arms, on every slope, in the lowering and the rise (the
    /// grown-up's far arm stood up behind the neck at 6.2 s on the uphill: its hand followed the far knee up past the shoulder).
    @Test("a hand below the shoulder keeps its elbow below it, both arms, the lowering and the rise, on every slope", arguments: ["reference", "middle"], slopes)
    func elbows(id: String, slope: Double) {
        let bodyUnderTest = id == "reference" ? FigureBody.reference : Self.body
        for rising in [false, true] {
            var stage = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: slope),
                                          time: 0, body: bodyUnderTest, entry: rising ? .settled : .fresh)
            if rising { stage.advance(to: 2); stage.leave() }
            for k in 0...120 {
                let seconds = (rising ? 2 : 0) + Double(k) * 0.05
                stage.advance(to: seconds)
                for (i, a) in stage.engineNow().joints().arms.enumerated() where a.wrist.y > a.shoulder.y {   // y down: the wrist below
                    #expect(a.elbow.y - a.shoulder.y > -5, "\(id) \(slope) arm \(i) at \(seconds) s: the elbow \(a.shoulder.y - a.elbow.y) px above the shoulder")
                }
            }
        }
    }

    /// Whether a point is inside the cloth of the skirt in the pose `j` (the skirt's grid cells placed by the skin).
    static func cloth(_ j: LabJoints, flex: Double) -> (Vec2) -> Bool {
        let skin = FigureSkin(joints: j, flex: flex, skeleton: K)
        let (nx, ny) = grid
        var placed: [Vec2] = []
        for row in 0...ny {
            for column in 0...nx {
                let local = Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny))
                let point = StripLayout.rest(local, box: box)
                placed.append(skin.deform(point, SlotSkin.skirtBinding(at: point, box: box, K)))
            }
        }
        var triangles: [(Vec2, Vec2, Vec2)] = []
        for row in 0..<ny {
            for column in 0..<nx {
                let a = row * (nx + 1) + column, b = a + 1, c = a + nx + 1, d = c + 1
                triangles.append((placed[a], placed[b], placed[c]))
                triangles.append((placed[b], placed[d], placed[c]))
            }
        }
        return { p in
            triangles.contains { t in
                func side(_ u: Vec2, _ v: Vec2) -> Double { (v.x - u.x) * (p.y - u.y) - (v.y - u.y) * (p.x - u.x) }
                let s1 = side(t.0, t.1), s2 = side(t.1, t.2), s3 = side(t.2, t.0)
                return (s1 >= 0 && s2 >= 0 && s3 >= 0) || (s1 <= 0 && s2 <= 0 && s3 <= 0)
            }
        }
    }

    @Test("seated, the squeezed coat is drawn over the hip part and its cloth runs down from the hip part's rear corner: nothing of the trousers shows through or under the coat",
          arguments: slopes)
    func seatedCoatCovers(slope: Double) {
        let pelvis = Self.body.art.image(FigureSlot.pelvis.rawValue)!.box
        var seated = 0, standing = 0, overOnSeat = 0, overStanding = 0, uncovered = 0.0, uncoveredAt = ""
        var stage = FigureActionStage(program: .posture(PostureManifestTests.groundRest, triggers: nil), parameters: WalkParameters(slopeDegrees: slope),
                                      time: 0, body: Self.body, entry: .fresh)
        for k in 0...140 {
            stage.advance(to: Double(k) * 0.05)
            let player = stage.engineNow()
            let j = player.interpolated().joints, flex = player.parameters.flex
            func ground(_ x: Double) -> Double { j.groundY + j.tangent * (x - j.originX) }
            let height = j.hip.y - ground(j.hip.x)
            let order = player.slotPose().slots.map(\.slot)
            let over = (order.firstIndex(of: .skirt) ?? 0) > (order.firstIndex(of: .pelvis) ?? 0)
            if height > 1.6 { standing += 1; if over { overStanding += 1 } }
            guard height < 0.4 else { continue }
            seated += 1
            if over { overOnSeat += 1 }
            // from the hip part's rear lower corner (a few px in) straight down to the ground (a hand's breadth short of both ends): cloth
            let skin = FigureSkin(joints: j, flex: flex, skeleton: Self.K), inside = Self.cloth(j, flex: flex)
            let point = StripLayout.rest(Vec2(x: 5, y: pelvis.height - 8), box: pelvis)
            let corner = skin.deform(point, SlotSkin.waistBinding(at: point, Self.K))
            var y = corner.y - 20 / RigSkeleton.unit
            while y > ground(corner.x) + 20 / RigSkeleton.unit {
                if !inside(Vec2(x: corner.x, y: y)) {
                    uncovered += 1
                    uncoveredAt = "\(Double(k) * 0.05) s at \((corner.y - y) * RigSkeleton.unit) px under the corner"
                    break
                }
                y -= 4 / RigSkeleton.unit
            }
        }
        #expect(seated > 40 && standing > 10, "\(slope): \(seated) seated and \(standing) standing frames")
        #expect(overOnSeat == seated, "\(slope): the coat is drawn over the hip part in \(overOnSeat) of \(seated) seated frames")
        #expect(overStanding == 0, "\(slope): the coat is drawn under the hip part standing, \(overStanding) frames over")
        #expect(uncovered == 0, "\(slope): \(uncovered) seated frames with trousers behind the rear corner, last \(uncoveredAt)")
    }

    /// The coat's front and back trade thighs over most of a stride since 26 November 2026 (`FigureSkin.skirtCross`, 0.8 of the
    /// thigh: it was 0.08 lab units, a trade within one 240 Hz step that made the coat shake; `BodyMotionTests`). The look of a full
    /// stride stays as it was: at the widest stride the front is the leading thigh's map and the back the trailing one's.
    @Test("a full stride opens the coat as wide as the thighs: at the widest stride of the walk and the run its front and back are the leading and trailing thighs' maps",
          arguments: slopes)
    func strideOpensFully(slope: Double) {
        for gait in [Self.body.gait, WalkGait.run] {
            var parameters = WalkParameters(slopeDegrees: slope)
            parameters.gait = gait
            var rig = FigureRig(parameters: parameters, body: Self.body)
            rig.advance(to: 4)
            func separation(_ j: LabJoints) -> Double {
                let up = (j.spineMid - j.hip).normalized
                return (j.legs.near.knee - j.legs.far.knee).dot(Vec2(x: up.y, y: -up.x))
            }
            var widest = rig.skeleton()
            for step in 1...Int(parameters.cycleDuration * FigureRig.stepRate) {
                rig.advance(to: 4 + Double(step) / FigureRig.stepRate)
                if abs(separation(rig.skeleton())) > abs(separation(widest)) { widest = rig.skeleton() }
            }
            let skin = FigureSkin(joints: widest, flex: parameters.flex, skeleton: Self.K)
            let lead = separation(widest) > 0 ? 0 : 1
            func turn(_ m: RigAffine) -> Double { atan2(-m.c, m.d) / RigMath.degree }
            let front = turn(skin.bone(.skirtFront)), back = turn(skin.bone(.skirtBack))
            let leading = turn(skin.bone(.thigh(lead))), trailing = turn(skin.bone(.thigh(1 - lead)))
            let name = "\(gait == .run ? "run" : "walk") \(slope)°"
            print("COAT stride \(name): knees \(abs(separation(widest))) apart, front \(front)° (thigh \(leading)°), back \(back)° (thigh \(trailing)°)")
            #expect(abs(front - leading) < 1e-6, "\(name): the coat's front \(front)°, the leading thigh \(leading)°")
            #expect(abs(back - trailing) < 1e-6, "\(name): the coat's back \(back)°, the trailing thigh \(trailing)°")
        }
    }
}
