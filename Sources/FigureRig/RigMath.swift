import Foundation

/// A point or vector. In the rig it is in lab space (the parts lab's units: 1 = 240 PSD px, y up) unless a comment says PSD
/// pixels.
struct Vec2: Sendable, Equatable {
    var x: Double
    var y: Double

    static let zero = Vec2(x: 0, y: 0)

    static func + (p: Vec2, q: Vec2) -> Vec2 { Vec2(x: p.x + q.x, y: p.y + q.y) }
    static func - (p: Vec2, q: Vec2) -> Vec2 { Vec2(x: p.x - q.x, y: p.y - q.y) }
    static func * (p: Vec2, k: Double) -> Vec2 { Vec2(x: p.x * k, y: p.y * k) }

    func dot(_ q: Vec2) -> Double { x * q.x + y * q.y }
    /// z of the cross product: positive when `q` lies counterclockwise of `self` (y up).
    func cross(_ q: Vec2) -> Double { x * q.y - y * q.x }
    var length: Double { hypot(x, y) }
    /// The unit vector; the zero vector stays zero (the lab's `norm`).
    var normalized: Vec2 {
        let l = length
        return self * (1 / (l != 0 ? l : 1e-9))
    }
}

/// The parts lab's helpers (`lab/rig.js`, "Helpers"), with the same formulas so the port follows it to rounding.
enum RigMath {
    static let degree = Double.pi / 180

    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
    static func lerp(_ a: Vec2, _ b: Vec2, _ t: Double) -> Vec2 { Vec2(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t)) }
    static func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, x)) }
    /// Smoothstep on [0, 1].
    static func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }
    /// 0 below `a`, 1 above `b`, smoothstep between.
    static func ramp(_ x: Double, _ a: Double, _ b: Double) -> Double { smooth(clamp((x - a) / (b - a), 0, 1)) }
    /// Quintic ease (round 4): zero velocity and acceleration at both ends.
    static func smoother(_ x: Double) -> Double {
        let x = clamp(x, 0, 1)
        return x * x * x * (x * (6 * x - 15) + 10)
    }
    /// Foot lift: zero height and velocity at both ends.
    static func bump(_ u: Double) -> Double { 16 * u * u * (1 - u) * (1 - u) }

    /// A vector of `length` leaning `degrees` forward from straight up.
    static func up(_ degrees: Double, _ length: Double) -> Vec2 {
        Vec2(x: length * sin(degrees * degree), y: length * cos(degrees * degree))
    }
    /// A vector of `length` swung `degrees` forward from straight down.
    static func down(_ degrees: Double, _ length: Double) -> Vec2 {
        Vec2(x: length * sin(degrees * degree), y: -length * cos(degrees * degree))
    }
    /// `v` turned counterclockwise by `degrees` (y up).
    static func rotate(_ v: Vec2, _ degrees: Double) -> Vec2 {
        let c = cos(degrees * degree), s = sin(degrees * degree)
        return Vec2(x: v.x * c - v.y * s, y: v.x * s + v.y * c)
    }
    /// The point at `degrees` (counterclockwise from +x) and distance `length` from `origin` (the lab's `dirPt`).
    static func direction(_ origin: Vec2, _ degrees: Double, _ length: Double) -> Vec2 {
        origin + Vec2(x: cos(degrees * degree) * length, y: sin(degrees * degree) * length)
    }

    /// Cubic Hermite between `x0` and `x1` with end slopes `m0` and `m1`, at `u` in [0, 1].
    static func hermite(_ x0: Double, _ x1: Double, _ m0: Double, _ m1: Double, _ u: Double) -> Double {
        let u2 = u * u, u3 = u2 * u
        let h00 = 2 * u3 - 3 * u2 + 1, h10 = u3 - 2 * u2 + u, h01 = -2 * u3 + 3 * u2, h11 = u3 - u2
        return h00 * x0 + h10 * m0 + h01 * x1 + h11 * m1
    }
    static func hermite(_ a: Vec2, _ b: Vec2, _ ma: Vec2, _ mb: Vec2, _ u: Double) -> Vec2 {
        Vec2(x: hermite(a.x, b.x, ma.x, mb.x, u), y: hermite(a.y, b.y, ma.y, mb.y, u))
    }

    /// Two-bone IK (bones `a` then `b`) from `root` towards `target`; `bend` (±1) picks the side of the middle joint. Round 4:
    /// past `soft` of the full reach the reach eases off, so knees and elbows never snap straight; `end` may fall short of
    /// `target` by a little (the "foot miss").
    static func twoBoneIK(root: Vec2, target: Vec2, _ a: Double, _ b: Double, bend: Double, soft: Double = 0.965) -> (mid: Vec2, end: Vec2) {
        var d = target - root
        var dist = d.length
        let reach = a + b
        if dist > soft * reach {
            let eased = reach * (soft + (1 - soft) * (1 - exp(-(dist / reach - soft) / (1 - soft))))
            d = d * (eased / dist)
            dist = eased
        }
        if dist < 1e-4 { dist = 1e-4 }
        let cosA = clamp((a * a + dist * dist - b * b) / (2 * a * dist), -1, 1)
        let angle = atan2(d.y, d.x) + bend * acos(cosA)
        return (Vec2(x: root.x + a * cos(angle), y: root.y + a * sin(angle)), root + d)
    }
}

/// The lab's critically damped spring, solved exactly for any step, so it is stable at any rate.
struct Spring: Sendable, Equatable {
    var x = 0.0
    var v = 0.0
    /// The last target `track` followed, if any.
    var target: Double?

    /// Moves towards `target` with the given half-life (s) over `dt` (s) and returns the new value.
    mutating func step(to target: Double, halfLife: Double, dt: Double) -> Double {
        let y = (4 * 0.69314718) / (halfLife + 1e-5) / 2
        let j0 = x - target, j1 = v + j0 * y, e = exp(-y * dt)
        x = e * (j0 + j1 * dt) + target
        v = e * (v - j1 * y * dt)
        return x
    }

    /// The same spring following a moving target (the lab's `springTrack`): the target's velocity is fed forward, so a steady
    /// motion is followed without lag and only changes of velocity are smoothed.
    mutating func track(_ target: Double, halfLife: Double, dt: Double) -> Double {
        let y = (4 * 0.69314718) / (halfLife + 1e-5) / 2
        let gv = dt > 0 && self.target != nil ? (target - self.target!) / dt : 0
        let e0 = x - (self.target ?? target), j1 = (v - gv) + e0 * y, e = exp(-y * dt)
        x = target + e * (e0 + j1 * dt)
        v = gv + e * ((v - gv) - j1 * y * dt)
        self.target = target
        return x
    }
}

/// A near-side and a far-side value: index 0 is near (towards the viewer), 1 is far, as in the lab.
struct Sides<Value: Sendable & Equatable>: Sendable, Equatable {
    var near: Value
    var far: Value

    init(_ near: Value, _ far: Value) {
        self.near = near
        self.far = far
    }

    subscript(side: Int) -> Value {
        get { side == 0 ? near : far }
        set { if side == 0 { near = newValue } else { far = newValue } }
    }

    func map<T: Sendable & Equatable>(_ transform: (Value) -> T) -> Sides<T> { Sides<T>(transform(near), transform(far)) }
}

extension RigAffine {
    /// The map that applies `self`, then `next` (`CGAffineTransform.concatenating`).
    func then(_ next: RigAffine) -> RigAffine {
        RigAffine(
            a: next.a * a + next.c * b, b: next.b * a + next.d * b,
            c: next.a * c + next.c * d, d: next.b * c + next.d * d,
            tx: next.a * tx + next.c * ty + next.tx, ty: next.b * tx + next.d * ty + next.ty
        )
    }

    func apply(_ p: Vec2) -> Vec2 { Vec2(x: a * p.x + c * p.y + tx, y: b * p.x + d * p.y + ty) }

    /// The map `k` of the way from `self` to `other`: each point lands that share of the way between where the two maps put it
    /// (the lab's `mix` of two bones, 0 `self`, 1 `other`).
    func mixed(_ other: RigAffine, _ k: Double) -> RigAffine {
        RigAffine(a: a + (other.a - a) * k, b: b + (other.b - b) * k, c: c + (other.c - c) * k, d: d + (other.d - d) * k,
                  tx: tx + (other.tx - tx) * k, ty: ty + (other.ty - ty) * k)
    }

    /// The lab's bone map (`boneT`): the rest bone `restStart → restEnd` onto the posed bone `start → end`, rotating about the
    /// start and, with `stretch`, scaling along the bone so its length follows.
    static func bone(restStart r0: Vec2, restEnd r1: Vec2, start p0: Vec2, end p1: Vec2, stretch: Bool) -> RigAffine {
        let d0 = r1 - r0, d1 = p1 - p0
        let a0 = atan2(d0.y, d0.x), a1 = atan2(d1.y, d1.x)
        let restLength = d0.length
        let k = stretch ? d1.length / (restLength != 0 ? restLength : 1e-9) : 1
        let c0 = cos(-a0), s0 = sin(-a0), c1 = cos(a1), s1 = sin(a1)
        let a = k * c1 * c0 - s1 * s0, c = -k * c1 * s0 - s1 * c0
        let b = k * s1 * c0 + c1 * s0, d = -k * s1 * s0 + c1 * c0
        return RigAffine(a: a, b: b, c: c, d: d, tx: p0.x - a * r0.x - c * r0.y, ty: p0.y - b * r0.x - d * r0.y)
    }
}
