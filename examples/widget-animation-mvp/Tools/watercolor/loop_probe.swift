// The app's own walk (FigureRig, set C) in its loop mode, for widget loops (research, 2 November 2026). Built and run by
// run_loop_probe.sh in a scratch SwiftPM package outside the repository, with the repository's FigureRig linked in.
//
//   loop OUT.json SECONDS [SLOPE] [TOLERANCE] [FPS]
//                                               the walk with `WalkParameters.loopSeconds` = SECONDS: one cycle lasts exactly
//                                               that long, breathing is off and the scarf flutters once per loop, so the pose
//                                               repeats. Home's normal state otherwise (young body, Steady, slope 5°). 30 fps,
//                                               SECONDS × 30 + 1 frames after 8 loops of warm-up (the last frame is the next
//                                               loop's first, for the seam check), plus the frames of the loop after that.
//   home OUT.json [SLOPE] [TOLERANCE]           the walk as Home plays it (cycle 1.08 s, breathing on), 30 fps for 2 cycles
//                                               after 4 cycles of warm-up, for comparison.
//
// Output: {"loopSeconds", "cycleSeconds", "slopeDegrees", "fps", "distancePerCycle", "frames": [pose], "nextLoop": [pose],
// "joints": [{hip, ankles, phase}]}; a pose is the app-probe's format (parts back to front, strips [sx, sy, sw, sh, a, b, c,
// d, tx, ty] in figure space, PSD px), which tools/watercolor-art/figure_parts.draw_pose draws.
import FigureRig
import Foundation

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

func joints(_ rig: FigureRig) -> [String: Any] {
    let j = rig.joints()
    return [
        "hip": [j.hip.x, j.hip.y], "phase": rig.phase,
        "ankles": j.legs.map { [$0.ankle.x, $0.ankle.y] }, "knees": j.legs.map { [$0.knee.x, $0.knee.y] },
        "hands": j.arms.map { [$0.hand.x, $0.hand.y] }, "head": [j.head.x, j.head.y],
    ]
}

func write(_ document: [String: Any], to path: String) -> Int32 {
    do {
        let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
        try data.write(to: URL(fileURLWithPath: path))
        print("loop-probe: \(path) (\(data.count) bytes)")
        return 0
    } catch {
        print("loop-probe: \(error)")
        return 1
    }
}

func sample(
    _ parameters: WalkParameters, tolerance: Double, warmUp: Double, seconds: Double, fps: Double = 30
) -> (frames: [[[String: Any]]], joints: [[String: Any]]) {
    var rig = FigureRig(parameters: parameters, stripTolerance: tolerance)
    let count = Int((seconds * fps).rounded())
    var frames: [[[String: Any]]] = []
    var points: [[String: Any]] = []
    for frame in 0...count {
        rig.advance(to: warmUp + Double(frame) / fps)
        frames.append(json(rig.pose()))
        points.append(joints(rig))
    }
    return (frames, points)
}

let arguments = Array(CommandLine.arguments.dropFirst())
func number(_ index: Int, _ fallback: Double) -> Double {
    arguments.count > index ? Double(arguments[index]) ?? fallback : fallback
}

switch arguments.first {
case "loop" where arguments.count >= 3:
    let seconds = number(2, 1)
    let slope = number(3, 5)
    let tolerance = number(4, 1)
    let fps = number(5, 30)
    let parameters = WalkParameters(slopeDegrees: slope, loopSeconds: seconds)
    let warmUp = 8 * seconds
    let (frames, points) = sample(parameters, tolerance: tolerance, warmUp: warmUp, seconds: seconds, fps: fps)
    let (next, _) = sample(parameters, tolerance: tolerance, warmUp: warmUp + seconds, seconds: seconds, fps: fps)
    exit(write([
        "state": "young body, Steady, slope \(slope)°, walk set C in loop mode (\(seconds) s), strip tolerance \(tolerance) px",
        "loopSeconds": seconds, "cycleSeconds": parameters.cycleDuration, "slopeDegrees": slope, "fps": fps,
        "distancePerCycle": parameters.distancePerCycle, "frames": frames, "nextLoop": next, "joints": points,
    ], to: arguments[1]))
case "home" where arguments.count >= 2:
    let slope = number(2, 5)
    let tolerance = number(3, 1)
    let parameters = WalkParameters(slopeDegrees: slope)
    let cycle = parameters.cycleDuration
    let (frames, points) = sample(parameters, tolerance: tolerance, warmUp: 4 * cycle, seconds: 2 * cycle)
    exit(write([
        "state": "young body, Steady, slope \(slope)°, walk set C as Home plays it, strip tolerance \(tolerance) px",
        "cycleSeconds": cycle, "slopeDegrees": slope, "fps": 30, "distancePerCycle": parameters.distancePerCycle,
        "frames": frames, "joints": points,
    ], to: arguments[1]))
default:
    print("usage: run_loop_probe.sh loop OUT.json SECONDS [SLOPE] [TOLERANCE] [FPS] | home OUT.json [SLOPE] [TOLERANCE]")
    exit(2)
}
