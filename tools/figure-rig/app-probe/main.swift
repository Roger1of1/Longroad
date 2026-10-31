// The app's pure figure code off the Mac (built by run.sh beside it, in one module with SceneRendering's pure files).
//   check                     the adapter's mapping and caches, the placement maths; exits 1 on a failure
//   measure                   strips per pose and the time a pose takes, per strip tolerance, over a settled cycle
//   export OUT.json [frames]  the app's walk at 30 fps (Home's normal state) and its stills, for render_figure_walk.py
//   clips [--adaptive]        each bundled clip as the DEBUG preview plays it: strips per pose, a frame's time, the root's move
//   seated                    a seated pose's strips per part at several tolerances
//   export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT]
//                             the pose source playing actions at 30 fps, for render_figure_walk.py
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
        expect(RigPoseSource().pose(for: request(sceneParameters(posture: posture), time: 3)) == RestPoseProvider.pose, "\(posture) draws the rest pose")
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

    // Actions (31 October 2026): a request's actions are played by a stage within the strip budget; without them, as before.
    let actions = FigureActions(program: .clip("sit_down"), freezeAt: nil)
    let acting = RigPoseSource()
    func acted(_ posture: Posture = .walking, _ time: Double?, _ actions: FigureActions?) -> FigurePoseRequest {
        var r = request(sceneParameters(posture: posture), time: time)
        r.actions = actions
        return r
    }
    _ = acting.pose(for: acted(.walking, t0, actions))
    let seated = acting.pose(for: acted(.walking, t0 + 3.5, actions))
    var stage = FigureActionStage(program: .clip("sit_down"), parameters: WalkParameters(), states: FigureStates.bundled,
                                  stripTolerance: RigPoseSource.stripTolerance, time: t0)
    stage.advance(to: t0 + 3.5)
    var budget = RigPoseSource.stripBudget
    let staged = stage
    expect(seated == budget.pose { staged.pose(stripTolerance: $0) }, "actions: the stage's pose within the budget")
    expect(budget.isCoarse && seated.stripCount < 360, "a seated pose is cut coarser: \(seated.stripCount) strips")
    expect(seated != RigPoseSource().pose(for: request(sceneParameters(), time: t0 + 3.5)), "actions: not the walk")
    expect(acting.pose(for: acted(.walking, nil, actions)) == still, "actions: a still stays the walk's still")
    expect(acting.pose(for: acted(.standing, t0 + 4, actions)) != RestPoseProvider.pose, "actions on any posture")
    expect(FigurePoseSources.triggers == nil, "no product triggers until Roger decides")
    let triggered = RigPoseSource(triggers: .recommended)
    expect(triggered.pose(for: request(sceneParameters(posture: .standing), time: t0)) != RestPoseProvider.pose, "triggers: the stand plays")
    expect(triggered.pose(for: request(sceneParameters(posture: .standing), time: nil)) == RestPoseProvider.pose, "triggers: stills stay")
    expect(triggered.actions(for: request(sceneParameters(), time: t0)) == nil, "triggers: the walk stays the walk")
    // Attachments: the table's stand-ins, how a part's art is chosen, where it lies.
    let keys = Set(FigurePartArt.attachmentKeys)
    // (the eyes cut from her lid stroke; the hands tools/art_fill.py derives from hers, round 6; the hands' other shapes are copies)
    expect(keys == ["features@eyesHalf", "features@eyesClosed", "eye_hi@eyesHalf", "hand_near@open", "hand_near@fist", "hand_near@scratch",
                    "hand_near@hold", "hand_far@fist", "hand_far@scratch"], "attachments: \(keys)")
    let half = PartPose(part: .features, strips: [], attachment: "eyesHalf")
    expect(FigurePartArt.drawnAttachment(half, available: keys) == "features@eyesHalf", "an attachment with an image")
    expect(FigurePartArt.drawnAttachment(half, available: []) == nil, "an image that did not load: the part's own")
    expect(FigurePartArt.drawnAttachment(PartPose(part: .handNear, strips: [], attachment: "palm_up"), available: keys) == nil,
           "an attachment without an image: the part's own")
    expect(FigurePartArt.drawnAttachment(PartPose(part: .handNear, strips: [], attachment: "scratch"), available: keys) == "hand_near@scratch",
           "a derived hand")
    expect(FigurePartArt.drawnAttachment(PartPose(part: .eyeHighlight, strips: [], attachment: "none"), available: keys) == nil, "hidden")
    expect(FigurePartArt.imageRect(.features, attachment: "features@eyesHalf") == FigurePartArt.imageRect(.features), "rect in the part's box")
    expect(FigurePartArt.imageRect(.handNear, attachment: "features@eyesHalf") == FigurePartArt.imageRect(.handNear), "another part's key")
    expect(FigurePartArt.imageRect(.handNear, attachment: "hand_near@open") != FigurePartArt.imageRect(.handNear), "a hand in its own box")
    for key in keys {
        expect(FigurePartArt.attachment(key)?.isStandIn == true, "\(key) is a stand-in")
    }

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

// MARK: - clips

/// Every bundled clip as the app's DEBUG preview plays it (`FigureActionStage`, program `.clip`, one turn through its chain):
/// strips per pose at 30 fps and the time a frame takes (the stage's tick and its pose), at each tolerance; the walk for
/// comparison. With `--adaptive`, RigPoseSource's own tolerance rule instead.
func clipCosts(tolerances: [Double], adaptive: Bool) -> Int32 {
    let library = FigureClipLibrary.bundled
    let fps = 30.0
    print("Each clip as the DEBUG preview plays it (one turn: a seated clip sits down first and stands up after), 30 fps,")
    print("young, Steady, 5°. Strips per pose (mean, max), a frame's time (stage tick + pose, optimized, mean / max), net root move.")
    func run(_ program: FigureActionStage.Program, seconds: Double, tolerance: Double?) -> (mean: Double, max: Int, ms: Double, maxMs: Double, moved: Double) {
        let t0 = 800_000_000.0
        var stage = FigureActionStage(program: program, parameters: WalkParameters(), clips: library, states: FigureStates.bundled,
                                      stripTolerance: tolerance ?? RigPoseSource.stripTolerance, time: t0)
        var counts: [Int] = []
        var total = 0.0, worst = 0.0
        var budget = RigPoseSource.stripBudget
        let frames = Int((seconds * fps).rounded(.up))
        for frame in 1...frames {
            let clock = ContinuousClock()
            var pose: FigurePose?
            let elapsed = clock.measure {
                stage.advance(to: t0 + Double(frame) / fps)
                let now = stage
                pose = tolerance == nil ? budget.pose { now.pose(stripTolerance: $0) } : now.pose()
            }
            let s = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
            total += s
            worst = max(worst, s)
            if let pose { counts.append(pose.parts.reduce(0) { $0 + ($1.isHidden ? 0 : $1.strips.count) }) }
        }
        let mean = Double(counts.reduce(0, +)) / Double(max(counts.count, 1))
        return (mean, counts.max() ?? 0, total / Double(frames) * 1000, worst * 1000, stage.groundDistance)
    }
    for tolerance in adaptive ? [nil] : tolerances.map(Optional.some) {
        let label = tolerance.map { String(format: "tolerance %.0f px", $0) } ?? "adaptive"
        print("  \(label)")
        var walk = FigureRig(parameters: WalkParameters(), stripTolerance: tolerance ?? RigPoseSource.stripTolerance)
        var walkCounts: [Int] = []
        for frame in 0..<90 {
            walk.advance(to: 8 + Double(frame) / fps)
            walkCounts.append(walk.pose().parts.reduce(0) { $0 + $1.strips.count })
        }
        print(String(format: "    %-18@ strips %5.1f (max %3d)", "walk (FigureRig)" as NSString,
                     Double(walkCounts.reduce(0, +)) / Double(walkCounts.count), walkCounts.max() ?? 0))
        for name in library.names {
            guard let clip = library[name] else { continue }
            let seated = clip.entryPosture == .seated || name == "sit_down"
            let seconds = clip.duration + (seated ? 1.84 + 1.5 + 3.2 + 1.4 + 0.5 : 0) + (clip.loop.map { max(2.5, $0.end - $0.start) } ?? 0) + 0.6
            let r = run(.clip(name), seconds: seconds, tolerance: tolerance)
            print(String(format: "    %-18@ strips %5.1f (max %3d)  frame %.3f ms (max %.2f)  moved %+.1f px", name as NSString,
                         r.mean, r.max, r.ms, r.maxMs, r.moved))
        }
        let d = run(.director, seconds: 60, tolerance: tolerance)
        print(String(format: "    %-18@ strips %5.1f (max %3d)  frame %.3f ms (max %.2f)  60 s", "director tour" as NSString, d.mean, d.max, d.ms, d.maxMs))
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
        var entry: [String: Any] = ["part": part.part.rawValue, "strips": strips]
        if let attachment = part.attachment { entry["attachment"] = attachment }
        return entry
    }
}

/// The app's pose source playing actions (`FigurePoseRequest.actions`, as the DEBUG preview asks): Home's normal state at
/// 30 fps for `seconds`, for render_figure_walk.py (which draws attachments and skips hidden parts as the app does).
func exportActions(_ path: String, program: FigureActionStage.Program, seconds: Double, freezeAt: Double?) -> Int32 {
    let source = RigPoseSource()
    let parameters = sceneParameters()
    let t0 = 800_000_000.0
    let actions = FigureActions(program: program, freezeAt: freezeAt)
    let frames = Int((seconds * 30).rounded())
    let poses: [[[String: Any]]] = (0..<frames).map { frame in
        var r = request(parameters, time: t0 + Double(frame) / 30)
        r.actions = actions
        return json(source.pose(for: r))
    }
    let document: [String: Any] = [
        "state": "young body, Steady, gentle slope (5°), actions \(program), strip budget", "slopeDegrees": parameters.slopeTier.degrees,
        "fps": 30, "frames": poses,
    ]
    do {
        let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
        try data.write(to: URL(fileURLWithPath: path))
        print("app-probe export-actions: \(frames) frames -> \(path) (\(data.count) bytes)")
        return 0
    } catch {
        print("app-probe export-actions: \(error)")
        return 1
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
        "rest": json(RestPoseProvider.pose),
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
case "clips":
    exit(clipCosts(tolerances: [3, 4, 5, 6], adaptive: arguments.contains("--adaptive")))
case "trace" where arguments.count >= 3:
    let program: FigureActionStage.Program = arguments[1] == "director" ? .director : .clip(arguments[1])
    var stage = FigureActionStage(program: program, states: FigureStates.bundled, time: 0)
    let seconds = Double(arguments[2]) ?? 5
    for frame in 1...Int(seconds * 30) {
        stage.advance(to: Double(frame) / 30)
        guard frame % 3 == 0 else { continue }
        let p: FigureActionPlayer = stage.engineNow()
        let ground: Double = stage.groundDistance
        let at = FigureGround.point(along: ground, slopeDegrees: p.slopeDegrees)
        let j: FigureJoints = p.joints()
        let tops: String = p.playing.map { $0.clip }.joined(separator: "+")
        let a0 = (j.legs[0].ankle.x + at.x, j.legs[0].ankle.y + at.y)
        let a1 = (j.legs[1].ankle.x + at.x, j.legs[1].ankle.y + at.y)
        let head = String(format: "%6.2f %-9@ %-10@", Double(frame) / 30, "\(p.locomotion)" as NSString, (stage.directorState ?? "-") as NSString)
        let nums = String(format: " dist %7.1f ground %7.1f  ankle0 %7.1f %6.1f  ankle1 %7.1f %6.1f ", p.distance, ground, a0.0, a0.1, a1.0, a1.1)
        print(head + nums + tops)
    }
    exit(0)
case "seated":
    for tolerance in [3.0, 4, 6, 8, 10] {
        var stage = FigureActionStage(program: .clip("sit_idle"), stripTolerance: tolerance, time: 0)
        stage.advance(to: 3.5)
        let pose = stage.pose()
        let parts = pose.parts.filter { $0.strips.count > 1 }.map { "\($0.part.rawValue) \($0.strips.count)" }
        print("tolerance \(tolerance): \(pose.parts.reduce(0) { $0 + $1.strips.count }) strips; " + parts.joined(separator: ", "))
    }
    exit(0)
case "export-actions" where arguments.count >= 4:
    let program: FigureActionStage.Program = arguments[2] == "director" ? .director
        : arguments[2] == "triggers" ? .triggers(.recommended) : .clip(arguments[2])
    exit(exportActions(arguments[1], program: program, seconds: Double(arguments[3]) ?? 5,
                       freezeAt: arguments.count >= 5 ? Double(arguments[4]) : nil))
case "export" where arguments.count >= 2:
    exit(export(arguments[1], frames: arguments.count >= 3 ? Int(arguments[2]) ?? 90 : 90))
default:
    print("usage: run.sh check | measure | clips [--adaptive] | export OUT.json [frames] | export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT]")
    exit(2)
}
