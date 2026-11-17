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

/// One spring's settings (FORMAT.md, "Springs (v2)"; the fields a spring does not have stay 0, `mix` 1).
struct SpringSettings: Sendable, Equatable {
    // Plain stored values: the player reads them about twenty times a step.
    var stiffness = 0.0
    var damping = 0.0
    var gain = 0.0
    var turn = 0.0
    var limit = 0.0
    var gravity = 0.0
    var wind = 0.0
    var windFrequency = 0.0
    var windLag = 0.0
    var halfLife = 0.0
    var lag = 0.0
    var drag = 0.0
    var tie = 0.0
    var mix = 1.0

    subscript(_ field: FigureClip.SpringField) -> Double {
        get {
            switch field {
            case .stiffness: stiffness
            case .damping: damping
            case .gain: gain
            case .turn: turn
            case .limit: limit
            case .gravity: gravity
            case .wind: wind
            case .windFreq: windFrequency
            case .windLag: windLag
            case .halfLife: halfLife
            case .lag: lag
            case .drag: drag
            case .tie: tie
            }
        }
        set {
            switch field {
            case .stiffness: stiffness = newValue
            case .damping: damping = newValue
            case .gain: gain = newValue
            case .turn: turn = newValue
            case .limit: limit = newValue
            case .gravity: gravity = newValue
            case .wind: wind = newValue
            case .windFreq: windFrequency = newValue
            case .windLag: windLag = newValue
            case .halfLife: halfLife = newValue
            case .lag: lag = newValue
            case .drag: drag = newValue
            case .tie: tie = newValue
            }
        }
    }

    init(_ fields: [FigureClip.SpringField: Double], mix: Double = 1) {
        for (field, value) in fields { self[field] = value }
        self.mix = mix
    }
}

/// The player's springs, one settings per `FigureClip.SpringName` (the lab's `SPRING_DEFAULTS`). Since 9 November 2026 the
/// hair and the tufts move rigidly with the head (`mix` 0; a clip may ask for their follow-through) and the scarf is
/// `ScarfModel`'s (it hangs).
struct SpringTable: Sendable, Equatable {
    var springs: [SpringSettings]

    subscript(_ name: FigureClip.SpringName) -> SpringSettings {
        get { springs[name.index] }
        set { springs[name.index] = newValue }
    }

    static let defaults = SpringTable(springs: FigureClip.SpringName.allCases.map { name in
        switch name {
        case .farm0, .farm1: SpringSettings([.stiffness: 2.5, .damping: 0.55, .gain: -0.05, .limit: 12])
        case .hand0, .hand1: SpringSettings([.stiffness: 3, .damping: 0.45, .gain: -0.07, .limit: 22])
        case .bow0, .bow1: SpringSettings([.stiffness: 3, .damping: 0.6, .gain: -0.0005, .limit: 0.06])
        case .head: SpringSettings([.stiffness: 2.5, .damping: 0.5, .gain: 0.3, .turn: -0.03, .limit: 6])
        case .hair: SpringSettings([.stiffness: 2.2, .damping: 0.3, .gain: 0.2, .turn: 0.025, .limit: 6], mix: 0)
        case .scarf:
            SpringSettings([.halfLife: 0.24, .lag: 0.3, .gain: 0.5, .limit: 20, .drag: 0.02, .gravity: 1, .tie: 0.35, .wind: 1.5,
                            .windFreq: 0.13])
        case .tuft0:
            SpringSettings([.stiffness: 2.8, .damping: 0.25, .gain: 0.25, .turn: 0.04, .limit: 14, .gravity: 0.3, .wind: 1.5,
                            .windFreq: 1.1, .windLag: 0], mix: 0)
        case .tuft1:
            SpringSettings([.stiffness: 3.2, .damping: 0.3, .gain: 0.2, .turn: 0.03, .limit: 10, .gravity: 0.2, .wind: 1,
                            .windFreq: 1.3, .windLag: 0.7], mix: 0)
        }
    })

    /// The defaults with a player's changes (the lab's `springs` option).
    static func base(_ changes: [FigureClip.SpringName: [FigureClip.SpringField: Double]]) -> SpringTable {
        var table = defaults
        for (name, fields) in changes {
            for (field, value) in fields where name.fields.contains(field) { table[name][field] = value }
        }
        return table
    }

    /// The settings for a substep (the lab's `springsFrom`): each clip's sampled settings lerped in by its weight, in the
    /// order the clips started.
    func blended(_ list: [(settings: [(FigureClip.SpringName, [(FigureClip.SpringField?, Double)])], weight: Double)]) -> SpringTable {
        guard !list.isEmpty else { return self }
        var out = self
        for (settings, w) in list {
            for (name, fields) in settings {
                for (field, value) in fields {
                    if let field {
                        out[name][field] = RigMath.lerp(out[name][field], value, w)
                    } else {
                        out[name].mix = RigMath.lerp(out[name].mix, value, w)
                    }
                }
            }
        }
        return out
    }
}

extension FigureClip.SpringName {
    /// The spring's place in `allCases` (a switch: the player looks springs up every step).
    var index: Int {
        switch self {
        case .farm0: 0
        case .farm1: 1
        case .hand0: 2
        case .hand1: 3
        case .bow0: 4
        case .bow1: 5
        case .head: 6
        case .hair: 7
        case .scarf: 8
        case .tuft0: 9
        case .tuft1: 10
        }
    }

    static func forearm(_ side: Int) -> Self { side == 0 ? .farm0 : .farm1 }
    static func hand(_ side: Int) -> Self { side == 0 ? .hand0 : .hand1 }
    static func bow(_ side: Int) -> Self { side == 0 ? .bow0 : .bow1 }
    static func tuft(_ side: Int) -> Self { side == 0 ? .tuft0 : .tuft1 }
}

/// The player's automatic motion: breathing, blinks, follow-through, the hair, the tufts and the final pose's scarf, with
/// its seeded generators (blinks, breaths and, version 2, weighted exits).
struct Automatic: Sendable {
    static let eyesHalf = "eyesHalf"
    static let eyesClosed = "eyesClosed"

    var blinkRandom: Mulberry32
    /// The heavy blinks' half-lid holds (whether a blink holds, and for how long), from a generator of their own (seed ^ 0x2C1B3C6D),
    /// so the blinks' own draws are as before.
    var heavyRandom: Mulberry32
    /// The blink profile now (`FigureActionPlayer.setBlinkProfile(_:)`): the next blink to start takes it.
    var blinkProfile: FigureActionPlayer.BlinkProfile
    var breathRandom: Mulberry32
    var exitRandom: Mulberry32
    /// The layered idle's phases (radians, one per `idleLayers`), from a generator of their own (seed ^ 0x27D4EB2F).
    var idlePhase: [Double]

    /// The layered idle (the lab's `IDLE_LAYERS`, the player's opt-in `Options.idle`): the channel, the amplitude at idle 1
    /// (degrees, or lab units) and the period (s), mutually unrelated so a standing or seated figure never visibly repeats.
    static let idleLayers: [(channel: Int, amplitude: Double, period: Double)] = [
        (ChannelPose.head, 0.6, 5.3), (ChannelPose.chest, 0.4, 11.7), (ChannelPose.hipX, 1 / 240, 7.9), (ChannelPose.neck, 0.3, 3.7),
    ]
    /// The breeze's phases (radians, one per `Breeze.gustLayers`, then the scarf's sway), from a generator of their own
    /// (seed ^ 0x165667B1), so every other draw is as before.
    var breezePhase: [Double]
    var breathPhase = 0.0
    var breathPeriod: Double
    /// The next blink's start; the current blink's start (−1 between blinks), length and whether a second follows.
    var blinkNext: Double
    var blinkStart = -1.0
    var blinkDuration = 0.0
    var blinkDouble = false
    /// The current blink is a heavy one, and how long its lid then stays half closed (s; 0 for none).
    var blinkHeavy = false
    var blinkHold = 0.0
    var farm = Sides(DampedSpring(), DampedSpring())
    var hand = Sides(DampedSpring(), DampedSpring())
    var bow = Sides(DampedSpring(), DampedSpring())
    var head = DampedSpring()
    var hair = DampedSpring()
    var tuft = Sides(DampedSpring(), DampedSpring())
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

    /// The draws the lab makes when the player is created (or reset): the first breath's length, then the first blink's time.
    init(seed: UInt32, blinkProfile: FigureActionPlayer.BlinkProfile = .normal) {
        blinkRandom = Mulberry32(seed: seed)
        heavyRandom = Mulberry32(seed: seed ^ 0x2C1B_3C6D)
        self.blinkProfile = blinkProfile
        breathRandom = Mulberry32(seed: seed ^ 0x9E37_79B9)
        exitRandom = Mulberry32(seed: seed ^ 0x85EB_CA6B)
        var idleRandom = Mulberry32(seed: seed ^ 0x27D4_EB2F)
        idlePhase = Self.idleLayers.map { _ in 2 * Double.pi * idleRandom.next() }
        var breezeRandom = Mulberry32(seed: seed ^ 0x1656_67B1)
        breezePhase = (0..<(Breeze.gustLayers.count + 1)).map { _ in 2 * Double.pi * breezeRandom.next() }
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

    /// The eyes during a blink: half closed for its first and last 30 %, closed between; `asymmetric` (closing fast, opening
    /// slowly): half for the first 20 %, closed to 50 %, half for the last 50 %; a heavy blink: half for its first 15 %, closed to
    /// 55 %, half for the rest and through its hold; nil between blinks.
    func blinkState(clock: Double, shape: FigureActionPlayer.BlinkShape = .even) -> String? {
        guard blinkStart >= 0 else { return nil }
        let u = (clock - blinkStart) / blinkDuration
        if blinkHeavy {
            return u < PlayerTuning.heavyBlinkPhases.0 || u >= PlayerTuning.heavyBlinkPhases.1 ? Self.eyesHalf : Self.eyesClosed
        }
        if shape == .asymmetric { return u < 0.2 || u >= 0.5 ? Self.eyesHalf : Self.eyesClosed }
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
        if auto.blinkStart >= 0 && clock >= auto.blinkStart + auto.blinkDuration + auto.blinkHold {
            let end = auto.blinkStart + auto.blinkDuration + auto.blinkHold
            auto.blinkStart = -1
            auto.blinkNext = end + (auto.blinkDouble ? PlayerTuning.blinkDoubleGap : auto.blinkRandom.uniform(PlayerTuning.blinkGap))
        }
        if auto.blinkStart < 0 && clock >= auto.blinkNext {
            auto.blinkStart = auto.blinkNext
            auto.blinkHeavy = auto.blinkProfile == .heavy
            // (an asymmetric blink lasts 1.6 times the drawn length, a heavy one `heavyBlinkLength` times, from the same draw: the
            // schedule draws as before)
            let length = auto.blinkHeavy ? PlayerTuning.heavyBlinkLength : options.blinkShape == .asymmetric ? 1.6 : 1
            auto.blinkDuration = auto.blinkRandom.uniform(PlayerTuning.blinkDuration) * length
            auto.blinkDouble = auto.blinkRandom.next() < PlayerTuning.blinkDouble
            auto.blinkHold = 0
            if auto.blinkHeavy {
                // A heavy blink draws whether its lid then holds half closed, and for how long, from its own generator.
                let held = auto.heavyRandom.next() < PlayerTuning.heavyBlinkHoldChance
                let hold = auto.heavyRandom.uniform(PlayerTuning.heavyBlinkHold)
                if held { auto.blinkHold = hold }
            }
        }
    }

    /// Secondary motion on the final pose (the lab's `secondary`), with the step's spring settings: the follow-through
    /// springs read its velocities, then the hair and the tufts turn and the scarf hangs.
    mutating func secondary(_ frame: inout PlayerFrame) {
        let dt = Self.dt
        let j = frame.joints, s = frame.springs
        var reading = Automatic.Reading(
            upperArm: j.arms.map { ClipKinematics.angleDown($0.shoulder, $0.elbow) },
            forearm: j.arms.map { ClipKinematics.angleDown($0.elbow, $0.wrist) },
            chest: ClipKinematics.angleUp(j.spineMid, j.neck), head: j.headAngle, neckY: j.neck.y, headY: j.head.y
        )
        let live = parameters.secondary
        func follow(_ spring: inout DampedSpring, _ settings: SpringSettings, _ drive: Double) {
            spring.step(to: max(-settings.limit, min(settings.limit, drive)), frequency: settings.stiffness, damping: settings.damping, dt: dt)
        }
        if let p = auto.previous, live {
            func rate(_ a: Double, _ b: Double) -> Double { ClipKinematics.wrap(a - b) / dt }
            for i in 0...1 {
                let w0 = rate(reading.upperArm[i], p.upperArm[i]), w1 = rate(reading.forearm[i], p.forearm[i])
                follow(&auto.farm[i], s[.forearm(i)], s[.forearm(i)].gain * w0)
                follow(&auto.hand[i], s[.hand(i)], s[.hand(i)].gain * w1)
                follow(&auto.bow[i], s[.bow(i)], s[.bow(i)].gain * w0)
            }
            let vN = (reading.neckY - p.neckY) / dt, aN = p.neckVelocity.map { (vN - $0) / dt } ?? 0
            let vH = (reading.headY - p.headY) / dt, aH = p.headVelocity.map { (vH - $0) / dt } ?? 0
            reading.neckVelocity = vN
            reading.headVelocity = vH
            // The head nods with the neck's vertical acceleration (heavier as a descent is braked) and lags the chest's turn;
            // the hair's tips lag the head: up (clockwise about the crown) as the head drops, back as it nods forward (the breeze
            // does not move the hair: it moves only as the head moves, and by default not against it either, `mix` 0).
            follow(&auto.head, s[.head], s[.head].gain * aN + s[.head].turn * rate(reading.chest, p.chest))
            follow(&auto.hair, s[.hair], s[.hair].gain * aH + s[.hair].turn * rate(reading.head, p.head))
            // The hair tufts (P2): the same drive, plus gravity holding their world direction as the head turns, plus wind.
            for i in 0...1 {
                let t = s[.tuft(i)]
                let hang = t.gravity * (reading.head - skeleton.restHeadAngle)
                let wind = t.wind * sin(2 * Double.pi * t.windFrequency * clock - t.windLag)
                let drive = max(-t.limit, min(t.limit, t.gain * aH + t.turn * rate(reading.head, p.head)))
                auto.tuft[i].step(to: hang + wind + drive, frequency: t.stiffness, damping: t.damping, dt: dt)
            }
        }
        auto.previous = reading
        frame.hairRotation = live ? auto.hair.x * s[.hair].mix : 0
        frame.tuftRotation = live ? Sides(auto.tuft.near.x * s[.tuft0].mix, auto.tuft.far.x * s[.tuft1].mix) : Sides(0, 0)
        let chest = RigSkeleton.Frame(origin: j.spineMid, tip: j.neck)
        let K = skeleton
        let breeze: (Double, Double, Double)? = options.breeze > 0 && live
            ? Breeze.scarf(clock: clock, phases: auto.breezePhase, strength: options.breeze) : nil
        let tail = ScarfModel.hang(spineMid: j.spineMid, neck: j.neck, chest: chest, dt: dt, live: live, state: &auto.scarf,
                                   clock: clock, settings: s[.scarf], skeleton: K, breeze: breeze, falling: true)
        frame.joints.tail = tail.points
        frame.joints.tailAngles = tail.angles
    }
}

/// A light breeze over a figure holding a posture (the player's opt-in `Options.breeze`, the lab's `breeze`; FORMAT.md, "Player"):
/// a gust that rises and falls slowly, from three sines with unrelated periods and seeded phases (`Automatic.breezePhase`), in
/// 0…1. It moves the scarf's tail through the hanging scarf's own model (`ScarfModel.hang`; the two were reconciled on
/// 10 November 2026): the breeze lifts the tail off where it hangs (the figure faces into it) and sways it slowly on top. The
/// lift is never negative and is added after the back's line holds the segment, so the tail still never comes in front of the
/// back. The hair is left alone: it moves only as the head moves (Roger, 9 November 2026: "头发没必要动"). Everything scales
/// with the option's strength (Home's holds: `FigureActionStage.standingBreeze` and `seatedBreeze`).
enum Breeze {
    /// The gust's layers: amplitude (their sum is 1) and period (s).
    static let gustLayers: [(amplitude: Double, period: Double)] = [(0.55, 7.3), (0.3, 4.1), (0.15, 13.9)]
    /// The scarf tail's lift at a full gust (trail degrees at the tip's segment), its slow sway on top (between 0 and twice
    /// `scarfWave` degrees at the tip's segment, `scarfWaveLull` of that in a lull), the sway's frequency (Hz) and its lag from
    /// one segment to the next (radians); the knot's segment takes a third and the middle one two thirds of the tip's. With
    /// these the tip moves at least 1.5 pt in every second on Home (about 3 pt on average) with no step changing by more than
    /// 0.4 PSD px from one frame to the next: a slow sway, where the scarf before 9 November fluttered at 1.4 Hz.
    static let scarfLean = 11.0
    static let scarfWave = 6.0
    static let scarfWaveLull = 0.85
    static let scarfWaveFrequency = 0.6
    static let scarfWaveLag = 0.6

    /// The gust at `clock` (s), 0…1.
    static func gust(clock: Double, phases: [Double]) -> Double {
        var s = 0.0
        for (k, layer) in gustLayers.enumerated() { s += layer.amplitude * sin(2 * Double.pi * clock / layer.period + phases[k]) }
        return 0.5 + 0.5 * s
    }

    /// The scarf's three segments' lifts at `clock` (trail degrees, knot first; `ScarfModel.hang`'s `breeze`), at `strength`.
    static func scarf(clock: Double, phases: [Double], strength: Double) -> (Double, Double, Double) {
        let g = gust(clock: clock, phases: phases)
        let wave = scarfWave * (scarfWaveLull + (1 - scarfWaveLull) * g), phase = phases[gustLayers.count]
        func segment(_ i: Int) -> Double {
            strength * (scarfLean * g + wave * (1 + sin(2 * Double.pi * scarfWaveFrequency * clock - Double(i) * scarfWaveLag + phase)))
                * Double(i + 1) / 3
        }
        return (segment(0), segment(1), segment(2))
    }
}
