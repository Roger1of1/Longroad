import Foundation

/// The IK targets' spaces (FORMAT.md, "IK targets"; the lab's `spaceOrigin`, `toWorld`, `fromWorld` and `captureOf`): where a
/// space's origin is for a pose, a point given in it in the world, and an effector's place in it.
struct ClipTargeting: Sendable {
    let kinematics: ClipKinematics
    /// The scene's seat (lab units), if any.
    let seat: ClipSeat?

    /// A space's origin. `level`: x along the level from `x`, y above the ground at that x (`top` nil) or above `top`.
    enum Origin {
        case level(x: Double, top: Double?)
        case frame(ClipAxes)
    }

    /// A target in its space: the space's origin and the target channels (keyed or captured).
    struct Target {
        let origin: Origin
        let x: Double
        let y: Double
        let roll: Double
    }

    /// An effector's place in a space: the target channels a pin captures.
    struct Capture: Sendable, Equatable {
        var x: Double
        var y: Double
        var roll: Double
    }

    /// The origin of `space` for an instance anchored at `anchorX`; nil for a seat the scene does not have (or a head or
    /// chest space before the joints exist).
    func origin(_ space: ClipSpace, anchorX: Double, pose p: ChannelPose, joints j: LabJoints?) -> Origin? {
        switch space {
        case .ground: return .level(x: anchorX, top: nil)
        case .root: return .level(x: p[.rootX], top: nil)
        case .seat: return seat.map { .level(x: $0.x, top: kinematics.groundY($0.x) + $0.height) }
        case .head: return j.map { .frame(ClipAxes(origin: $0.headBase, angle: $0.headAngle)) }
        case .chest: return j.map { .frame(ClipAxes(origin: $0.spineMid, angle: ClipKinematics.angleUp($0.spineMid, $0.neck))) }
        }
    }

    func world(_ origin: Origin, _ x: Double, _ y: Double) -> Vec2 {
        switch origin {
        case .frame(let axes): return axes.point(x, y)
        case .level(let ox, let top):
            let wx = ox + x
            return Vec2(x: wx, y: (top ?? kinematics.groundY(wx)) + y)
        }
    }

    func local(_ origin: Origin, _ p: Vec2) -> Vec2 {
        switch origin {
        case .frame(let axes): return axes.local(p)
        case .level(let ox, let top): return Vec2(x: p.x - ox, y: p.y - (top ?? kinematics.groundY(p.x)))
        }
    }

    /// The support a foot target stands on: the seat's top is level, the ground has the slope.
    func supportAngle(_ space: ClipSpace) -> Double { space == .seat ? 0 : kinematics.slope }

    /// The effector's current place in its space.
    func capture(_ e: ClipEffector, _ space: ClipSpace, _ origin: Origin, pose p: ChannelPose, joints j: LabJoints?) -> Capture {
        switch e {
        case .hip:
            let hip = Vec2(x: p[.rootX] + p[.hipX], y: kinematics.groundY(p[.rootX]) + p[.rootY] + p[.hipY])
            let q = local(origin, hip)
            return Capture(x: q.x, y: q.y, roll: 0)
        case .foot0, .foot1:
            let c = ClipKinematics.contact(j!.legs[e.side], support: supportAngle(space))
            let q = local(origin, Vec2(x: c.x, y: c.y))
            return Capture(x: q.x, y: q.y, roll: c.roll)
        case .hand0, .hand1:
            let q = local(origin, j!.arms[e.side].wrist)
            return Capture(x: q.x, y: q.y, roll: 0)
        }
    }

    /// Whether a sampled target leaves a channel to capture.
    static func needsCapture(_ e: ClipEffector, _ s: ClipSample.SampledTarget) -> Bool {
        s.x == nil || s.y == nil || (e.hasRoll && s.roll == nil)
    }
}

/// The lab's seeded random source (FORMAT.md, "Random numbers"): mulberry32, uniform in [0, 1).
struct Mulberry32: Sendable, Equatable {
    private var a: UInt32

    init(seed: UInt32) {
        a = seed
    }

    mutating func next() -> Double {
        a = a &+ 0x6D2B_79F5
        var t = (a ^ (a >> 15)) &* (a | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    /// Uniform in [lo, hi).
    mutating func next(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * next() }
}

/// An underdamped spring (frequency in Hz, damping ratio) for follow-through that overshoots and settles: semi-implicit
/// Euler, as the lab's `dampedSpring`.
struct DampedSpring: Sendable, Equatable {
    var x = 0.0
    var v = 0.0

    mutating func step(to target: Double, frequency f: Double, damping z: Double, dt: Double) {
        let w = 2 * Double.pi * f
        v += (-w * w * (x - target) - 2 * z * w * v) * dt
        x += v * dt
    }
}
