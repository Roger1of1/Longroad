import Foundation
import Testing
@testable import FigureRig

/// The hands that go to the face (15 November 2026): the standing yawn (a tired body), the brow wipe (a body just exercised) and
/// the seated yawn, on every body that plays them. Lane D's review media found them wrong at Home's size on the grown-up and the
/// older man: the grown-up's yawning arm swung straight out at shoulder height and his hand landed over his eyes; his brow wipe
/// went straight up over his head like a wave (every body swung its arm forward on the wipe); the older man's sleeve tore open as
/// his yawning hand came down; and the seated yawn tore the near arm open on the steepest tier. The causes: the clips' far arm led
/// with the shoulder (the reference's far arm is drawn foreshortened, so its arc stayed small; the grown-up's is his full near arm);
/// a target in the head's space scaled by the head's size alone, while the older man's face is painted turned down about 18
/// degrees (`RigSkeleton.faceMap`); and the clips' bow drawn on an arm folded past where it can bow (`ClipKinematics.bowRoom`).
/// The holes themselves are counted where the parts are drawn: `tools/figure-rig/app-probe/run.sh check`.
@Suite("Hands to the face")
struct FaceGestureTests {
    static let slopes = GroundSitTests.slopes
    static let unit = RigSkeleton.unit

    static func body(_ id: String) throws -> FigureBody {
        id == "young" ? FigureBody.reference : try CharacterFixture.body(id)
    }

    /// A landmark of `body`'s art in its head's frame at rest (lab units; the crown at PSD px 288 on the first PSD, as the rig has it).
    static func local(_ body: FigureBody, _ name: String) -> Vec2 {
        let K = body.skeleton
        let psd = K.landmarks[name] ?? (name == "crown" ? Vec2(x: K.landmarks["headBase"]!.x, y: 288) : K.landmarks[name]!)
        let l = ClipKinematics.Axes(RigSkeleton.rest(K.landmarks["headBase"]!), angle: K.restHeadAngle).local(RigSkeleton.rest(psd))
        return Vec2(x: l.x, y: l.y)
    }

    /// What a hand-to-face gesture does with arm `side` (lab units in, PSD px out): where the hand is at `holdAt` (clip seconds)
    /// against the face point `aim` (its end, `palm`, or its wrist), the hand's (its end's or its wrist's) highest point against
    /// the crown (+ above it), the hand furthest in front of the shoulder as a share of the arm while it is within a quarter of
    /// the arm of the shoulder's height (and the most open the elbow is there with the hand more than 0.6 of the arm out), the
    /// elbow's fold range (degrees, + folded forward) and its largest change in one 30 fps frame, and the bow of the arm wherever
    /// it is folded past `ClipKinematics.bowFold` (the most of it).
    struct Reach {
        var land = Double.nan, top = -Double.infinity, out = 0.0, outFold = Double.infinity
        var folds: (low: Double, high: Double) = (.infinity, -.infinity)
        var foldStep = 0.0, foldedBow = 0.0
    }

    static func fold(_ a: LabJoints.Arm) -> Double {
        let u = a.elbow - a.shoulder, v = a.wrist - a.elbow
        return atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y) / RigMath.degree
    }

    /// `name` on `body` over `clips`' hold on `slope`, played once the hold has settled at `settled` s.
    static func reach(_ name: String, side: Int, aim: String, palm: Bool, holdAt: Double, over clips: FigurePostures.Clips,
                      settled: Double, slope: Double, body: FigureBody) -> Reach {
        var stage = FigureActionStage(program: .posture(clips, triggers: nil), parameters: WalkParameters(slopeDegrees: slope), time: 0,
                                      body: body)
        GroundSitTests.advance(&stage, to: settled)
        stage.player.play(clip: name)
        let tempo: Double = body.isReference ? 1 : body.tempo
        let K = body.skeleton, arm = K.arms[side].upperArm + K.arms[side].forearm
        let target = local(body, aim), crown = local(body, "crown")
        var out = Reach()
        var lastFold: Double?
        GroundSitTests.advance(&stage, to: settled + FigureClipLibrary.bundled[name]!.duration * tempo + 1.5) { t, s in
            let j = s.engineNow().interpolated().joints, a = j.arms[side]
            let head = ClipKinematics.Axes(j.headBase, angle: j.headAngle)
            if out.land.isNaN && (t - settled) / tempo >= holdAt {
                let l = head.local(palm ? a.hand : a.wrist)
                out.land = hypot(l.x - target.x, l.y - target.y) * unit
            }
            out.top = max(out.top, (head.local(a.hand).y - crown.y) * unit, (head.local(a.wrist).y - crown.y) * unit)
            let f = fold(a)
            if abs(a.hand.y - a.shoulder.y) < arm / 4 {
                let share = (a.hand.x - a.shoulder.x) / arm
                out.out = max(out.out, share)
                if share > 0.6 { out.outFold = min(out.outFold, abs(f)) }
            }
            out.folds = (min(out.folds.low, f), max(out.folds.high, f))
            if let lastFold { out.foldStep = max(out.foldStep, abs(f - lastFold)) }
            lastFold = f
            if abs(f) >= ClipKinematics.bowFold.upperBound { out.foldedBow = max(out.foldedBow, abs(a.bow)) }
        }
        return out
    }

    /// The standing gestures: the far hand's end on the mouth (the yawn, at its hold's middle) or its wrist on the brow (the
    /// wipe, at the wipe's middle). Limits, PSD px: within 25 of the mouth and 20 of the brow (before, the grown-up's palm 34 px
    /// from his mouth with his fingers on his eye, the older man's 50, over his eye: the head's space now lands on each face).
    static let standing: [(name: String, aim: String, palm: Bool, holdAt: Double, land: Double)] = [
        ("yawn", "mouth", true, 2.15, 25), ("wipe_sweat", "brow", false, 1.4, 20),
    ]

    @Test("the yawn and the brow wipe on every body and tier: on the mouth or the brow, never over the head or out at shoulder height",
          arguments: ["young", "middle", "old"])
    func standingGestures(_ id: String) throws {
        let body = try Self.body(id)
        for g in Self.standing {
            for slope in Self.slopes {
                let m = Self.reach(g.name, side: 1, aim: g.aim, palm: g.palm, holdAt: g.holdAt, over: ActionStageTests.breathing,
                                   settled: 2, slope: slope, body: body)
                let label = "\(g.name) on \(slope)° (\(id))"
                #expect(m.land <= g.land, "\(label): the hand \(m.land) px from the \(g.aim)")
                // Never above the head's top (before: the wipe's drawn fingertips 60 px over the reference's crown, 209 over the
                // grown-up's, 101 over the older man's).
                #expect(m.top < 0, "\(label): the hand \(m.top) px above the head's top")
                // Never straight out at shoulder height: the hand within 0.8 of the far arm in front of the shoulder there, and
                // the elbow bent at least 90° whenever it is more than 0.6 out (before: the yawn's hand 0.95 out on the reference
                // with the elbow open to 77°, 0.93 on the grown-up at 65°; the wipe's 1.07 and 1.04, the arm nearly straight).
                #expect(m.out <= 0.8 && m.outFold >= 90,
                        "\(label): the hand \(m.out) of the arm in front of the shoulder at its height, the elbow at \(m.outFold)°")
                // Folded forward all the way (the wipe's elbow turned over from forward to back on its way over the head).
                #expect(m.folds.low > -20 && m.foldStep < 40, "\(label): the elbow \(m.folds.low)..\(m.folds.high)°, \(m.foldStep)° in a frame")
                #expect(m.foldedBow == 0, "\(label): an arm folded past \(ClipKinematics.bowFold.upperBound)° bows \(m.foldedBow)")
            }
        }
    }

    @Test("the seated yawn over both seats on every body and tier: the near hand at the mouth, folded forward, a folded arm unbowed",
          arguments: ["young", "middle", "old"])
    func seatedYawn(_ id: String) throws {
        let body = try Self.body(id)
        for (clips, seat, at) in StateClipsTests.seats {
            for slope in Self.slopes {
                // The palm under the mouth, over the chin (its target is 0.11 units below the reference's mouth: 31 px there).
                let m = Self.reach("seat_yawn", side: 0, aim: "mouth", palm: true, holdAt: 2.72, over: clips, settled: at, slope: slope,
                                   body: body)
                let label = "seat_yawn over \(seat) on \(slope)° (\(id))"
                #expect(m.land <= 35, "\(label): the hand \(m.land) px from the mouth")
                #expect(m.top < 0, "\(label): the hand \(m.top) px above the head's top")
                #expect(m.folds.low > 20 && m.foldStep < 40, "\(label): the near elbow \(m.folds.low)..\(m.folds.high)°, \(m.foldStep)° in a frame")
                // (Before, the near arm swept from the mouth to the knee folded about 134° and bowed up to 0.06 units: on 18° the
                // bowed sleeve crossed itself and the drawing tore 153 PSD px open on the reference.)
                #expect(m.foldedBow == 0, "\(label): an arm folded past \(ClipKinematics.bowFold.upperBound)° bows \(m.foldedBow)")
            }
        }
    }

    @Test("the yawn and the brow wipe on their own keep within the calm-hands limit at each body's size, and end with the feet where they stood",
          arguments: ["young", "middle", "old"])
    func calmHands(_ id: String) throws {
        let body = try Self.body(id)
        let size = body.skeleton.leg / RigSkeleton.reference.leg
        for name in ["yawn", "wipe_sweat"] {
            let clip = FigureClipLibrary.bundled[name]!
            var own = FigureActionStage(program: .clip(name), time: HomeLivelyTests.t0, body: body)
            let frames = HomeLivelyTests.frames(&own, seconds: clip.duration * (body.isReference ? 1 : body.tempo) + 0.5)
            let kick = HomeLivelyTests.largestKick(frames)
            // (Before: the grown-up's yawn 42.4 px, over his 28.6.)
            #expect(kick.px <= 2 * HomeLivelyTests.point * size, "\(name) (\(id)): \(kick.px) px at \(kick.t) s on its own")
            for ankle in [14, 16] {
                let before = frames[0].points[ankle], after = frames[frames.count - 1].points[ankle]
                #expect(hypot(after.x - before.x, after.y - before.y) < 2, "\(name) (\(id)): an ankle moved")
            }
        }
    }

    @Test("a body's face map carries the reference's mouth and brow onto its own; the reference and a body without them keep the head's frame")
    func faceMap() throws {
        let reference = RigSkeleton.reference
        #expect(reference.faceMap == nil)
        let ref = try #require(RigSkeleton.face(reference.landmarks, restHeadAngle: reference.restHeadAngle))
        for id in ["middle", "old"] {
            let K = try Self.body(id).skeleton
            let map = try #require(K.faceMap, "\(id) has a face")
            let own = try #require(RigSkeleton.face(K.landmarks, restHeadAngle: K.restHeadAngle))
            for (r, b) in [(ref.mouth, own.mouth), (ref.brow, own.brow)] {
                let c = cos(map.turn * RigMath.degree), s = sin(map.turn * RigMath.degree), q = r * map.scale
                let mapped = map.origin + Vec2(x: q.x * c + q.y * s, y: -q.x * s + q.y * c)
                #expect((mapped - b).length < 1e-9, "\(id): \(mapped) for \(b)")
            }
            // The head's targets scale by the face's size there.
            let retarget = ClipRetarget(body: K, parameters: WalkParameters())
            #expect(retarget.space[.head] == map.scale)
        }
        // The older man's face is painted turned down from the head's axis; the grown-up's is drawn as the reference's.
        #expect(try Self.body("old").skeleton.faceMap!.turn > 15)
        #expect(abs(try Self.body("middle").skeleton.faceMap!.turn) < 3)
        for id in ["test_child", "test_elder"] {
            #expect(try Self.body(id).skeleton.faceMap == nil, "\(id): no mouth or brow")
        }
    }

    @Test("a folded arm does not bow: all of its bow up to 95° of fold, none from 115°, smoothly between")
    func bowRoom() {
        func arm(_ fold: Double) -> LabJoints.Arm {
            let shoulder = Vec2(x: 0, y: 0), elbow = Vec2(x: 0, y: -1)
            let a = (180 - fold) * RigMath.degree
            let wrist = elbow + Vec2(x: sin(a), y: cos(a)) * 0.9
            return LabJoints.Arm(shoulder: shoulder, elbow: elbow, wrist: wrist, hand: wrist, bow: 0.05)
        }
        #expect(abs(Self.fold(arm(60)) - 60) < 1e-9 && abs(Self.fold(arm(120)) - 120) < 1e-9)
        for f in [0.0, 30, 60, 95] { #expect(ClipKinematics.bowRoom(arm(f)) == 1, "\(f)°") }
        for f in [115.0, 130, 160] { #expect(ClipKinematics.bowRoom(arm(f)) == 0, "\(f)°") }
        var last = 1.0
        for f in stride(from: 95.0, through: 115, by: 1) {
            let r = ClipKinematics.bowRoom(arm(f))
            #expect(r <= last && r >= 0 && r <= 1, "\(f)°")
            last = r
        }
        // Folded back the same.
        let back = arm(-120)
        #expect(Self.fold(back) < -119 && ClipKinematics.bowRoom(back) == 0)
    }
}
