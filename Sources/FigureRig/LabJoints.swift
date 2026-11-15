import Foundation

/// The skeleton for one step, in lab space (the lab's `J`): what the solver produces and the parts follow.
struct LabJoints: Sendable, Equatable {
    struct Leg: Sendable, Equatable {
        var knee: Vec2
        var ankle: Vec2
        /// The foot's pitch and the toe's bend relative to it, degrees.
        var pitch: Double
        var toe: Double
        /// How far the soft IK left the ankle short of its target (lab units).
        var miss: Double
    }

    struct Arm: Sendable, Equatable {
        var shoulder: Vec2
        var elbow: Vec2
        var wrist: Vec2
        var hand: Vec2
        /// Round 5: how far the swinging arm bows back (lab units, before `flex`).
        var bow: Double
    }

    var hip: Vec2
    var spineMid: Vec2
    var neck: Vec2
    var headBase: Vec2
    var head: Vec2
    /// The head's lean, degrees.
    var headAngle: Double
    var legs: Sides<Leg>
    var arms: Sides<Arm>
    /// The scarf tail's centre line: knot, two joints, tip; and each segment's angle (radians).
    var tail: [Vec2]
    var tailAngles: [Double]
    /// The ground's height under `originX` (lab y): figure space's origin is (originX, groundY).
    var groundY: Double
    /// The gait phase in [0, 1): 0 when the near heel strikes.
    var phase: Double
    /// Figure space's origin along x (lab units): the walk's hip (`hip.x`); the action player's root, the figure's ground point.
    var originX: Double
    /// The ground's slope (the tangent of its angle, rising forward) where the skeleton stands: the ground is `groundY + tangent × (x − originX)`.
    /// Set by the walk and the action player; a skeleton that does not know it (the rest pose) has 0.
    var tangent: Double = 0
    /// How far a held prop has gone from the near hand to where it is laid (0 held, 1 laid down: the older man seated;
    /// `RigSkeleton.propShares`), and while it is above 0 where it is (its tip's x, its lift above the ground there and its lean:
    /// `RigSkeleton.carryPlan`).
    var caneDown: Double = 0
    var caneAt: RigSkeleton.PlantPlan?

    /// Lab space to figure space: PSD px, origin at the ground under `originX` (the walk: under the hip), x forward, y down.
    var toFigure: RigAffine {
        RigAffine(a: RigSkeleton.unit, b: 0, c: 0, d: -RigSkeleton.unit, tx: -originX * RigSkeleton.unit, ty: groundY * RigSkeleton.unit)
    }

    /// The same skeleton moved so that figure space's origin is lab space's: the origin at (0, 0) and `originX` 0. Two
    /// skeletons from different simulations (the walk's world and the action player's) can then be blended joint by joint.
    var aboutOrigin: LabJoints {
        let shift = Vec2(x: -originX, y: -groundY)
        func move(_ p: Vec2) -> Vec2 { p + shift }
        var j = self
        j.hip = move(hip)
        j.spineMid = move(spineMid)
        j.neck = move(neck)
        j.headBase = move(headBase)
        j.head = move(head)
        j.legs = legs.map { Leg(knee: move($0.knee), ankle: move($0.ankle), pitch: $0.pitch, toe: $0.toe, miss: $0.miss) }
        j.arms = arms.map { Arm(shoulder: move($0.shoulder), elbow: move($0.elbow), wrist: move($0.wrist), hand: move($0.hand), bow: $0.bow) }
        j.tail = tail.map(move)
        j.groundY = 0
        j.originX = 0
        return j
    }

    /// The joints between two steps, `t` of the way from `a` to `b`.
    static func interpolate(_ a: LabJoints, _ b: LabJoints, _ t: Double) -> LabJoints {
        func mix(_ p: Vec2, _ q: Vec2) -> Vec2 { RigMath.lerp(p, q, t) }
        func mix(_ p: Double, _ q: Double) -> Double { RigMath.lerp(p, q, t) }
        let legs = Sides(0, 1).map { side -> Leg in
            let p = a.legs[side], q = b.legs[side]
            return Leg(knee: mix(p.knee, q.knee), ankle: mix(p.ankle, q.ankle), pitch: mix(p.pitch, q.pitch),
                       toe: mix(p.toe, q.toe), miss: mix(p.miss, q.miss))
        }
        let arms = Sides(0, 1).map { side -> Arm in
            let p = a.arms[side], q = b.arms[side]
            return Arm(shoulder: mix(p.shoulder, q.shoulder), elbow: mix(p.elbow, q.elbow), wrist: mix(p.wrist, q.wrist),
                       hand: mix(p.hand, q.hand), bow: mix(p.bow, q.bow))
        }
        // A prop starting to travel or coming to rest between the steps: where it is on the step that has it.
        var caneAt = b.caneAt ?? a.caneAt
        if let p = a.caneAt, let q = b.caneAt { caneAt = RigSkeleton.PlantPlan(x: mix(p.x, q.x), lift: mix(p.lift, q.lift), tilt: mix(p.tilt, q.tilt)) }
        // The phase wraps from just under 1 to just over 0 within a step.
        let nextPhase = b.phase < a.phase - 0.5 ? b.phase + 1 : b.phase
        var phase = mix(a.phase, nextPhase)
        if phase >= 1 { phase -= 1 }
        return LabJoints(
            hip: mix(a.hip, b.hip), spineMid: mix(a.spineMid, b.spineMid), neck: mix(a.neck, b.neck),
            headBase: mix(a.headBase, b.headBase), head: mix(a.head, b.head), headAngle: mix(a.headAngle, b.headAngle),
            legs: legs, arms: arms,
            tail: zip(a.tail, b.tail).map { mix($0, $1) }, tailAngles: zip(a.tailAngles, b.tailAngles).map { mix($0, $1) },
            groundY: mix(a.groundY, b.groundY), phase: phase, originX: mix(a.originX, b.originX), tangent: mix(a.tangent, b.tangent), caneDown: mix(a.caneDown, b.caneDown),
            caneAt: caneAt
        )
    }
}

/// The skeleton's joints in figure space (PSD px; origin at the ground under the hip, x forward, y down), for overlays and
/// props. Index 0 of each pair is the near side (towards the viewer), 1 the far side.
public struct FigureJoints: Sendable, Equatable {
    public struct Point: Sendable, Equatable {
        public var x: Double
        public var y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }
    }

    public struct Leg: Sendable, Equatable {
        public var knee: Point
        public var ankle: Point
    }

    public struct Arm: Sendable, Equatable {
        public var shoulder: Point
        public var elbow: Point
        public var wrist: Point
        public var hand: Point
    }

    public var hip: Point
    public var spineMid: Point
    public var neck: Point
    public var headBase: Point
    public var head: Point
    public var legs: [Leg]
    public var arms: [Arm]
    /// The scarf tail's centre line: knot, two joints, tip.
    public var scarf: [Point]
    /// The gait phase in [0, 1): 0 when the near heel strikes.
    public var phase: Double

    init(_ joints: LabJoints) {
        let map = joints.toFigure
        func point(_ p: Vec2) -> Point {
            let q = map.apply(p)
            return Point(x: q.x, y: q.y)
        }
        hip = point(joints.hip)
        spineMid = point(joints.spineMid)
        neck = point(joints.neck)
        headBase = point(joints.headBase)
        head = point(joints.head)
        legs = [joints.legs.near, joints.legs.far].map { Leg(knee: point($0.knee), ankle: point($0.ankle)) }
        arms = [joints.arms.near, joints.arms.far].map {
            Arm(shoulder: point($0.shoulder), elbow: point($0.elbow), wrist: point($0.wrist), hand: point($0.hand))
        }
        scarf = joints.tail.map(point)
        phase = joints.phase
    }
}
