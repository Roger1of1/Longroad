// The app's pure figure code off the Mac (built by run.sh beside it, in one module with SceneRendering's pure files).
//   check                     the adapter's mapping and caches, the placement maths; exits 1 on a failure
//   measure                   strips per pose and the time a pose takes, per strip tolerance, over a settled cycle
//   export OUT.json [frames]  the app's walk at 30 fps (Home's normal state) and its stills, for render_figure_walk.py
import FigureRig
import Foundation
import SceneEngine

// MARK: - Scene parameters as the app's samples make them (SceneSamples lives in SceneRendering, which needs SwiftUI)

func sceneParameters(slope: SlopeTier = .gentle, bodyTier: Int = 0, spirit: Spirit? = nil, posture: Posture = .walking) -> SceneParameters {
    let table = SceneConstants.Scene.Body.self
    let index = min(max(bodyTier, 0), table.spineCurvature.count - 1)
    let body = BodyShape(
        spineCurvature: table.spineCurvature[index], strideScale: table.strideScale[index],
        backpackWeight: table.backpackWeight[index], usesCane: index == table.spineCurvature.count - 1
    )
    let spirits: [SlopeTier: Spirit] = [
        .flat: SceneConstants.Scene.SpiritByTier.go, .gentle: SceneConstants.Scene.SpiritByTier.steady,
        .uphill: SceneConstants.Scene.SpiritByTier.care, .steep: SceneConstants.Scene.SpiritByTier.recover,
    ]
    return SceneParameters(
        slopeTier: slope, position: 0.62, projectedPosition: 0.86, weather: .clear, body: body,
        spirit: spirit ?? spirits[slope] ?? SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0,
        sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
}

func request(_ parameters: SceneParameters, time: Double?) -> FigurePoseRequest {
    FigurePoseRequest(parameters: parameters, slopeDegrees: parameters.slopeTier.degrees, time: time)
}

// MARK: - check

nonisolated(unsafe) var failures = 0

func expect(_ condition: Bool, _ message: @autoclosure () -> String) {
    if !condition {
        failures += 1
        print("FAIL:", message())
    }
}

func close(_ a: Double, _ b: Double, _ tolerance: Double = 1e-9) -> Bool { abs(a - b) <= tolerance }

/// A point of the PSD's canvas (px) where `pose` puts it, through `part`'s first strip (one strip, a move, in the drawn pose).
func placed(_ point: FigureJoints.Point, by pose: FigurePose, part: FigurePart) -> (x: Double, y: Double) {
    guard let strip = pose.parts.first(where: { $0.part == part })?.strips.first else { return (.nan, .nan) }
    let box = part.artBox
    return strip.transform.apply(x: point.x - box.x, y: point.y - box.y)
}

func check() -> Int32 {
    // The mapping: the tiers' own values, the layout's slope, walk set C.
    for tier in 0..<5 {
        for slope in SlopeTier.allCases {
            let parameters = sceneParameters(slope: slope, bodyTier: tier)
            guard let walk = RigPoseSource.walk(for: request(parameters, time: nil)) else {
                expect(false, "walking maps to a walk")
                continue
            }
            expect(walk.spineCurvature == parameters.body.spineCurvature, "κ for tier \(tier)")
            expect(walk.strideScale == parameters.body.strideScale, "σ for tier \(tier)")
            expect(walk.headPitchDegrees == parameters.spirit.headPitchDegrees, "head pitch on \(slope)")
            expect(walk.footLift == parameters.spirit.footLift, "foot lift on \(slope)")
            expect(walk.cadenceScale == parameters.spirit.cadenceScale, "cadence on \(slope)")
            expect(walk.slopeDegrees == slope.degrees, "slope \(slope)")
            expect(walk.gait == WalkParameters.defaultGait && walk.gait == .c, "walk set C")
            expect(walk.loopSeconds == nil && walk.secondary, "the normal walk, secondary motion on")
        }
    }
    // The lab's rows are the spec's: the young body on a gentle Steady day is the rig's own default walk.
    let normal = RigPoseSource.walk(for: request(sceneParameters(), time: nil))
    expect(normal == WalkParameters(), "young, Steady, 5° is WalkParameters()")
    for posture in [Posture.standing, .running, .reading, .resting] {
        expect(RigPoseSource.walk(for: request(sceneParameters(posture: posture), time: 3)) == nil, "\(posture) keeps the drawn pose")
        expect(RigPoseSource().pose(for: request(sceneParameters(posture: posture), time: 3)) == RestPoseProvider.pose(slopeDegrees: SlopeTier.gentle.degrees),
               "\(posture) draws the rest pose")
    }
    // Clamping: out of range to the range, not finite to the level body's or Steady's.
    let wild = Spirit(eyeBrightness: 1, headPitchDegrees: 90, footLift: .nan, cadenceScale: 7)
    let odd = SceneParameters(
        slopeTier: .gentle, position: 0.5, projectedPosition: nil, weather: nil,
        body: BodyShape(spineCurvature: -1, strideScale: .infinity, backpackWeight: 0, usesCane: false), spirit: wild,
        posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: ""
    )
    if let walk = RigPoseSource.walk(for: FigurePoseRequest(parameters: odd, slopeDegrees: .nan, time: nil)) {
        expect(walk.spineCurvature == 0 && walk.strideScale == BodyShape.level.strideScale, "body clamped: \(walk.spineCurvature) \(walk.strideScale)")
        expect(walk.headPitchDegrees == 15 && walk.cadenceScale == 1.5, "spirit clamped")
        expect(walk.footLift == SceneConstants.Scene.SpiritByTier.steady.footLift && walk.slopeDegrees == 0, "not finite: the defaults")
    } else {
        expect(false, "an odd walking request still walks")
    }

    // Stills: the settled walk at the still phase, once per walk.
    let source = RigPoseSource()
    let gentle = request(sceneParameters(), time: nil)
    let still = source.pose(for: gentle)
    expect(still == FigureRig.settledPose(phase: RigPoseSource.stillPhase, parameters: WalkParameters(), stripTolerance: RigPoseSource.stripTolerance), "the still is the settled walk")
    expect(source.pose(for: gentle) == still, "the still is cached")
    expect(still.parts.count == 20 && Set(still.parts.map(\.part)) == Set(FigurePart.allCases), "every part once")

    // Moving: already walking at its first frame, never backwards, frames shared.
    let t0 = 800_000_000.0
    let first = source.pose(for: request(sceneParameters(), time: t0))
    let fromRest = FigureRig(parameters: WalkParameters(), stripTolerance: RigPoseSource.stripTolerance, time: t0).pose()
    expect(first != fromRest, "a new walk starts mid-walk, not from rest")
    let later = source.pose(for: request(sceneParameters(), time: t0 + 0.5))
    expect(later != first, "the walk moves")
    expect(source.pose(for: request(sceneParameters(), time: t0 + 0.25)) == later, "an earlier time gives the latest pose")
    expect(source.pose(for: request(sceneParameters(), time: t0 + 0.5)) == later, "the same time gives the same pose")
    // A replacing walk (a new body, spirit or slope) carries on at the phase the walk shown last had reached.
    func apart(_ a: Double, _ b: Double) -> Double {
        let d = abs(a - b).truncatingRemainder(dividingBy: 1)
        return min(d, 1 - d)
    }
    var replacing = RigPoseSource.Caches()
    let care = RigPoseSource.walk(for: request(sceneParameters(slope: .uphill, bodyTier: 2), time: nil))!
    _ = replacing.walkingPose(WalkParameters(), at: t0)
    _ = replacing.walkingPose(WalkParameters(), at: t0 + 0.4)
    let shown = replacing.walks.last!.phase(at: t0 + 0.4 + 1.0 / 30)
    let next = replacing.walkingPose(care, at: t0 + 0.4 + 1.0 / 30)
    let carried = replacing.walks.last!.phase(at: t0 + 0.4 + 1.0 / 30)
    expect(apart(shown, 0) > 0.2 && apart(carried, shown) < 0.01, "a new walk keeps the phase: \(shown) → \(carried)")
    var fresh = RigPoseSource.Walk(parameters: care, firstTime: t0 + 0.4 + 1.0 / 30)
    expect(next != fresh.pose(at: t0 + 0.4 + 1.0 / 30), "a new walk is not restarted at the contact pose")
    // A clock set back by more than a second starts the walk again where the figure was in its step.
    var setBack = RigPoseSource.Caches()
    _ = setBack.walkingPose(WalkParameters(), at: t0 + 60)
    _ = setBack.walkingPose(WalkParameters(), at: t0 + 60.5)
    let before = setBack.walks.last!.phase(at: t0 + 60.5)
    let back = setBack.walkingPose(WalkParameters(), at: t0)
    expect(apart(setBack.walks.last!.phase(at: t0), before) < 0.01, "the clock set back keeps the phase")
    expect(setBack.walkingPose(WalkParameters(), at: t0 + 1.0 / 30) != back, "the clock set back: moving at once")

    // A posture change (walking to the drawn pose) keeps the hip over the ground point and the drawn soles balanced on the
    // ground (FigureOrigin): the walk's still against the drawn pose, on every slope and body. Until 30 October 2026 the drawn
    // hip stood 43.25 px behind the walk's. Its height is the art's: the drawn hip stands 16–48 px lower than the walk's still
    // (RestPoseProvider).
    let soles = FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
    var drops: [Double] = []
    for slope in SlopeTier.allCases {
        let tangent = tan(slope.degrees * .pi / 180)
        for tier in 0..<5 {
            let walk = RigPoseSource.walk(for: request(sceneParameters(slope: slope, bodyTier: tier), time: nil))!
            var rig = FigureRig(parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
            rig.advance(to: (Double(FigureRig.warmUpCycles) + RigPoseSource.stillPhase) * walk.cycleDuration)
            let walkHip = rig.joints().hip
            let drawn = RigPoseSource().pose(for: request(sceneParameters(slope: slope, bodyTier: tier, posture: .standing), time: nil))
            let hip = placed(FigureOrigin.drawnHip, by: drawn, part: .torso)
            let ground = placed(soles, by: drawn, part: .shoeNear)
            expect(abs(walkHip.x) < 1e-9, "\(slope) tier \(tier): the walk's hip over its origin, \(walkHip.x)")
            expect(abs(hip.x - walkHip.x) <= 1, "\(slope) tier \(tier): the drawn hip at x \(hip.x), the walk's at \(walkHip.x)")
            expect(abs(ground.y + ground.x * tangent) < 1e-9, "\(slope) tier \(tier): the soles' line through the origin, \(ground)")
            drops.append(hip.y - walkHip.y)
        }
    }
    expect(drops.allSatisfy { $0 >= 0 && $0 <= 50 }, "the drawn hip's drop below the walk's still: \(drops)")
    print(String(format: "app-probe check: across a posture change the hip stays over the ground point; it drops %.1f–%.1f px",
                 drops.min() ?? 0, drops.max() ?? 0))

    var caches = RigPoseSource.Caches()
    for (index, slope) in [0.0, 5, 11, 18, 3, 7].enumerated() {
        _ = caches.walkingPose(WalkParameters(slopeDegrees: slope), at: t0 + Double(index))
        _ = caches.stillPose(WalkParameters(slopeDegrees: slope), phase: Double(index) / 6)
    }
    expect(caches.walks.count == RigPoseSource.rigCapacity, "rigs bounded: \(caches.walks.count)")
    expect(caches.walks.last?.parameters.slopeDegrees == 7, "most recent last")
    for phase in 0..<20 { _ = caches.stillPose(WalkParameters(), phase: Double(phase) / 20) }
    expect(caches.stills.count == RigPoseSource.stillCapacity, "stills bounded: \(caches.stills.count)")

    // The renderer's table and the rig's boxes are the same PSD.
    for part in FigurePart.allCases {
        expect(FigurePartArt.entry(part).box == part.artBox, "\(part) box")
    }
    // Placement: the origin on the ground point, upright.
    let placement = FigurePlacement(ground: CGPoint(x: 120, y: 300), heightPoints: 116.8, heightUnits: 1168)
    expect(close(placement.pointsPerUnit, 0.1, 1e-15), "points per unit")
    let head = placement.point(x: 0, y: -1168)
    expect(close(Double(head.x), 120) && close(Double(head.y), 183.2), "head straight above the ground point")
    let turn = RigAffine(a: 0.8, b: 0.6, c: -0.6, d: 0.8, tx: 12, ty: -7)
    let composed = turn.followed(by: placement.map)
    let step = turn.apply(x: 3, y: 4)
    let twice = placement.map.apply(x: step.x, y: step.y)
    let once = composed.apply(x: 3, y: 4)
    expect(close(twice.x, once.x) && close(twice.y, once.y), "composition")
    expect(close(FigurePlacement.reach(points: 0.5, under: composed), 5), "reach")
    // A part layer's bounds: the drawn pose's strips, ungrown, span exactly its bounds.
    let restStrips: [StripPose] = RestPoseProvider.pose.parts.flatMap(\.strips)
    if let bounds = FigurePlacement.bounds(of: restStrips, under: placement, reachPoints: 0) {
        let expected = placement.rect(FigurePartArt.restBounds)
        expect(close(Double(bounds.minX), Double(expected.minX)) && close(Double(bounds.maxY), Double(expected.maxY))
            && close(Double(bounds.width), Double(expected.width)) && close(Double(bounds.height), Double(expected.height)),
            "bounds \(bounds) vs \(expected)")
        let grown = FigurePlacement.bounds(of: restStrips, under: placement, reachPoints: 0.5)
        expect(grown.map { close(Double($0.minX), Double(bounds.minX) - 0.5) && close(Double($0.width), Double(bounds.width) + 1) } == true,
               "bounds grow by the reach")
    } else {
        expect(false, "the drawn pose has bounds")
    }
    expect(FigurePlacement.bounds(of: [], under: placement, reachPoints: 0.5) == nil, "no strips, no bounds")

    print(failures == 0 ? "app-probe check: all passed" : "app-probe check: \(failures) failed")
    return failures == 0 ? 0 : 1
}

// MARK: - measure

/// Points per PSD px on Home: a 402-pt iPhone (the scene 354 pt across inside its insets) and a 440-pt one.
let homeScales: [(name: String, k: Double)] = [("402 pt", 0.26 * 354 * 1.2 / 1168), ("440 pt", 0.26 * 388.9 * 1.2 / 1168)]

func measure() -> Int32 {
    let walks: [(String, WalkParameters)] = [
        ("young, Steady, 5°", WalkParameters()),
        ("level, Care, 11°", RigPoseSource.walk(for: request(sceneParameters(slope: .uphill, bodyTier: 2), time: nil))!),
        ("old, Recover, 18°", RigPoseSource.walk(for: request(sceneParameters(slope: .steep, bodyTier: 4), time: nil))!),
    ]
    print("Settled cycle at 30 fps; strips per pose, a pose's time (optimized), and the device pixels the strips' clips cover at")
    print("@3x on Home (the clip grown by 0.5 pt) over those of the parts' boxes: the overdraw the overlap costs.")
    for tolerance in [2.0, 3.0, 4.0] {
        for (name, walk) in walks {
            var rig = FigureRig(parameters: walk, stripTolerance: tolerance)
            let cycle = walk.cycleDuration
            rig.advance(to: Double(FigureRig.warmUpCycles) * cycle)
            var counts: [Int] = []
            var seconds = 0.0
            var covered = 0.0, boxes = 0.0
            let frames = Int((cycle * 30).rounded(.up))
            for frame in 0..<frames {
                rig.advance(to: (Double(FigureRig.warmUpCycles) + Double(frame) / 30 / cycle) * cycle)
                let clock = ContinuousClock()
                var pose: FigurePose?
                let elapsed = clock.measure { pose = rig.pose() }
                seconds += Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
                guard let pose else { continue }
                counts.append(pose.parts.reduce(0) { $0 + $1.strips.count })
                let k = homeScales[0].k * 3
                for part in pose.parts {
                    let box = part.part.artBox
                    boxes += box.width * box.height * k * k
                    for strip in part.strips {
                        let scale = strip.transform.linearScale
                        let reach = FigurePlacement.reach(points: 0.5 * 3, under: RigAffine(a: k * scale, b: 0, c: 0, d: k * scale, tx: 0, ty: 0))
                        let source = strip.source.expanded(by: reach)
                        covered += source.width * source.height * scale * scale * k * k
                    }
                }
            }
            let mean = Double(counts.reduce(0, +)) / Double(max(counts.count, 1))
            print(String(format: "  tolerance %.0f px  %-18@ strips %3d–%3d (mean %5.1f)  pose %.3f ms  clip area / box area %.2f",
                         tolerance, name as NSString, counts.min() ?? 0, counts.max() ?? 0, mean, seconds / Double(frames) * 1000, covered / boxes))
        }
    }
    return 0
}

// MARK: - export

func json(_ pose: FigurePose) -> [[String: Any]] {
    pose.parts.map { part in
        let strips: [[Double]] = part.strips.map { strip in
            let s = strip.source, m = strip.transform
            return [s.x, s.y, s.width, s.height, m.a, m.b, m.c, m.d, m.tx, m.ty].map { ($0 * 1e4).rounded() / 1e4 }
        }
        return ["part": part.part.rawValue, "strips": strips]
    }
}

func export(_ path: String, frames: Int) -> Int32 {
    let source = RigPoseSource()
    let parameters = sceneParameters()
    let t0 = 800_000_000.0
    let poses: [[[String: Any]]] = (0..<frames).map { frame in
        json(source.pose(for: request(parameters, time: t0 + Double(frame) / 30)))
    }
    let walk = RigPoseSource.walk(for: request(parameters, time: nil))!
    var stills: [String: Any] = [:]
    for phase in Set([0.0, 0.25, 0.5, 0.75, RigPoseSource.stillPhase]).sorted() {
        stills[String(format: "%.2f", phase)] = json(FigureRig.settledPose(phase: phase, parameters: walk, stripTolerance: RigPoseSource.stripTolerance))
    }
    let document: [String: Any] = [
        "state": "young body, Steady, gentle slope (5°), walk set C, strip tolerance \(RigPoseSource.stripTolerance) px",
        "slopeDegrees": parameters.slopeTier.degrees, "fps": 30, "stillPhase": RigPoseSource.stillPhase,
        "frames": poses, "stills": stills,
        "rest": json(RestPoseProvider.pose(slopeDegrees: parameters.slopeTier.degrees)),
    ]
    do {
        let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
        try data.write(to: URL(fileURLWithPath: path))
        print("app-probe export: \(frames) frames and \(stills.count) stills -> \(path) (\(data.count) bytes)")
        return 0
    } catch {
        print("app-probe export: \(error)")
        return 1
    }
}

// MARK: - main

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "check":
    exit(check())
case "measure":
    exit(measure())
case "export" where arguments.count >= 2:
    exit(export(arguments[1], frames: arguments.count >= 3 ? Int(arguments[2]) ?? 90 : 90))
default:
    print("usage: run.sh check | measure | export OUT.json [frames]")
    exit(2)
}
