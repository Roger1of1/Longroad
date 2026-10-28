import Foundation

/// The skeleton measured from the art (the lab's "Skeleton measured from the art"), in lab space: 1 unit = `unit` PSD px (about
/// the thigh), y up. The rest pose is the pose the illustrator drew, so a part posed at rest lands where it is in the PSD.
enum RigSkeleton {
    /// PSD px per lab unit.
    static let unit = 240.0

    /// A PSD point (px, y down) in lab space.
    static func rest(_ psd: Vec2) -> Vec2 { Vec2(x: psd.x / unit, y: -psd.y / unit) }

    typealias Mark = FigureRigArt.Landmark

    static let thigh = 1.0
    static let shin = ((rest(Mark.kneeN) - rest(Mark.ankleN)).length + (rest(Mark.kneeF) - rest(Mark.ankleF)).length) / 2
    static let leg = thigh + shin

    // The foot, measured on the near shoe (the one that strikes with its heel) in its own sole frame.
    static let footDirection = (rest(Mark.toeN) - rest(Mark.heelN)).normalized
    static let footUp = Vec2(x: -footDirection.y, y: footDirection.x)
    static let footLength = (rest(Mark.toeN) - rest(Mark.heelN)).length
    /// Heel to ankle along the sole, and the ankle's height above it.
    static let heel = (rest(Mark.ankleN) - rest(Mark.heelN)).dot(footDirection)
    static let ankleHeight = (rest(Mark.ankleN) - rest(Mark.heelN)).dot(footUp)
    /// Ankle to the ball along the sole (the ball sits at three quarters of the foot).
    static let ball = 0.75 * footLength - heel

    static let restHip = rest(Mark.hip)
    static let restNeck = rest(Mark.neckBase)
    static let restHeadBase = rest(Mark.headBase)
    static let torsoLength = (restNeck - restHip).length
    /// Hip to mid-spine and mid-spine to neck.
    static let pelvis = 0.47 * torsoLength
    static let chest = 0.53 * torsoLength
    static let restMid = restHip + (restNeck - restHip).normalized * pelvis
    static let neck = (restHeadBase - restNeck).length
    static let headLength = 0.25

    struct Arm: Sendable, Equatable {
        let shoulder: Vec2
        let elbow: Vec2
        let wrist: Vec2
        var upperArm: Double { (elbow - shoulder).length }
        var forearm: Double { (wrist - elbow).length }
    }
    /// The arms as drawn: near (0) and far (1).
    static let arms = Sides(
        Arm(shoulder: rest(Mark.shoulderN), elbow: rest(Mark.elbowN), wrist: rest(Mark.wristN)),
        Arm(shoulder: rest(Mark.shoulderF), elbow: rest(Mark.elbowF), wrist: rest(Mark.wristF))
    )
    /// The legs as drawn: knee and ankle, near (0) and far (1).
    static let restKnees = Sides(rest(Mark.kneeN), rest(Mark.kneeF))
    static let restAnkles = Sides(rest(Mark.ankleN), rest(Mark.ankleF))

    /// A frame on a bone: origin `o`, `e1` along the bone, `e2` a quarter turn counterclockwise.
    struct Frame: Sendable, Equatable {
        let o: Vec2
        let e1: Vec2
        let e2: Vec2

        init(origin: Vec2, tip: Vec2) {
            o = origin
            e1 = (tip - origin).normalized
            e2 = Vec2(x: -e1.y, y: e1.x)
        }

        func local(_ p: Vec2) -> (a: Double, b: Double) {
            let d = p - o
            return (d.dot(e1), d.dot(e2))
        }

        func point(a: Double, b: Double) -> Vec2 { o + (e1 * a + e2 * b) }
    }

    /// The chest frame at rest: mid-spine towards the neck. Shoulders and the scarf's knot hang on it.
    static let restChest = Frame(origin: restMid, tip: restNeck)
    /// Round 3: the art draws the far shoulder forward and low (that pose's perspective). In side view both shoulders share
    /// the near shoulder's point (the far one a little behind), or the far hand always seems to reach forward.
    static let shoulderLocal: Sides<Vec2> = {
        let near = restChest.local(arms.near.shoulder)
        return Sides(Vec2(x: near.a, y: near.b), Vec2(x: near.a, y: near.b - 0.04))
    }()
    static let knotLocal: Vec2 = {
        let knot = restChest.local(rest(Mark.scarfKnot))
        return Vec2(x: knot.a, y: knot.b)
    }()
    static let restTailDirection = (rest(Mark.scarfTip) - rest(Mark.scarfKnot)).normalized
    static let tailLength = (rest(Mark.scarfTip) - rest(Mark.scarfKnot)).length

    /// The lean (degrees) the spine's three joints share, hip / mid-spine / neck (round 2: more in the hips, so the whole body
    /// tips forward, and less in the neck, so the head does not poke).
    static let leanSplit = (hip: 0.35, mid: 0.45, neck: 0.20)
    /// The share of the lean the head keeps (it cancels the rest, keeping the gaze level).
    static let headKeep = 0.15
    /// The full lean at κ = 1, degrees.
    static let spineMax = 40.0
    /// Round 2: no extra lean on top of the spec's lean.
    static let artLean = 0.0
    /// The head angle drawn in the art: the head at the level body, Steady, walking.
    static let restHeadAngle = (0.15 * spineMax + 2 + 5 * 0.3 + artLean) * headKeep - 3

    // Rest geometry the parts follow (the lab's "Bones: rest (art) and posed").
    /// The rest foot direction (degrees, counterclockwise from +x), near and far.
    static let restFootAngle = Sides(
        angle(rest(Mark.toeN) - rest(Mark.heelN)),
        angle(rest(Mark.toeF) - rest(Mark.heelF))
    )
    /// The ball of each foot at rest.
    static let restBall = Sides(
        restAnkles.near + RigMath.rotate(Vec2(x: ball, y: -ankleHeight), restFootAngle.near),
        restAnkles.far + RigMath.rotate(Vec2(x: ball, y: -ankleHeight), restFootAngle.far)
    )
    /// The scarf tail's rest centre line in three segments: knot, two joints, tip.
    static let restTailPoints: [Vec2] = (0...3).map { rest(Mark.scarfKnot) + restTailDirection * (tailLength * Double($0) / 3) }

    static func angle(_ v: Vec2) -> Double { atan2(v.y, v.x) / RigMath.degree }
}
