import Foundation

/// The lab's seeded random source (FORMAT.md, "Random numbers"): mulberry32, uniform in [0, 1). The same seed gives the same
/// numbers as the lab's `mulberry32`.
struct Mulberry32: Sendable, Equatable {
    var state: UInt32

    init(seed: UInt32) { state = seed }

    mutating func next() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = (state ^ (state >> 15)) &* (state | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    /// Uniform in [a, b).
    mutating func uniform(_ range: (Double, Double)) -> Double { range.0 + (range.1 - range.0) * next() }
}

/// An underdamped spring (frequency `f` Hz, damping ratio `z`) for follow-through that overshoots and settles (the lab's
/// `dampedSpring`): `v += (−ω²(x − target) − 2ζωv) dt; x += v dt`.
struct DampedSpring: Sendable, Equatable {
    var x = 0.0
    var v = 0.0

    mutating func step(to target: Double, frequency f: Double, damping z: Double, dt: Double) {
        let w = 2 * Double.pi * f
        v += (-w * w * (x - target) - 2 * z * w * v) * dt
        x += v * dt
    }
}

/// The player's automatic motion: breathing, blinks, follow-through, the hair and the final pose's scarf.
struct Automatic: Sendable {
    static let eyesHalf = "eyesHalf"
    static let eyesClosed = "eyesClosed"

    var blinkRandom: Mulberry32
    var breathRandom: Mulberry32
    var breathPhase = 0.0
    var breathPeriod: Double
    /// The next blink's start; the current blink's start (−1 between blinks), length and whether a second follows.
    var blinkNext: Double
    var blinkStart = -1.0
    var blinkDuration = 0.0
    var blinkDouble = false
    var farm = Sides(DampedSpring(), DampedSpring())
    var hand = Sides(DampedSpring(), DampedSpring())
    var bow = Sides(DampedSpring(), DampedSpring())
    var head = DampedSpring()
    var hair = DampedSpring()
    var previous: Reading?
    var scarf = ScarfModel.State()

    /// What the follow-through reads from the final pose, step to step.
    struct Reading: Sendable {
        var upperArm: Sides<Double>
        var forearm: Sides<Double>
        var chest: Double
        var head: Double
        var neckY: Double
        var headY: Double
        var neckVelocity: Double?
        var headVelocity: Double?
    }

    /// The draws the lab makes when the player is created: the first breath's length, then the first blink's time.
    init(seed: UInt32) {
        blinkRandom = Mulberry32(seed: seed)
        breathRandom = Mulberry32(seed: seed ^ 0x9E37_79B9)
        breathPeriod = 0
        blinkNext = 0
        breathPeriod = nextBreathPeriod()
        blinkNext = blinkRandom.uniform(PlayerTuning.blinkFirst)
    }

    mutating func nextBreathPeriod() -> Double {
        PlayerTuning.breathPeriod * (1 - PlayerTuning.breathJitter + 2 * PlayerTuning.breathJitter * breathRandom.next())
    }

    /// 0 exhaled … 1 inhaled over one breath; the inhale takes 40 % of it.
    static func breathCurve(_ p: Double) -> Double {
        0.5 - 0.5 * cos(2 * Double.pi * (p < 0.4 ? p / 0.4 * 0.5 : 0.5 + (p - 0.4) / 0.6 * 0.5))
    }

    /// The eyes during a blink: half closed for its first and last 30 %, closed between; nil between blinks.
    func blinkState(clock: Double) -> String? {
        guard blinkStart >= 0 else { return nil }
        let u = (clock - blinkStart) / blinkDuration
        return u < 0.3 || u > 0.7 ? Self.eyesHalf : Self.eyesClosed
    }
}

extension FigureActionPlayer {
    /// The breath's phase and the blink schedule (the lab's `stepAuto`).
    mutating func stepAutomatic() {
        auto.breathPhase += Self.dt / auto.breathPeriod
        if auto.breathPhase >= 1 {
            auto.breathPhase -= 1
            auto.breathPeriod = auto.nextBreathPeriod()
        }
        guard options.blinks else { return }
        if auto.blinkStart >= 0 && clock >= auto.blinkStart + auto.blinkDuration {
            let end = auto.blinkStart + auto.blinkDuration
            auto.blinkStart = -1
            auto.blinkNext = end + (auto.blinkDouble ? PlayerTuning.blinkDoubleGap : auto.blinkRandom.uniform(PlayerTuning.blinkGap))
        }
        if auto.blinkStart < 0 && clock >= auto.blinkNext {
            auto.blinkStart = auto.blinkNext
            auto.blinkDuration = auto.blinkRandom.uniform(PlayerTuning.blinkDuration)
            auto.blinkDouble = auto.blinkRandom.next() < PlayerTuning.blinkDouble
        }
    }

    /// Secondary motion on the final pose (the lab's `secondary`): the follow-through springs read its velocities, then the
    /// hair turns and the scarf hangs.
    mutating func secondary(_ frame: inout PlayerFrame) {
        let dt = Self.dt
        let j = frame.joints
        var reading = Automatic.Reading(
            upperArm: j.arms.map { ClipKinematics.angleDown($0.shoulder, $0.elbow) },
            forearm: j.arms.map { ClipKinematics.angleDown($0.elbow, $0.wrist) },
            chest: ClipKinematics.angleUp(j.spineMid, j.neck), head: j.headAngle, neckY: j.neck.y, headY: j.head.y
        )
        let live = parameters.secondary
        if let p = auto.previous, live {
            func rate(_ a: Double, _ b: Double) -> Double { ClipKinematics.wrap(a - b) / dt }
            for i in 0...1 {
                let w0 = rate(reading.upperArm[i], p.upperArm[i]), w1 = rate(reading.forearm[i], p.forearm[i])
                auto.farm[i].step(to: max(-12, min(12, -0.05 * w0)), frequency: 2.5, damping: 0.55, dt: dt)
                auto.hand[i].step(to: max(-22, min(22, -0.07 * w1)), frequency: 3, damping: 0.45, dt: dt)
                auto.bow[i].step(to: max(-0.06, min(0.06, -0.0005 * w0)), frequency: 3, damping: 0.6, dt: dt)
            }
            let vN = (reading.neckY - p.neckY) / dt, aN = p.neckVelocity.map { (vN - $0) / dt } ?? 0
            let vH = (reading.headY - p.headY) / dt, aH = p.headVelocity.map { (vH - $0) / dt } ?? 0
            reading.neckVelocity = vN
            reading.headVelocity = vH
            // The head nods with the neck's vertical acceleration (heavier as a descent is braked) and lags the chest's turn;
            // the hair's tips lag the head: up (clockwise about the crown) as the head drops, back as it nods forward.
            auto.head.step(to: max(-6, min(6, 0.3 * aN - 0.03 * rate(reading.chest, p.chest))), frequency: 2.5, damping: 0.5, dt: dt)
            auto.hair.step(to: max(-6, min(6, 0.2 * aH + 0.025 * rate(reading.head, p.head))), frequency: 2.2, damping: 0.3, dt: dt)
        }
        auto.previous = reading
        frame.hairRotation = live ? auto.hair.x : 0
        let chest = RigSkeleton.Frame(origin: j.spineMid, tip: j.neck)
        let tail = ScarfModel.hang(spineMid: j.spineMid, neck: j.neck, chest: chest, dt: dt, live: live, keep: live,
                                   state: &auto.scarf, clock: clock, flutterRate: 1.4)
        frame.joints.tail = tail.points
        frame.joints.tailAngles = tail.angles
    }
}
