import Foundation

/// A clip's pose at one of its times, without the clock: for widgets, Reduce Motion and previews.
public struct FigureActionStill: Sendable, Equatable {
    /// Every part once, back to front in the clip's draw order; figure space's origin is the ground under the root.
    public let pose: FigurePose
    public let joints: FigureJoints
    /// The clip's part swaps at that time (`FigureClip.hidden` hides a part).
    public let swaps: [FigurePart: String]
}

extension FigureActionPlayer {
    /// `clip` at its time `t` (s) over the still stand at the origin (the lab's `evalStatic`, the editor's pose): no springs,
    /// no breathing or blinks, no walk. Unkeyed IK channels capture the clip's own pose where their activation began. `seat`:
    /// PSD px; nil uses the seat the clip was authored with. `front`: the stand's front foot (0 near, 1 far).
    public static func still(of clip: FigureClip, at t: Double, parameters: WalkParameters = WalkParameters(), seat: Seat? = nil,
                             front: Int = 0, stripTolerance: Double = FigureRig.defaultStripTolerance) -> FigureActionStill {
        let u = RigSkeleton.unit
        let labSeat = seat.flatMap { s -> ClipSeat? in
            guard s.x.isFinite, s.height.isFinite, s.depth.isFinite, s.height >= 0, s.depth > 0 else { return nil }
            return ClipSeat(x: s.x / u, height: s.height / u, depth: s.depth / u)
        }
        var p = parameters.walkable
        if !p.slopeDegrees.isFinite || abs(p.slopeDegrees) >= 89 { p.slopeDegrees = 0 }
        let frame = staticFrame(clip, at: t.isFinite ? t : 0, parameters: p, seat: labSeat, front: front == 1 ? 1 : 0)
        let layout = StripLayout(tolerance: stripTolerance)
        let pose = arranged(layout.pose(FigureSkin(joints: frame.joints, flex: p.flex)), frame.order)
        return FigureActionStill(pose: pose, joints: FigureJoints(frame.joints), swaps: frame.swaps)
    }

    /// The still's channels, joints, swaps and draw order (lab space).
    static func staticFrame(_ c: FigureClip, at t: Double, parameters p: WalkParameters, seat: ClipSeat?, front: Int) -> Frame {
        let kinematics = ClipKinematics(slope: p.slopeDegrees)
        let targeting = ClipTargeting(kinematics: kinematics, seat: seat ?? c.stageSeat)
        var state = WalkState(slopeDegrees: p.slopeDegrees)
        let stand = StandSolver.step(&state, parameters: p, front: front, dt: 0, still: true)
        let base = kinematics.channels(stand, rootX: 0)
        let own = c.mode == .override ? c.mask : [Double](repeating: 0, count: ClipBone.allCases.count)
        let pins = FigureActionPlayer.pins(stand, own: own, kinematics)
        var captures = [ClipTargeting.Capture?](repeating: nil, count: ClipEffector.allCases.count)

        typealias Target = ClipTargeting.Target

        enum Result {
            case capture(ClipTargeting.Capture?)
            case frame(Frame)
        }

        func poseAt(_ tt: Double, upto: ClipEffector?) -> Result {
            let sample = ClipSample(c, at: tt)
            var pose = base
            for (ch, v) in sample.channels {
                let m = c.mask[ch.bone.rawValue]
                pose[ch] = c.mode == .additive ? base[ch] + v * m : RigMath.lerp(base[ch], v, m)
            }
            func target(_ e: ClipEffector, _ s: ClipSample.SampledTarget, _ j: LabJoints?) -> Target? {
                guard let origin = targeting.origin(s.space, anchorX: 0, pose: pose, joints: j) else { return nil }
                if ClipTargeting.needsCapture(e, s) && captures[e.rawValue] == nil {
                    captures[e.rawValue] = targeting.capture(e, s.space, origin, pose: pose, joints: j)
                }
                let cap = captures[e.rawValue]
                return Target(origin: origin, x: s.x ?? cap!.x, y: s.y ?? cap!.y, roll: e.hasRoll ? (s.roll ?? cap!.roll) : 0)
            }
            // An unkeyed channel captures the pose where the effector's activation began.
            func resolve(_ e: ClipEffector, _ s: ClipSample.SampledTarget, _ j: LabJoints?) -> Target? {
                if ClipTargeting.needsCapture(e, s) && captures[e.rawValue] == nil {
                    guard let ta = c.targets[e.rawValue]!.weight.activationStart(tt),
                          let origin = targeting.origin(s.space, anchorX: 0, pose: pose, joints: j) else { return nil }
                    if abs(ta - tt) < 1e-9 || upto == e {
                        captures[e.rawValue] = targeting.capture(e, s.space, origin, pose: pose, joints: j)
                    } else if case .capture(let cap) = poseAt(ta, upto: e) {
                        captures[e.rawValue] = cap
                    }
                }
                return target(e, s, j)
            }
            func capture(_ e: ClipEffector, _ s: ClipSample.SampledTarget, _ j: LabJoints?) -> Result {
                .capture(targeting.origin(s.space, anchorX: 0, pose: pose, joints: j).map { targeting.capture(e, s.space, $0, pose: pose, joints: j) })
            }
            if let s = sample.targets[ClipEffector.hip.rawValue], s.weight > 0 || upto == .hip {
                if upto == .hip { return capture(.hip, s, nil) }
                if let tg = resolve(.hip, s, nil) {
                    let q = targeting.world(tg.origin, tg.x, tg.y)
                    pose[.hipX] = RigMath.lerp(pose[.hipX], q.x - pose[.rootX], s.weight)
                    pose[.hipY] = RigMath.lerp(pose[.hipY], q.y - kinematics.groundY(pose[.rootX]) - pose[.rootY], s.weight)
                }
            }
            var j = kinematics.joints(pose)
            for f in pins {
                let foot = ClipKinematics.foot(FootContact(x: f.x, y: kinematics.groundY(f.x) + f.lift, roll: f.roll), support: kinematics.slope)
                ClipKinematics.leg(&j, f.side, to: foot, weight: f.weight, soft: Tuning.legSoft)
            }
            for e in [ClipEffector.foot0, .foot1] {
                guard let s = sample.targets[e.rawValue], s.weight > 0 || upto == e else { continue }
                if upto == e { return capture(e, s, j) }
                guard let tg = resolve(e, s, j) else { continue }
                let q = targeting.world(tg.origin, tg.x, tg.y)
                let foot = ClipKinematics.foot(FootContact(x: q.x, y: q.y, roll: tg.roll), support: targeting.supportAngle(s.space))
                ClipKinematics.leg(&j, e.side, to: foot, weight: s.weight, soft: Tuning.legSoft)
            }
            for e in [ClipEffector.hand0, .hand1] {
                guard let s = sample.targets[e.rawValue], s.weight > 0 || upto == e else { continue }
                if upto == e { return capture(e, s, j) }
                guard let tg = resolve(e, s, j) else { continue }
                ClipKinematics.arm(&j, e.side, to: targeting.world(tg.origin, tg.x, tg.y), weight: s.weight, soft: Tuning.armSoft)
            }
            if upto != nil { return .capture(nil) }
            var scarf = ClipScarf()
            scarf.hang(&j, dt: 0, live: false, t: 0)
            var swaps: [FigurePart: String] = [:]
            for (part, value) in sample.swaps { if let value { swaps[part] = value } }
            return .frame(Frame(pose: pose, joints: j, swaps: swaps, order: sample.order, walkShare: 0))
        }

        guard case .frame(let frame) = poseAt(t, upto: nil) else {
            return Frame(pose: base, joints: stand, walkShare: 0)
        }
        return frame
    }
}
