// The widget bake's pose export (tools/widget-bake, 4 November 2026; docs/research/2026-11-04-widget-bake.md). Built by
// probe.sh beside it in a scratch SwiftPM package outside the repository, with the same sources tools/figure-rig/app-probe
// links (VitalsCore, SceneEngine, FigureRig and SceneRendering's pure figure files), so the bake asks the app's own code:
//
//   export JOBS.json OUT_DIR    one OUT_DIR/<id>.poses.json per job
//
// A job is {"id", "kind": "walk" | "burst", "statusTier": "go" | "steady" | "care" | "recover", "bodyTier": 0...4,
// "cane": Bool, "fps", "tolerance", and for a walk "loopSeconds", "warmUpLoops"; for a burst "clip", "seconds"}.
//
// - The scene: `SlopeTier(tier:)` and `SpiritMapper.spirit(for:)` from one status tier (SceneEngine's own coupling of slope and
//   spirit), the body from `SceneConstants.Scene.Body`'s row `bodyTier` with `usesCane` as given, weather clear, u 0.62.
// - The walk: `RigPoseSource.parameters(for:)` (the app's mapping from `SceneParameters` to the skeleton) with
//   `loopSeconds` set (FigureRig's loop mode: one cycle exactly that long, breathing off, the scarf once per loop), sampled
//   after `warmUpLoops` loops, `loopSeconds × fps + 1` frames (the last is the next loop's first) and the loop after it. The
//   still the widget draws today (`FigureRig.settledPose` at `RigPoseSource.stillPhase`, the normal walk) comes with it.
// - The burst: a `FigureActionStage` running `.clip(name)` from the bundled clips, as `RigPoseSource` runs a figure's actions
//   (its parameters, `FigureStates.bundled`, the action seed), `seconds × fps + 1` frames from its start; the standing
//   posture's still (the drawn pose, `RestPoseProvider`) comes with it.
//
// Output per job: {"job", "state", "parameters", "slopeDegrees", "fps", "cycleSeconds", "distancePerCycle", "frames": [pose],
// "nextLoop": [pose] (walk), "joints": [{hip, ankles, knees, hands, head, phase, distance}], "still": pose}; a pose is the
// app-probe's format (parts back to front, strips [sx, sy, sw, sh, a, b, c, d, tx, ty] in figure space, PSD px, `attachment`),
// which tools/watercolor-art/figure_parts.draw_pose draws.
import FigureRig
import Foundation
import SceneEngine
import VitalsCore

struct Job: Decodable {
    let id: String
    let kind: String
    let statusTier: String
    let bodyTier: Int
    let cane: Bool
    let fps: Double
    let tolerance: Double
    let loopSeconds: Double?
    let warmUpLoops: Int?
    let clip: String?
    let seconds: Double?
}

func statusTier(_ name: String) -> StatusTier? {
    switch name {
    case "go": .go
    case "steady": .steady
    case "care": .care
    case "recover": .recover
    default: nil
    }
}

/// The scene a job asks for, as SceneEngine would compose it for that status tier and body row.
func sceneParameters(_ job: Job, tier: StatusTier, posture: Posture) -> SceneParameters {
    let table = SceneConstants.Scene.Body.self
    let row = min(max(job.bodyTier, 0), table.spineCurvature.count - 1)
    let body = BodyShape(
        spineCurvature: table.spineCurvature[row], strideScale: table.strideScale[row],
        backpackWeight: table.backpackWeight[row], usesCane: job.cane
    )
    return SceneParameters(
        slopeTier: SlopeTier(tier: tier), position: 0.62, projectedPosition: 0.86, weather: .clear, body: body,
        spirit: SpiritMapper.spirit(for: tier), posture: posture, keyframePhase: 0,
        sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
}

func json(_ pose: FigurePose) -> [[String: Any]] {
    pose.parts.map { part in
        let strips: [[Double]] = part.strips.map { strip in
            let s = strip.source, m = strip.transform
            return [s.x, s.y, s.width, s.height, m.a, m.b, m.c, m.d, m.tx, m.ty].map { ($0 * 1e4).rounded() / 1e4 }
        }
        var entry: [String: Any] = ["part": part.part.rawValue, "strips": strips]
        if let attachment = part.attachment { entry["attachment"] = attachment }
        return entry
    }
}

func point(_ p: FigureJoints.Point) -> [Double] { [p.x, p.y] }

func json(_ j: FigureJoints, distance: Double) -> [String: Any] {
    [
        "hip": point(j.hip), "head": point(j.head), "phase": j.phase, "distance": distance,
        "ankles": j.legs.map { point($0.ankle) }, "knees": j.legs.map { point($0.knee) }, "hands": j.arms.map { point($0.hand) },
    ]
}

func describe(_ w: WalkParameters) -> [String: Any] {
    [
        "spineCurvature": w.spineCurvature, "strideScale": w.strideScale, "headPitchDegrees": w.headPitchDegrees,
        "footLift": w.footLift, "cadenceScale": w.cadenceScale, "slopeDegrees": w.slopeDegrees,
        "loopSeconds": w.loopSeconds.map { $0 as Any } ?? NSNull(),
    ]
}

func walk(_ job: Job, tier: StatusTier) -> [String: Any] {
    let scene = sceneParameters(job, tier: tier, posture: .walking)
    let request = FigurePoseRequest(parameters: scene, slopeDegrees: scene.slopeDegrees, time: nil)
    let normal: WalkParameters = RigPoseSource.parameters(for: request)
    var looped = normal
    let seconds = job.loopSeconds ?? 1
    looped.loopSeconds = seconds
    let warmUp = Double(job.warmUpLoops ?? 8) * seconds
    let count = Int((seconds * job.fps).rounded())
    func sample(from start: Double) -> (poses: [[[String: Any]]], joints: [[String: Any]]) {
        var rig = FigureRig(parameters: looped, stripTolerance: job.tolerance)
        var poses: [[[String: Any]]] = []
        var joints: [[String: Any]] = []
        for frame in 0...count {
            rig.advance(to: start + Double(frame) / job.fps)
            poses.append(json(rig.pose()))
            joints.append(json(rig.joints(), distance: rig.distanceWalked))
        }
        return (poses, joints)
    }
    let this = sample(from: warmUp)
    let next = sample(from: warmUp + seconds)
    let still = FigureRig.settledPose(phase: RigPoseSource.stillPhase, parameters: normal, stripTolerance: job.tolerance)
    return [
        "state": "walk set C in loop mode (\(seconds) s), \(job.statusTier) (slope \(scene.slopeDegrees)°), body row \(job.bodyTier)"
            + (job.cane ? " with cane" : "") + ", strip tolerance \(job.tolerance) px",
        "parameters": describe(looped), "slopeDegrees": scene.slopeDegrees, "fps": job.fps, "loopSeconds": seconds,
        "cycleSeconds": looped.cycleDuration, "normalCycleSeconds": normal.cycleDuration,
        // The stance's shares (gait phase 0: the near heel strikes; the far foot half a cycle later), for the slip check.
        "gait": ["beta": looped.gait.beta, "rollIn": looped.gait.rollIn, "heelRise": looped.gait.heelRise],
        "distancePerCycle": looped.distancePerCycle, "frames": this.poses, "joints": this.joints,
        "nextLoop": Array(next.poses.prefix(count)), "still": json(still), "stillPhase": RigPoseSource.stillPhase,
    ]
}

func burst(_ job: Job, tier: StatusTier) -> [String: Any]? {
    guard let clip = job.clip, FigureClipLibrary.bundled.clips[clip] != nil else { return nil }
    let scene = sceneParameters(job, tier: tier, posture: .standing)
    let request = FigurePoseRequest(parameters: scene, slopeDegrees: scene.slopeDegrees, time: nil)
    let parameters: WalkParameters = RigPoseSource.parameters(for: request)
    let t0 = 1_000.0
    var stage = FigureActionStage(
        program: .clip(clip), parameters: parameters, clips: .bundled, states: FigureStates.bundled,
        seed: RigPoseSource.actionSeed, stripTolerance: job.tolerance, time: t0
    )
    let seconds = job.seconds ?? 3
    let count = Int((seconds * job.fps).rounded())
    var poses: [[[String: Any]]] = []
    var joints: [[String: Any]] = []
    for frame in 0...count {
        stage.advance(to: t0 + Double(frame) / job.fps)
        poses.append(json(stage.pose(stripTolerance: job.tolerance)))
        joints.append(json(stage.engineNow().joints(), distance: stage.groundDistance))
    }
    let duration = FigureClipLibrary.bundled.clips[clip]?.duration ?? 0
    return [
        "state": "clip \(clip) on the action stage from standing, \(job.statusTier) (slope \(scene.slopeDegrees)°), body row "
            + "\(job.bodyTier)" + (job.cane ? " with cane" : "") + ", strip tolerance \(job.tolerance) px",
        "parameters": describe(parameters), "slopeDegrees": scene.slopeDegrees, "fps": job.fps, "seconds": seconds,
        "clip": clip, "clipDuration": duration, "frames": poses, "joints": joints,
        "still": json(RestPoseProvider.pose(slopeDegrees: scene.slopeDegrees)),
    ]
}

func export(_ jobsPath: String, _ outDir: String) -> Int32 {
    let jobs: [Job]
    do {
        jobs = try JSONDecoder().decode([Job].self, from: Data(contentsOf: URL(fileURLWithPath: jobsPath)))
    } catch {
        print("widget-bake probe: \(jobsPath): \(error)")
        return 1
    }
    for job in jobs {
        guard let tier = statusTier(job.statusTier) else {
            print("widget-bake probe: \(job.id): unknown status tier \(job.statusTier)")
            return 1
        }
        let made: [String: Any]?
        switch job.kind {
        case "walk": made = walk(job, tier: tier)
        case "burst": made = burst(job, tier: tier)
        default: made = nil
        }
        guard var document = made else {
            print("widget-bake probe: \(job.id): cannot export a \(job.kind) (clip \(job.clip ?? "none") bundled?)")
            return 1
        }
        document["job"] = job.id
        do {
            let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
            try data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent("\(job.id).poses.json"))
        } catch {
            print("widget-bake probe: \(job.id): \(error)")
            return 1
        }
    }
    print("widget-bake probe: \(jobs.count) jobs -> \(outDir)")
    return 0
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.count == 3, arguments[0] == "export" {
    exit(export(arguments[1], arguments[2]))
}
print("usage: probe.sh export JOBS.json OUT_DIR")
exit(2)
