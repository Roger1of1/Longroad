// The app's pure figure code off the Mac (built by run.sh beside it, in one module with SceneRendering's pure files).
//   check                     the adapter's mapping and caches, the stretch at a focus session's end, a walk changing body,
//                             spirit or slope (the blend), the placement maths, the Metal path's mesh frames against the strips
//                             and its art table; exits 1 on a failure
//   measure                   strips per pose and the time a pose takes, per strip tolerance, over a settled cycle; the stretch
//   export OUT.json [frames]  the app's walk at 30 fps (Home's normal state) and its stills, for render_figure_walk.py
//   export-walk OUT.json [--slope TIER] [--body ROW] [--rate HZ] [--seconds S] [--tolerance PX]
//                             walk set C for one slope tier and body row (Home's strips, or FigureRig's at PX), for
//                             check_figure_seams.py --specks-only
//   clips [--adaptive]        each bundled clip as the DEBUG preview plays it: strips per pose, a frame's time, the root's move
//   shimmer [OUT.json] [--rate HZ]
//                             the strip budget's tolerance switches and strip-count changes per clip at 30 fps (or HZ), how far a
//                             part's drawing moves from the tolerance alone, and the re-cut jump (the same pose drawn with the
//                             previous frame's tiles and with its own) for the walk, the stretch and the actions; OUT.json for
//                             tools/motion.js smooth --shimmer
//   seated                  a seated pose's strips per part at several tolerances
//   export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT]
//                             the pose source playing actions at 30 fps, for render_figure_walk.py
//   export-focus-end OUT.json Home at a focus session's end (reading, the stretch, the walk), for render_figure_action.py
//   export-clips OUT.json     the lab's three action scenes played by the Swift player, for render_figure_action.py
//   export-walk-change OUT.json [cut]
//                             Home's walk changing to an older body at 0.8 s, blended (or cut, as before 1 November 2026)
//   export-seated OUT.json [--rate HZ] [--from S] [--to S] [--legacy-budget]
//                             the sit chain within the strip budget (or the rule until 1 November 2026), for
//                             render_figure_pair.py
//   export-home OUT.json SCRIPT [--slope TIER] [--fps N] [--before] [--body ID] [--clip NAME] [--pick CLIP] [CELL] [FROM-TO ...]
//                             Release's figure through a posture script ("walking:3,standing:45"; "away:30" is the picture out of
//                             sight for 30 s, no frame asked for), as Home's clock asks it
//                             (the 4 November 2026 tables and manifest with --before; with --pick, every posture of clips
//                             picking that one clip, to look at a candidate pick over a hold), for render_figure_home.py;
//                             CELL: --band high|steady|low|drained, --level child|middle|old|none (the body follows it as
//                             Release picks it), --recovering, --seed N (Home opened N s later), --floor (decision 2's
//                             floor, Release's own since SceneRendering 3.26.0: no change; kept for older command lines)
//   export-cell OUT.json --posture P [--seconds S] [the same options]
//                             the same, Home opened on one posture for S seconds (default 30)
//   export-run OUT.json [--slope TIER] [--body ROW] [--seconds S] [--fps F] [--script walk-run-walk|run-stand-run]
//                             Release's running figure on Home (9 November 2026), or a script of postures, with Chinese
//                             captions, for render_figure_walk.py
import FigureRig
import Foundation
import SceneEngine
import VitalsCore

// MARK: - Scene parameters as the app's samples make them (SceneSamples lives in SceneRendering, which needs SwiftUI)

func sceneParameters(slope: SlopeTier = .steady, bodyTier: Int = 0, spirit: Spirit? = nil, posture: Posture = .walking) -> SceneParameters {
    let table = SceneConstants.Scene.Body.self
    let index = min(max(bodyTier, 0), table.spineCurvature.count - 1)
    let body = BodyShape(
        spineCurvature: table.spineCurvature[index], strideScale: table.strideScale[index],
        backpackWeight: table.backpackWeight[index], usesCane: index == table.spineCurvature.count - 1
    )
    let spirits: [SlopeTier: Spirit] = [
        .go: SceneConstants.Scene.SpiritByTier.go, .steady: SceneConstants.Scene.SpiritByTier.steady,
        .care: SceneConstants.Scene.SpiritByTier.care, .recover: SceneConstants.Scene.SpiritByTier.recover,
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

// MARK: - What Release played from 4 to 9 November 2026

/// The bundled manifest with reading drawn again (the PSD's still stride with its book), for the checks of what a drawn posture
/// does (the clock's hold, a blend from and into the drawn pose): since 9 November 2026 no posture of the bundled manifest draws.
let drawnReading: FigurePostures = {
    var manifest = FigurePostures.bundled
    manifest.figures["young"]?.postures["reading"] = .drawn
    return manifest
}()

/// What Release played from 4 to 9 November 2026 (SceneRendering 3.8.0–3.9.0): the manifest with reading and running drawn, and
/// the one standing table (picks every 20–40 s from every start and return, a quarter of them the breath itself). With no gap in
/// the frames this is that build's figure frame for frame (`export-home --before`).
let novemberFourth: (postures: FigurePostures, triggers: FigurePostureTriggers) = {
    var manifest = drawnReading
    manifest.figures["young"]?.postures["running"] = .drawn
    // (Its long-seat cue never played and went with the action pruning of 14 November 2026.)
    let table = FigureActionTriggers(
        idleWait: 20...40, idle: [.init("idle_breathe"), .init("look_around"), .init("nod"), .init("shift_weight")],
        cues: [.focusEnded: "stretch"]
    )
    return (manifest, .standing(table))
}()

/// The product's tables of the reference with no level at steady energy (`FigurePacks.product`, the young cell at rest): what the
/// probe's default parameters play (Steady's slope and spirit, no daily age, no workout).
let youngSteady: FigurePostureTriggers = FigurePacks.product.triggers(for: FigurePackCell(age: .young, energy: .steady))!
let youngSteadyStanding: FigureActionTriggers = youngSteady.table(for: "standing")!

// MARK: - Release's poses, digested

/// A digest of poses (FNV-1a over every part's name, attachment and strips' bits), to compare what Release draws before and
/// after a change: `release-poses`, against `tools/figure-rig/fixtures/release-poses.txt` in `check`.
struct PoseDigest {
    private(set) var value: UInt64 = 0xcbf2_9ce4_8422_2325

    mutating func add(_ bits: UInt64) {
        for k in 0..<8 {
            value ^= (bits >> (8 * UInt64(k))) & 0xff
            value = value &* 0x100_0000_01b3
        }
    }

    mutating func add(_ text: String) { for byte in text.utf8 { add(UInt64(byte)) } }

    mutating func add(_ pose: FigurePose) {
        add(UInt64(pose.parts.count))
        for part in pose.parts {
            add(part.part.rawValue)
            add(part.attachment ?? "-")
            add(UInt64(part.strips.count))
            for s in part.strips {
                for v in [s.source.x, s.source.y, s.source.width, s.source.height, s.transform.a, s.transform.b, s.transform.c,
                          s.transform.d, s.transform.tx, s.transform.ty] { add(v.bitPattern) }
            }
        }
    }

    var hex: String { String(format: "%016llx", value) }
}

/// What Release draws, as digests, each case on a fresh pose source as Release makes it (with its packs,
/// `FigurePoseSources.packs`; no posture changes within a case): every posture's still on three slopes and two bodies; every
/// posture moving for a second; the walk for three seconds on two bodies and slopes; the stretch at a focus session's end and
/// the walk after it; a walk changing body. The same code gives the same digests on the same platform (Linux: libm's last bits
/// differ from the Mac's).
func releasePoses() -> [String] {
    let t0 = 1_000.0
    var lines: [String] = []
    func run(_ name: String, _ body: (RigPoseSource, inout PoseDigest) -> Void) {
        var digest = PoseDigest()
        body(RigPoseSource(packs: FigurePoseSources.packs), &digest)
        lines.append("\(name) \(digest.hex)")
    }
    for posture in Posture.allCases {
        run("still \(posture.rawValue)") { source, d in
            for slope in [SlopeTier.go, .steady, .care] {
                for tier in [0, 2] { d.add(source.pose(for: request(sceneParameters(slope: slope, bodyTier: tier, posture: posture), time: nil))) }
            }
        }
        run("moving \(posture.rawValue)") { source, d in
            for frame in 0..<30 { d.add(source.pose(for: request(sceneParameters(posture: posture), time: t0 + Double(frame) / 30))) }
        }
    }
    for (slope, tier) in [(SlopeTier.steady, 0), (.care, 2)] {
        run("walk \(slope) body \(tier)") { source, d in
            for frame in 0..<90 { d.add(source.pose(for: request(sceneParameters(slope: slope, bodyTier: tier), time: t0 + Double(frame) / 30))) }
        }
    }
    run("focus end, stretch and walk") { source, d in
        for frame in 0..<210 {
            var r = request(sceneParameters(), time: t0 + Double(frame) / 30)
            r.focusEnd = t0 + 0.5
            d.add(source.pose(for: r))
        }
    }
    run("walk changing body") { source, d in
        for frame in 0..<60 {
            d.add(source.pose(for: request(sceneParameters(bodyTier: frame < 20 ? 0 : 2), time: t0 + Double(frame) / 30)))
        }
    }
    // Home opened on a standing, resting or reading figure (9 and 10 November 2026): the breath, or the sit-down and the seat
    // (reading: the book up), then the posture's table's first pick (standing a look at 4 s, resting its small nod at 6 s; reading,
    // which has no first wait, its first nod over the page at 36 s).
    for (posture, seconds) in [(Posture.standing, 20), (.resting, 20), (.reading, 45)] {
        run("home \(posture.rawValue) \(seconds) s") { source, d in
            for frame in 0..<(seconds * 30) { d.add(source.pose(for: request(sceneParameters(posture: posture), time: t0 + Double(frame) / 30))) }
        }
    }
    lines += releasePosesByAge(t0: t0)
    return lines
}

/// The cases of `releasePoses()` on the other painted bodies and days (20 November 2026, the outside review's F-6: until then every
/// case was the reference's on a day with no level, so the grown-up's coat, the older man's stick and face, the child day's pack
/// and every walk's stops could change with no digest moving). On a day of each level, as Release draws it (`HomeCell`: the
/// level's body, `HomeCell.body(level:)`, and its cell of the packs): the grown-up (`middle`) and the older man (`old`), each
/// posture's still on three slopes and two body tiers and a second of it moving, and Home opened standing for 20 s, resting for
/// 20 s and reading for 45 s; the child day on the reference (its gait and its pack: `bounce_toes` among the picks), standing for
/// 20 s and walking for 3 s; and a minute of the drained walk with its stops on each age's body (the young figure's `deep_breath`
/// stops, the grown-up's `hand_on_back`, the older man's `cane_rest` pauses and his sits on the ground).
func releasePosesByAge(t0: Double) -> [String] {
    var lines: [String] = []
    func record(_ name: String, figure: FigureBody, _ body: (RigPoseSource, inout PoseDigest) -> Void) {
        var digest = PoseDigest()
        body(RigPoseSource(packs: FigurePoseSources.packs, body: figure), &digest)
        lines.append("\(name) \(digest.hex)")
    }
    for level in [FigureAgeLevel.middle, .old] {
        let figure: FigureBody = HomeCell.body(level: level)
        let cell = HomeCell(level: level)
        for posture in Posture.allCases {
            record("\(level.rawValue) still \(posture.rawValue)", figure: figure) { source, d in
                for slope in [SlopeTier.go, .steady, .care] {
                    for tier in [0, 2] {
                        d.add(source.pose(for: request(cell.parameters(sceneParameters(slope: slope, bodyTier: tier, posture: posture)), time: nil)))
                    }
                }
            }
            record("\(level.rawValue) moving \(posture.rawValue)", figure: figure) { source, d in
                for frame in 0..<30 {
                    d.add(source.pose(for: request(cell.parameters(sceneParameters(posture: posture)), time: t0 + Double(frame) / 30)))
                }
            }
        }
        for (posture, seconds) in [(Posture.standing, 20), (.resting, 20), (.reading, 45)] {
            record("\(level.rawValue) home \(posture.rawValue) \(seconds) s", figure: figure) { source, d in
                for frame in 0..<(seconds * 30) {
                    d.add(source.pose(for: request(cell.parameters(sceneParameters(posture: posture)), time: t0 + Double(frame) / 30)))
                }
            }
        }
    }
    let child = HomeCell(level: .child)
    record("child home standing 20 s", figure: .reference) { source, d in
        for frame in 0..<600 {
            d.add(source.pose(for: request(child.parameters(sceneParameters(posture: .standing)), time: t0 + Double(frame) / 30)))
            releasePosesSeen["child home standing 20 s", default: []].formUnion(stageTops(source))
        }
    }
    record("child walk 3 s", figure: .reference) { source, d in
        for frame in 0..<90 { d.add(source.pose(for: request(child.parameters(sceneParameters()), time: t0 + Double(frame) / 30))) }
    }
    for level in [FigureAgeLevel?.none, .middle, .old] {
        let figure: FigureBody = level.map { HomeCell.body(level: $0) } ?? .reference
        let cell = HomeCell(band: .drained, level: level)
        let name = "walk stops \(level?.rawValue ?? "young") drained 60 s"
        record(name, figure: figure) { source, d in
            for frame in 0..<1_800 {
                d.add(source.pose(for: request(cell.parameters(sceneParameters()), time: t0 + Double(frame) / 30)))
                let drawn = drawnNow(source)
                releasePosesSeen[name, default: []].formUnion([drawn.kind] + drawn.clips)
            }
        }
    }
    return lines
}

/// What the cases of `releasePosesByAge` drew, by case: a walk's stops' kinds (`stand`, `seat`) and clips (`drawnNow`), the child
/// day's picks (`stageTops`); `checkReleasePoses` holds each case to the stop or pick it is there to pin.
nonisolated(unsafe) var releasePosesSeen: [String: Set<String>] = [:]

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

/// A TEST-ONLY body's table (`App/Debug/FigureBodies`, which only the app's Debug configuration bundles), from the repository
/// (run.sh runs the probe there).
func debugBodyURL(_ id: String) -> URL {
    URL(fileURLWithPath: "App/Debug/FigureBodies").appendingPathComponent(FigureBody.resourceName(id) + ".json")
}

/// A body's table from the repository: a TEST-ONLY body's (`debugBodyURL`), else a shipping body's in FigureRig's resources.
func bodyURL(_ id: String) -> URL {
    id.hasPrefix("test_") ? debugBodyURL(id)
        : URL(fileURLWithPath: "Sources/FigureRig/Resources").appendingPathComponent(FigureBody.resourceName(id) + ".json")
}

/// Where a body's images are: App/Debug/FigureBodies for a TEST-ONLY body, SceneRendering's resources for one that ships.
func bodyImageFolder(_ id: String) -> URL {
    URL(fileURLWithPath: id.hasPrefix("test_") ? "App/Debug/FigureBodies" : "Sources/SceneRendering/Resources")
}

/// A PNG's size from its header, or nil.
func pngSize(_ url: URL) -> (width: Int, height: Int)? {
    guard let data = try? Data(contentsOf: url), data.count > 24 else { return nil }
    let bytes = [UInt8](data.prefix(24))
    func word(_ at: Int) -> Int { bytes[at..<at + 4].reduce(0) { $0 << 8 | Int($1) } }
    return (word(16), word(20))
}

/// Another body through the app's pose source (`RigPoseSource(body:)`, as `-DVFigureBody` draws it): walking, standing with its
/// picks and the drawn pose, every part one of the body's own images (`PartPose.image`), whose file `build_figure_parts.py` cut at
/// the size the renderer draws it in (`FigurePartArt.bodyImagePixels`); and the reference still the reference.
func checkBodies() {
    for id in ["test_elder", "test_child", "old", "middle"] {
        guard let body = try? FigureBody.load(contentsOf: bodyURL(id)) else {
            expect(false, "\(id): its table reads")
            continue
        }
        let source = RigPoseSource(packs: FigurePoseSources.packs, body: body)
        let keys = Set(body.imageKeys)
        var poses: [FigurePose] = []
        for (posture, from) in [(Posture.walking, 0.0), (.standing, 3.0), (.reading, 12.0), (.resting, 20.0)] {
            for frame in 0..<60 {
                poses.append(source.pose(for: request(sceneParameters(posture: posture), time: 900_000 + from + Double(frame) / 30)))
            }
        }
        poses.append(source.pose(for: request(sceneParameters(posture: .walking), time: nil)))
        poses.append(FigurePose.drawn(slopeDegrees: 5, body: body))
        let named = poses.allSatisfy { pose in !pose.parts.isEmpty && pose.parts.allSatisfy { $0.image.map(keys.contains) ?? false } }
        expect(named, "\(id): every part of its poses is one of its own images")
        expect(poses.allSatisfy { $0.parts.allSatisfy { $0.strips.allSatisfy { $0.transform.tx.isFinite && $0.transform.ty.isFinite } } },
               "\(id): finite strips")
        // A long coat's skirt (the grown-up): drawn in every pose, over the near leg and under the pelvis, or, once it is squeezed to a band on
        // the ground (the seat), right over the pelvis, so the two overlap and no seam shows the trousers behind them.
        if keys.contains("skirt") {
            let ordered = poses.allSatisfy { pose in
                let images = pose.parts.compactMap(\.image)
                guard let skirt = images.firstIndex(of: "skirt"), let thigh = images.firstIndex(of: "thigh_near"),
                      let pelvis = images.firstIndex(of: "pelvis") else { return false }
                return thigh < skirt && (skirt < pelvis || skirt == pelvis + 1)
            }
            expect(ordered, "\(id): the skirt in every pose, over the near thigh and under the pelvis (or right over it seated)")
        }
        // Its walk is its own: the older, middle or the child's beat, on its legs.
        let walk = source.walkParameters(for: request(sceneParameters(), time: 1))
        expect(walk.gait == body.gait && walk.gait != WalkParameters.defaultGait, "\(id): walks its own walk")
        var sized = 0
        for key in keys {
            let url = bodyImageFolder(id).appendingPathComponent(FigureBody.imageResource(id, key) + ".png")
            let pixels = FigurePartArt.bodyImagePixels(box: body.imageBox(key)!)
            guard let size = pngSize(url) else {
                expect(false, "\(id): no image for \(key)")
                continue
            }
            if size.width == pixels.width && size.height == pixels.height { sized += 1 }
        }
        expect(sized == keys.count, "\(id): \(sized) of \(keys.count) images at the renderer's size")
        print("app-probe check: \(id): \(poses.count) poses in its own \(keys.count) images, \(poses[0].parts.count) slots drawn")
    }
    expect(FigurePoseSources.source(for: .reference) as AnyObject === FigurePoseSources.current as AnyObject, "the reference's source is Release's")
    // A body's image grid is the rule the reference's table was cut by (build_figure_parts.py's `scaled_grid`).
    for part in FigurePart.allCases {
        let entry = FigurePartArt.entry(part)
        expect(FigurePartArt.bodyImagePixels(box: entry.box) == entry.image && FigurePartArt.bodyImageRect(box: entry.box) == FigurePartArt.imageRect(part),
               "\(part): the body image grid is the reference's")
    }
}

func check() -> Int32 {
    checkBodies()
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
            // The drained walk's floor (F-7, approved on 20 November 2026): SceneEngine's Recover vector (-8 degrees, 0.4) is
            // drawn at RigPoseSource.tiredFloor; every other spirit passes through unchanged.
            let floor = RigPoseSource.tiredFloor
            expect(walk.headPitchDegrees == max(parameters.spirit.headPitchDegrees, floor.headPitchDegrees), "head pitch on \(slope)")
            expect(walk.footLift == max(parameters.spirit.footLift, floor.footLift), "foot lift on \(slope)")
            expect(walk.cadenceScale == parameters.spirit.cadenceScale, "cadence on \(slope)")
            expect(walk.slopeDegrees == slope.degrees, "slope \(slope)")
            expect(walk.gait == WalkParameters.defaultGait && walk.gait == .c, "walk set C")
            expect(walk.loopSeconds == nil && walk.secondary, "the normal walk, secondary motion on")
        }
    }
    // The lab's rows are the spec's: the young body on a Steady day is the rig's own default walk, on Steady's slope (flat since
    // SceneEngine 3.14.0; the rig's default is the lab's 5 degrees).
    let normal = RigPoseSource.walk(for: request(sceneParameters(), time: nil))
    expect(normal == WalkParameters(slopeDegrees: SlopeTier.steady.degrees), "young, Steady is WalkParameters() on Steady's slope")
    for posture in [Posture.standing, .reading, .resting] {
        expect(RigPoseSource.walk(for: request(sceneParameters(posture: posture), time: 3)) == nil, "\(posture) does not walk")
        let drawnPlan: Bool = RigPoseSource().plan(for: request(sceneParameters(posture: posture), time: 3)) == .drawn
        let drawsRest: Bool = RigPoseSource().pose(for: request(sceneParameters(posture: posture), time: 3)) == RestPoseProvider.pose(slopeDegrees: SlopeTier.steady.degrees)
        expect(drawsRest == drawnPlan, "\(posture) draws the rest pose exactly when the manifest says drawn")
    }
    expect(RigPoseSource().plan(for: request(sceneParameters(posture: .standing), time: 3)) != .drawn, "standing breathes (4 November 2026)")
    for posture in Posture.allCases {
        expect(RigPoseSource().plan(for: request(sceneParameters(posture: posture), time: 3)) != .drawn, "\(posture) moves (9 November 2026)")
    }
    expect(RigPoseSource.walk(for: request(sceneParameters(posture: .running), time: 3)) == nil, "running runs: it is not the walk (9 November 2026; checkRun)")
    // Clamping: out of range to the range, not finite to the level body's or Steady's.
    let wild = Spirit(eyeBrightness: 1, headPitchDegrees: 90, footLift: .nan, cadenceScale: 7)
    let odd = SceneParameters(
        slopeTier: .steady, position: 0.5, projectedPosition: nil, weather: nil,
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
    let steady = request(sceneParameters(), time: nil)
    let still = source.pose(for: steady)
    let steadyWalk = WalkParameters(slopeDegrees: SlopeTier.steady.degrees)
    expect(still == FigureRig.settledPose(phase: RigPoseSource.stillPhase, parameters: steadyWalk, stripTolerance: RigPoseSource.stripTolerance), "the still is the settled walk")
    expect(source.pose(for: steady) == still, "the still is cached")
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
    let care = RigPoseSource.walk(for: request(sceneParameters(slope: .care, bodyTier: 2), time: nil))!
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
    // (RestPoseProvider) on level ground and uphill, and up to 54 px on Go's downhill (since 2 December 2026), where the walk's
    // steps are shorter and its still's hip higher (the shortest stride's build, tier 4).
    let soles = FigureJoints.Point(x: FigurePartArt.groundX, y: FigurePartArt.groundY)
    var drops: [Double] = []
    for slope in SlopeTier.allCases {
        let tangent = tan(slope.degrees * .pi / 180)
        for tier in 0..<5 {
            let walk = RigPoseSource.walk(for: request(sceneParameters(slope: slope, bodyTier: tier), time: nil))!
            var rig = FigureRig(parameters: walk, stripTolerance: RigPoseSource.stripTolerance)
            rig.advance(to: (Double(FigureRig.warmUpCycles) + RigPoseSource.stillPhase) * walk.cycleDuration)
            let walkHip = rig.joints().hip
            let drawn = RigPoseSource(postures: drawnReading).pose(for: request(sceneParameters(slope: slope, bodyTier: tier, posture: .reading), time: nil))
            let hip = placed(FigureOrigin.drawnHip, by: drawn, part: .torso)
            let ground = placed(soles, by: drawn, part: .shoeNear)
            expect(abs(walkHip.x) < 1e-9, "\(slope) tier \(tier): the walk's hip over its origin, \(walkHip.x)")
            expect(abs(hip.x - walkHip.x) <= 1, "\(slope) tier \(tier): the drawn hip at x \(hip.x), the walk's at \(walkHip.x)")
            expect(abs(ground.y + ground.x * tangent) < 1e-9, "\(slope) tier \(tier): the soles' line through the origin, \(ground)")
            drops.append(hip.y - walkHip.y)
        }
    }
    expect(drops.allSatisfy { $0 >= 0 && $0 <= 55 }, "the drawn hip's drop below the walk's still: \(drops)")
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
    var stage = FigureActionStage(program: .clip("sit_down"), parameters: WalkParameters(slopeDegrees: SlopeTier.steady.degrees),
                                  states: FigureStates.bundled, stripTolerance: RigPoseSource.stripTolerance, time: t0)
    var budget = RigPoseSource.stripBudget
    budget.advance(&stage, to: t0 + 3.5)
    expect(seated == stage.pose(stripTolerance: budget.tolerance), "actions: the stage's pose within the budget")
    expect(budget.isCoarse && seated.stripCount < 360, "a seated pose is cut coarser: \(seated.stripCount) strips")
    expect(seated != RigPoseSource().pose(for: request(sceneParameters(), time: t0 + 3.5)), "actions: not the walk")
    expect(acting.pose(for: acted(.walking, nil, actions)) == still, "actions: a still stays the walk's still")
    let drawn = RestPoseProvider.pose(slopeDegrees: SlopeTier.steady.degrees)
    expect(acting.pose(for: acted(.standing, t0 + 4, actions)) != drawn, "actions on any posture")
    // A preview plays over the stretch after a focus session too: from the preview's first request, as without the session.
    var ended = acted(.walking, t0 + 3.5, actions)
    ended.focusEnd = t0 + 2
    let previewed = RigPoseSource()
    _ = previewed.pose(for: acted(.walking, t0, actions))
    expect(previewed.pose(for: ended) == seated, "actions: a preview plays over the stretch")
    expect(FigurePoseSources.packs == .product, "the product's packs are the action pruning's (Roger, 14 November 2026)")
    let triggered = RigPoseSource(packs: .product)
    expect(triggered.pose(for: request(sceneParameters(posture: .standing), time: t0)) != drawn, "triggers: the stand breathes")
    expect(triggered.pose(for: request(sceneParameters(posture: .standing), time: nil)) == RigPoseSource().pose(for: request(sceneParameters(posture: .standing), time: nil)),
           "triggers: stills stay the posture's still")
    expect(triggered.actions(for: request(sceneParameters(posture: .standing), time: t0)) == nil, "triggers: no actions, the posture plays")
    expect(triggered.actions(for: request(sceneParameters(), time: t0)) == nil, "triggers: the walk stays the walk")
    // Each posture of clips plays its cell's own table (9, 10 and 14 November 2026): standing the standing picks; resting and
    // reading, seated on the ground, their own of clips that keep the seat. The probe's default parameters are the young cell at
    // steady energy.
    for posture in [Posture.standing, .resting, .reading] {
        let asked = request(sceneParameters(posture: posture), time: t0)
        expect(triggered.cell(asked) == FigurePackCell(age: .young, energy: .steady), "packs: the default parameters' cell")
        if case .posture(_, let staged) = triggered.source(for: asked), case .posture(_, let table) = staged.program {
            expect(table == youngSteady.table(for: posture.rawValue), "packs: \(posture)'s stage plays its cell's table")
        } else {
            expect(false, "packs: \(posture) plays a posture's stage")
        }
    }
    expect(triggered.source(for: request(sceneParameters(posture: .standing), time: t0)).kind
           != triggered.source(for: request(sceneParameters(posture: .reading), time: t0)).kind,
           "triggers: standing and reading are different stages (reading sits on the ground)")
    // The cell follows the spirit drawn (the uphill slope's Care is low: tired) and the day's age on the body drawn.
    let tired = request(sceneParameters(slope: .care, posture: .standing), time: t0)
    expect(triggered.cell(tired) == FigurePackCell(age: .young, energy: .low), "packs: the Care spirit is the tired column")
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
    checkStretch()
    checkWalkChanges()
    checkRun()
    checkReleasePoses()
    checkPostures()
    checkMeshPoses()
    checkHold()
    checkEnergy()
    checkPictures()
    checkHomeAlive()
    checkPicture()
    checkLivingShadow()

    print(failures == 0 ? "app-probe check: all passed" : "app-probe check: \(failures) failed")
    return failures == 0 ? 0 : 1
}

/// Release draws what it drew before the postures manifest (3 November 2026): every case of `releasePoses()` against the
/// digests the code before it gave (`tools/figure-rig/fixtures/release-poses.txt`, from `9028b540` on Linux).
func checkReleasePoses() {
    let path = ProcessInfo.processInfo.environment["RELEASE_POSES"] ?? "tools/figure-rig/fixtures/release-poses.txt"
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
        expect(false, "release poses: no \(path)")
        return
    }
    let want = text.split(separator: "\n").map(String.init).filter { !$0.hasPrefix("#") && !$0.isEmpty }
    let got = releasePoses()
    expect(want == got, "release poses differ from \(path): \(zip(want, got).filter { $0 != $1 }.map { "\($0.1) (was \($0.0))" })")
    print("release poses: \(got.count) cases \(want == got ? "as before" : "CHANGED")")
    // The cases that pin a walk's stops and the child day's pack must hold them (20 November 2026): a change of seeds or tables
    // that moved them out of the minute would leave those digests pinning a plain walk.
    let wanted: [(String, [String])] = [
        ("child home standing 20 s", ["bounce_toes"]), ("walk stops young drained 60 s", ["stand", "deep_breath"]),
        ("walk stops middle drained 60 s", ["stand", "hand_on_back"]), ("walk stops old drained 60 s", ["stand", "cane_rest", "seat"]),
    ]
    for (name, things) in wanted {
        let seen: Set<String> = releasePosesSeen[name] ?? []
        expect(things.allSatisfy(seen.contains), "release poses: \(name) draws \(seen.sorted()), not all of \(things)")
    }
    let drawn: [String] = wanted.map { "\($0.0): \((releasePosesSeen[$0.0] ?? []).sorted().joined(separator: ", "))" }
    print("release poses drew " + drawn.joined(separator: "; "))
}

/// The drawn hip's point of the torso in figure space (PSD px), through the strip that holds it.
func torsoCentre(_ pose: FigurePose) -> (x: Double, y: Double) {
    placed(FigureOrigin.drawnHip, by: pose, part: .torso)
}

/// Postures by data and their changes: the drawn pose and the walk blend instead of cutting; a posture of clips (a hand-built
/// manifest over the bundled sit chain) sits down, holds, stands up before the walk takes over; its still is the clip's; the
/// stretch's hand-over found ahead gives the same frames.
func checkPostures() {
    let t0 = 2_000.0, fps = 30.0
    func largestStep(_ source: RigPoseSource, _ postures: [(Posture, Int)]) -> (step: Double, frames: [FigurePose]) {
        var frames: [FigurePose] = []
        var k = 0
        for (posture, count) in postures {
            for _ in 0..<count {
                frames.append(source.pose(for: request(sceneParameters(posture: posture), time: t0 + Double(k) / fps)))
                k += 1
            }
        }
        var step = 0.0
        for (a, b) in zip(frames, frames.dropFirst()) {
            let p = torsoCentre(a), q = torsoCentre(b)
            step = max(step, hypot(q.x - p.x, q.y - p.y))
        }
        return (step, frames)
    }
    // The drawn pose and the walk: blended, the torso moves no more in a frame than the walk moves it (reading drawn, as until
    // 9 November 2026: no posture of the bundled manifest draws any more).
    let walkOnly = largestStep(RigPoseSource(), [(.walking, 60)]).step
    let cut = largestStep(RigPoseSource(postures: drawnReading, blendsPostures: false), [(.walking, 30), (.reading, 30), (.walking, 30)]).step
    let blend = largestStep(RigPoseSource(postures: drawnReading), [(.walking, 30), (.reading, 30), (.walking, 30)]).step
    print(String(format: "posture change walk -> drawn -> walk: torso's largest step %.1f px cut, %.1f px blended (the walk's own %.1f)", cut, blend, walkOnly))
    expect(cut > 2 * walkOnly, "the cut jumps (\(cut) px)")
    expect(blend <= walkOnly * 1.5 + 1, "blended, the torso moves at most about as the walk moves it (\(blend) px)")

    // A posture of clips: reading sits down (sit_down, then sit_idle held), and stands up (stand_up) before the walk.
    let clips = FigurePostures.Clips(enter: "sit_down", hold: "sit_idle", exit: "stand_up", stillClip: "sit_idle", stillAt: 1)
    var manifest = FigurePostures.builtIn
    manifest.figures["young"]?.postures["reading"] = .clips(clips)
    manifest = manifest.checked(against: .bundled)
    expect(manifest.plan("reading") == .clips(clips), "the bundled sit chain makes a reading posture")
    let seated = RigPoseSource(postures: manifest)
    let run = largestStep(seated, [(.walking, 30), (.reading, 240), (.walking, 240)])
    let still = request(sceneParameters(posture: .reading), time: nil)
    let standing = FigureActionPlayer.still(of: FigureClipLibrary.bundled["sit_idle"]!, at: 1, parameters: RigPoseSource.parameters(for: still),
                                            stripTolerance: RigPoseSource.stripTolerance).pose
    expect(seated.pose(for: still) == standing, "the reading still is sit_idle's at 1 s")
    let drawn = RigPoseSource(postures: drawnReading).pose(for: request(sceneParameters(posture: .reading), time: t0))
    let sitting = run.frames[30 + 200]
    expect(torsoCentre(sitting).y > torsoCentre(drawn).y + 40, "seated, the torso is lower than the drawn stand's (\(torsoCentre(sitting).y) vs \(torsoCentre(drawn).y))")
    // Leaving: the walk shows only after stand_up (about 2 s), so 0.5 s into walking the figure is still rising.
    let rising = run.frames[270 + 15], walking = run.frames.last!
    expect(torsoCentre(rising).y > torsoCentre(walking).y + 20, "0.5 s after the walk is asked for the figure is still standing up")
    print(String(format: "posture of clips walk -> reading (sit_down, sit_idle) -> walk (stand_up first): torso's largest step %.1f px", run.step))
    expect(run.step < 40, "no frame jumps the torso by more than the sit chain moves it (\(run.step) px)")

    checkStanding()
    checkGroundSit()
    checkWalkStops()
    checkPackWiring()
    checkCalm()

    // The stretch's hand-over found ahead (off the main thread in the app) gives the same frames as one found on its first frame.
    let walk = RigPoseSource.parameters(for: request(sceneParameters(), time: t0)), clip = FigureActionClips.stretch!
    let ahead = RigPoseSource(), late = RigPoseSource(stretch: clip)
    ahead.prepareHandover(walk, clip: clip)
    expect(ahead.knowsHandover(walk, clip: clip), "the hand-over is kept")
    var same = true
    for frame in 0..<150 {
        var r = request(sceneParameters(), time: t0 + Double(frame) / fps)
        r.focusEnd = t0 + 0.2
        same = same && ahead.pose(for: r) == late.pose(for: r)
    }
    expect(same, "the hand-over found ahead or late gives the same frames")
    // A hand-over kept is no longer marked as being found, from the background or from the synchronous fallback, so one evicted
    // from the cache (it keeps four) is found off the main thread again instead of on it at a session's end.
    var marks = RigPoseSource.Caches()
    let found = RigPoseSource.Handover(elapsed: 3.5, phase: 0.5)
    let walks: [WalkParameters] = (0..<5).map { WalkParameters(slopeDegrees: Double($0)) }
    for w in walks.prefix(4) {
        expect(marks.needsHandover(w, clip: clip), "a new walk's hand-over is to be found")
        expect(!marks.needsHandover(w, clip: clip), "and is then being found")
        marks.remember(found, w, clip: clip)
    }
    expect(marks.preparing.isEmpty, "found: no longer being found")
    marks.remember(found, walks[4], clip: clip)   // the synchronous fallback, for a walk never marked
    expect(!marks.handovers.contains { $0.parameters == walks[0] }, "the first walk's hand-over evicted")
    expect(marks.needsHandover(walks[0], clip: clip), "an evicted hand-over is found in the background again")
}

/// The clips on top of the standing stage's tracks (the stage the source drew last).
func stageTops(_ source: RigPoseSource) -> [String] {
    source.caches.withLock { c -> [String] in
        guard let staged = c.stages.last else { return [] }
        let playing = staged.stage.engine.playing
        return FigureClip.Track.allCases.compactMap { track in playing.last { $0.track == track }?.clip }
    }
}

/// The standing figure as Release plays it (4 November 2026): the breath held, the trigger table's picks over it. Walking, then
/// standing for `standing` frames, then walking again for `after` frames, at 30 fps from `t0`; the picks with the time they
/// started (seconds after standing began), every frame's pose, and whether the walk is drawn alone at the end.
func standingRun(_ source: RigPoseSource, t0: Double = 2_000, standing: Int = 1800, after: Int = 120)
    -> (frames: [FigurePose], picks: [(Double, String)], walkingAtEnd: Bool, joints: [FigureJoints]) {
    var frames: [FigurePose] = [], picks: [(Double, String)] = [], last: [String] = [], joints: [FigureJoints] = []
    var k = 0
    for (posture, count) in [(Posture.walking, 30), (.standing, standing), (.walking, after)] {
        for _ in 0..<count {
            frames.append(source.pose(for: request(sceneParameters(posture: posture), time: t0 + Double(k) / 30)))
            if posture == .standing {
                let tops = stageTops(source)
                for name in tops where !last.contains(name) && name != "idle_breathe" { picks.append((Double(k - 30) / 30, name)) }
                last = tops
                // The stage's skeleton once the change's blend is over.
                if k >= 30 + 30, let j = source.caches.withLock({ $0.stages.last?.stage.engineNow().joints() }) { joints.append(j) }
            }
            k += 1
        }
    }
    let walking: Bool = source.caches.withLock { c in c.transition == nil && c.shown?.source.kind == .walk }
    return (frames, picks, walking, joints)
}

/// Standing breathes and plays the trigger table (Roger, 4 November 2026): it blends in from the walk and out to it with no
/// frame moving the torso further than the walk moves it; for the table's shortest wait it is the breath alone; picks come
/// after whole waits, only the table's idle clips; leaving it, the walk is drawn alone within a second and a half; and with
/// the UI tests' pin the figure stops at the breath's first frame.
func checkStanding() {
    func largestStep(_ frames: [FigurePose]) -> Double {
        zip(frames, frames.dropFirst()).map { a, b in
            let p = torsoCentre(a), q = torsoCentre(b)
            return hypot(q.x - p.x, q.y - p.y)
        }.max() ?? 0
    }
    var walkFrames: [FigurePose] = []
    let walker = RigPoseSource()
    for k in 0..<60 { walkFrames.append(walker.pose(for: request(sceneParameters(), time: 2_000 + Double(k) / 30))) }
    let walkStep = largestStep(walkFrames)
    let table = youngSteadyStanding, product = FigurePacks.product
    let firstWait = table.firstWait ?? table.idleWait
    for seconds in [60, 180] {
        let run = standingRun(RigPoseSource(packs: product), standing: seconds * 30)
        let quiet = standingRun(RigPoseSource(packs: nil), standing: seconds * 30)
        let step = largestStep(run.frames)
        print(String(format: "standing %d s with the table: picks %@; torso's largest step %.1f px (the walk's own %.1f)", seconds,
                     run.picks.map { String(format: "%@ at %.1f s", $0.1, $0.0) }.joined(separator: ", "), step, walkStep))
        expect(step <= 1.5 * walkStep + 1, "standing: no frame jumps the torso (\(step) px, the walk's \(walkStep))")
        // The change's half-second blend, then the breath alone for the first wait's shortest.
        let alone = 30 + Int(((0.5 + firstWait.lowerBound) * 30).rounded(.down))
        expect(Array(run.frames[30..<alone]) == Array(quiet.frames[30..<alone]), "standing: the breath alone until the first wait's shortest")
        expect(run.picks.allSatisfy { p in table.idle.contains { $0.clip == p.1 } }, "standing: only the table's idle clips")
        if let first = run.picks.first {
            // (The stride stops on a planted foot first, 13 November 2026: up to about 1.6 s.)
            expect(first.0 >= firstWait.lowerBound && first.0 <= 1.6 + firstWait.upperBound + 0.2,
                   "standing: the first pick after a first wait, after the stop (\(first.0) s)")
        }
        for (a, b) in zip(run.picks, run.picks.dropFirst()) {
            expect(b.0 - a.0 >= table.idleWait.lowerBound, "standing: a whole wait between picks (\(a.0) s, \(b.0) s)")
        }
        expect(run.walkingAtEnd && quiet.walkingAtEnd, "standing: the walk alone 4 s after it is asked for (a beat, a step, the blend)")
        if seconds == 180 { expect(run.picks.count >= 6, "standing: picks within three minutes (\(run.picks.count))") }
    }
    // The hand-overs between the breath and the picks: no joint's velocity jumps more than the picks' own do, played alone from
    // the stand (each through its own fade in and out).
    let long = standingRun(RigPoseSource(packs: product), standing: 180 * 30, after: 0)
    let together = motionPeaks(long.joints, dt: 1.0 / 30)
    var alone = (step: 0.0, velocityJump: 0.0)
    let parameters = RigPoseSource.parameters(for: request(sceneParameters(posture: .standing), time: 0))
    for name in ["idle_breathe"] + table.idle.map(\.clip) {
        var stage = FigureActionStage(program: .clip(name), parameters: parameters, stripTolerance: RigPoseSource.stripTolerance, time: 0)
        var joints: [FigureJoints] = []
        let clip = FigureClipLibrary.bundled[name]!
        for frame in 1...Int(((clip.duration + 3 + (clip.loop.map { max(2.5, $0.end - $0.start) } ?? 0)) * 30).rounded()) {
            stage.advance(to: Double(frame) / 30)
            joints.append(stage.engineNow().joints())
        }
        let peaks = motionPeaks(joints, dt: 1.0 / 30)
        alone = (max(alone.step, peaks.step), max(alone.velocityJump, peaks.velocityJump))
    }
    print(String(format: "standing 180 s at 30 fps: a joint's largest step %.1f px, velocity jump %.0f px/s (the picks alone from the stand: %.1f px, %.0f px/s)",
                 together.step, together.velocityJump, alone.step, alone.velocityJump))
    expect(together.velocityJump <= 1.25 * alone.velocityJump + 30, "standing: the hand-overs jump no more than the picks themselves")
    // Leaving mid-pick: find a pick, ask for the walk half a second into it.
    let probe = standingRun(RigPoseSource(packs: product), standing: 180 * 30, after: 0)
    if let pick = probe.picks.first {
        let into = Int(((pick.0 + 0.5) * 30).rounded())
        let cut = standingRun(RigPoseSource(packs: product), standing: into, after: 120)
        expect(cut.walkingAtEnd, "standing: a pick (\(pick.1)) is cut when the walk is asked for: walking 4 s later")
        expect(largestStep(cut.frames) <= 1.5 * walkStep + 1, "standing: cutting the pick jumps nothing (\(largestStep(cut.frames)) px)")
    } else {
        expect(false, "standing: no pick in three minutes")
    }
}

// MARK: - Sitting on the ground (9 November 2026)

/// The book SceneRendering draws in the far hand while the figure reads (`WatercolorArt.bookGrip`, `bookSize`, `bookReach`,
/// `bookTilt` and `FigureDrawing.bookCorners`, equal to these numbers): the cover's corners (lower left, lower right, upper right,
/// upper left) in figure space through the far hand's strip that holds the grip. `scale`: the book's size over the reference's,
/// as `WatercolorFigure` draws it on a body, the body's height over the reference's (`bookScale`, `FigureBodyFit.fit(of:).height`;
/// `bookScale(_:)`); until 20 November 2026 (the outside review's F-20) this copy drew every body's book at the reference's size.
func bookCorners(_ pose: FigurePose, scale: Double = 1) -> [(x: Double, y: Double)]? {
    let size = (w: 150.0 * scale, h: 110.0 * scale), reach = (x: 0.55, y: 0.05), tilt = -30.0
    guard let hand = pose.parts.first(where: { $0.part == .handFar }), !hand.strips.isEmpty else { return nil }
    // the grip in shares of the hand's drawn box (the reference's hand is 101 x 109, the grip at 50, 55)
    let box = (w: hand.strips.map { $0.source.x + $0.source.width }.max() ?? 0, h: hand.strips.map { $0.source.y + $0.source.height }.max() ?? 0)
    let grip = (x: box.w * 50.0 / 101, y: box.h * 55.0 / 109)
    guard let strip = hand.strips.first(where: { $0.source.contains(x: grip.x, y: grip.y) }) ?? hand.strips.first else { return nil }
    let left = grip.x - size.w * reach.x, right = grip.x + size.w * (1 - reach.x)
    let bottom = grip.y + size.h * reach.y, top = bottom - size.h
    let corners = [(left, bottom), (right, bottom), (right, top), (left, top)]
    // turned about the grip so that its lower edge lies at `tilt` on the page (WatercolorArt.bookTilt, FigureDrawing.bookTurn)
    let a = strip.transform.apply(x: corners[0].0, y: corners[0].1), b = strip.transform.apply(x: corners[1].0, y: corners[1].1)
    let turn = (tilt - atan2(b.y - a.y, b.x - a.x) * 180 / Double.pi) * Double.pi / 180
    return corners.map { corner in
        let dx = corner.0 - grip.x, dy = corner.1 - grip.y
        return strip.transform.apply(x: grip.x + dx * cos(turn) - dy * sin(turn), y: grip.y + dx * sin(turn) + dy * cos(turn))
    }
}

/// The book's size on `body` over the reference's, as `WatercolorFigure` draws it (`bookScale`): 1 for the reference.
func bookScale(_ body: FigureBody) -> Double {
    body.isReference ? 1 : FigureBodyFit.fit(of: body).height
}

/// Resting and reading on the ground as Release plays them (the bundled manifest, the trigger tables on), on every slope tier:
/// walk, rest 12 s (sit down on the ground, rest), read 16 s, walk 7 s. The hips rest on the ground at their own x and the feet
/// stay planted while seated, through the seated tables' picks too (resting's first small nod falls in these 12 s); resting and
/// reading change over without standing up; leaving for the walk the figure stands up first; no frame moves the torso much
/// further than the walk does; the book is held in front of the chest over the knees, its top towards the face, below the head.
/// Then Home opened on a resting and on a reading figure for 100 s: only its posture's table's picks play, the first small one
/// soon after the seat is reached (resting), the seat holding throughout.
func checkGroundSit() {
    for slope in SlopeTier.allCases {
        let source = RigPoseSource(packs: FigurePoseSources.packs)
        let t0 = 5_000.0, tangent = tan(slope.degrees * .pi / 180)
        var frames: [FigurePose] = [], seen: [String] = [], gestures: Set<String> = [], k = 0
        var hipLow = Double.infinity, hipHigh = -Double.infinity, slip = 0.0, feet: [FigureJoints.Point]? = nil
        var bookLow = Double.infinity, bookAboveKnee = Double.infinity, bookAhead = Double.infinity, bookBelowHead = Double.infinity
        var tiltLow = Double.infinity, tiltHigh = -Double.infinity
        for (posture, seconds) in [(Posture.walking, 1.0), (.resting, 14), (.reading, 16), (.walking, 12)] {
            // The walk at Steady (the tier's spirit would make a tired walk stop on the way, `checkWalkStops`), the seat at the
            // tier's own.
            let spirit: Spirit? = posture == .walking ? SceneConstants.Scene.SpiritByTier.steady : nil
            for _ in 0..<Int(seconds * 30) {
                let pose = source.pose(for: request(sceneParameters(slope: slope, spirit: spirit, posture: posture), time: t0 + Double(k) / 30))
                frames.append(pose)
                // The posture's own chain on the body track, and the table's picks over it (gestures).
                let playing: [FigureActionPlayer.Playing] = source.caches.withLock { $0.stages.last?.stage.engine.playing ?? [] }
                if let body = playing.last(where: { $0.track == .body })?.clip, seen.last != body, !seen.suffix(2).contains(body) { seen.append(body) }
                for p in playing where p.track == .gesture { gestures.insert(p.clip) }
                let t = Double(k) / 30
                k += 1
                // Seated holds: from 5 s (the sit down done) to the end of reading, the stage's joints (figure space, y down).
                guard t >= 7, t < 31, let joints = source.caches.withLock({ $0.stages.last?.stage.engineNow().joints() }) else { continue }
                let height = -joints.hip.x * tangent - joints.hip.y
                hipLow = min(hipLow, height)
                hipHigh = max(hipHigh, height)
                let ankles = joints.legs.map(\.ankle)
                if let feet { slip = max(slip, zip(ankles, feet).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0) } else { feet = ankles }
                // The book while the figure reads and holds it up (from 2.5 s after reading begins), in the pose's figure space
                // (the stage's pose is placed on its ground offset, its joints are not: compare against the pose's own torso).
                guard t >= 17.5, let corners = bookCorners(pose), let ground = source.caches.withLock({ $0.stages.last?.stage.groundDistance }) else { continue }
                let shift = (x: ground * cos(slope.degrees * .pi / 180), y: -ground * sin(slope.degrees * .pi / 180))
                let knee = joints.legs.map { $0.knee.y + shift.y }.min()!
                let bottom = corners.map(\.y).max()!, top = corners.map(\.y).min()!
                bookLow = min(bookLow, -bottom)
                bookAboveKnee = min(bookAboveKnee, knee - bottom)
                bookAhead = min(bookAhead, corners.map(\.x).min()! - (joints.hip.x + shift.x))
                bookBelowHead = min(bookBelowHead, top - (joints.headBase.y + shift.y))
                let a = corners[0], b = corners[1]
                let tilt = atan2(-(b.y - a.y), b.x - a.x) * 180 / .pi
                tiltLow = min(tiltLow, tilt)
                tiltHigh = max(tiltHigh, tilt)
            }
        }
        let torsoStep = zip(frames, frames.dropFirst()).map { a, b in
            let p = torsoCentre(a), q = torsoCentre(b)
            return hypot(q.x - p.x, q.y - p.y)
        }.max() ?? 0
        let walking: Bool = source.caches.withLock { c in c.transition == nil && c.shown?.source.kind == .walk }
        let seated = 0.31 * 240
        print(String(format: "ground sit %@ (%.0f°): %@; hip %.2f…%.2f px above the ground (%.1f seated), feet slip %.2f px; torso's largest step %.1f px; book: its lowest corner %.0f px up, %.0f px over the knees, %.0f px ahead of the hip, %.0f px below the head base, tilted %.1f…%.1f°",
                     slope.rawValue, slope.degrees, seen.joined(separator: " > "), hipLow, hipHigh, seated, slip, torsoStep,
                     bookLow, bookAboveKnee, bookAhead, bookBelowHead, tiltLow, tiltHigh))
        expect(seen == ["sit_ground_down", "sit_ground_idle", "read_ground_idle", "sit_ground_up"],
               "ground sit \(slope): sits down, rests, reads without standing up between, stands up before the walk: \(seen)")
        // (The seat plays the tier's spirit's cell: tired on the uphill and steep tiers.)
        var seatedPicks: Set<String> = []
        for energy in FigureEnergy.allCases {
            let cell = FigurePacks.product.triggers(for: FigurePackCell(age: .young, energy: energy))!
            seatedPicks.formUnion(cell.table(for: "resting")!.clips + cell.table(for: "reading")!.clips)
        }
        expect(gestures.isSubset(of: seatedPicks) && gestures.contains("seat_deep_breath"),
               "ground sit \(slope): over the seat only the seated tables' gestures, resting's first deep breath among them: \(gestures.sorted())")
        expect(hipLow > seated - 0.6 && hipHigh < seated + 0.6, "ground sit \(slope): the hips on the ground at their own x (\(hipLow)…\(hipHigh) px)")
        expect(slip < 0.5, "ground sit \(slope): the feet planted while seated (\(slip) px)")
        expect(torsoStep < 30, "ground sit \(slope): no frame jumps the torso (\(torsoStep) px)")
        expect(walking, "ground sit \(slope): walking again 12 s after it is asked for (stands up, a beat, a step)")
        // (14 November 2026: the book a reader holds, held closer to the chest and higher than the old tick: 82 px ahead of the hip, 20 to 63 px over the knees, 56 to 62 px under the head base.
        // Since the picks lane hung it 0.12 lower in the chest's space, for the gaze on every body: 68 px ahead of the hip, 98 px under the head base, 27 px over the knees on the
        // flat to 15 px under their top on the steep slope, where the knees rise to the book: the allowance over the knees moved from 12 px to -25 px)
        expect(bookAboveKnee > -25 && bookAhead > 50 && bookBelowHead > 40, "ground sit \(slope): the book held at the knees, in front, below the head")
        expect(tiltLow > 5 && tiltHigh < 45, "ground sit \(slope): the book's top towards the face (\(tiltLow)…\(tiltHigh)°)")
    }
    for (posture, table) in [(Posture.resting, youngSteady.table(for: "resting")!), (.reading, youngSteady.table(for: "reading")!)] {
        let source = RigPoseSource(packs: FigurePoseSources.packs)
        let t0 = 6_000.0, tangent = tan(SlopeTier.steady.degrees * .pi / 180)
        var picks: [(Double, String)] = [], last: Set<String> = [], settledAt: Double? = nil
        var hipLow = Double.infinity, hipHigh = -Double.infinity, slip = 0.0, feet: [FigureJoints.Point]? = nil
        var faceStep = 0.0, lastFace: (x: Double, y: Double)? = nil
        guard case .clips(let clips) = source.plan(for: request(sceneParameters(posture: posture), time: t0)) else {
            expect(false, "seated picks: \(posture) plays clips")
            continue
        }
        for k in 0..<3000 {
            let t = Double(k) / 30
            let pose = source.pose(for: request(sceneParameters(posture: posture), time: t0 + t))
            let playing: [FigureActionPlayer.Playing] = source.caches.withLock { $0.stages.last?.stage.engine.playing ?? [] }
            if settledAt == nil, playing.count == 1, playing[0].clip == clips.hold, playing[0].held { settledAt = t }
            let now = Set(playing.filter { $0.track == .gesture }.map(\.clip))
            for name in now.subtracting(last).sorted() { picks.append((t, name)) }
            last = now
            guard let settled = settledAt, t >= settled, let joints = source.caches.withLock({ $0.stages.last?.stage.engineNow().joints() }) else { continue }
            let height = -joints.hip.x * tangent - joints.hip.y
            hipLow = min(hipLow, height)
            hipHigh = max(hipHigh, height)
            let ankles = joints.legs.map(\.ankle)
            if let feet { slip = max(slip, zip(ankles, feet).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0) } else { feet = ankles }
            if let part = pose.parts.first(where: { $0.part == .face }), let strip = part.strips.first {
                let c = strip.transform.apply(x: strip.source.x + strip.source.width / 2, y: strip.source.y + strip.source.height / 2)
                if let lastFace { faceStep = max(faceStep, hypot(c.x - lastFace.x, c.y - lastFace.y)) }
                lastFace = c
            }
        }
        let seated = 0.31 * 240
        print(String(format: "seated picks, Home opened %@ for 100 s: settled at %.1f s; picks %@; hip %.2f…%.2f px above the ground, feet slip %.2f px; the face's largest step %.1f px",
                     posture.rawValue, settledAt ?? .nan, picks.map { String(format: "%@ at %.1f s", $0.1, $0.0) }.joined(separator: ", "),
                     hipLow, hipHigh, slip, faceStep))
        expect(picks.allSatisfy { p in table.idle.contains { $0.clip == p.1 } }, "seated picks \(posture): only its table's (\(picks))")
        expect(hipLow > seated - 0.6 && hipHigh < seated + 0.6 && slip < 0.5, "seated picks \(posture): the seat holds through the picks (hips \(hipLow)…\(hipHigh) px, feet \(slip) px)")
        expect(faceStep <= 20, "seated picks \(posture): no pop of the face (\(faceStep) px in a frame)")
        for (a, b) in zip(picks, picks.dropFirst()) {
            expect(b.0 - a.0 >= table.idleWait.lowerBound, "seated picks \(posture): a whole wait between picks (\(a.0) s, \(b.0) s)")
            expect(a.1 != b.1 || table.idle.count < 2, "seated picks \(posture): never the same gesture twice in a row (\(a.1) at \(a.0) s and \(b.0) s)")
        }
        guard let settled = settledAt else {
            expect(false, "seated picks \(posture): the figure settles in its hold")
            continue
        }
        if let first = table.firstWait {
            expect(picks.first.map { $0.0 - settled >= first.lowerBound && $0.0 - settled <= first.upperBound + 0.2 } == true,
                   "seated picks \(posture): the first within the first wait of settling (\(picks.first.map { $0.0 - settled } ?? .nan) s)")
            expect(picks.count >= 3, "seated picks \(posture): picks within 100 s (\(picks.count))")
        } else {
            expect(picks.first.map { $0.0 - settled >= table.idleWait.lowerBound } ?? true, "seated picks \(posture): no first wait, a rare pick")
            expect(picks.count >= 1 && picks.count <= 3, "seated picks \(posture): now and then (\(picks.count) in 100 s)")
        }
    }
}

// MARK: - The walk's stops (14 November 2026, the action pruning)

/// `parameters` with the day's age `level` (`SceneParameters.figureAge`) and the energy reading of `band` (a prediction, so no
/// check-in's tell is cued).
func withCell(_ parameters: SceneParameters, level: FigureAgeLevel?, band: SpiritBand) -> SceneParameters {
    SceneParameters(
        slopeTier: parameters.slopeTier, position: parameters.position, projectedPosition: parameters.projectedPosition,
        weather: parameters.weather, body: parameters.body, spirit: band.spirit, posture: parameters.posture,
        keyframePhase: parameters.keyframePhase, sketch: parameters.sketch, figureOpacity: parameters.figureOpacity,
        subtitle: parameters.subtitle, ageLine: parameters.ageLine, sceneVersion: parameters.sceneVersion,
        spiritReading: SpiritReading(source: .predicted, band: band), figureAge: level, recovering: parameters.recovering
    )
}

/// Release's walk on each body, fine and tired, for two minutes from Home showing it (`walkRun`): what the source drew at every
/// frame (the walk, a stand stop or a seat), and the stage's clips.
func walkRun(_ source: RigPoseSource, level: FigureAgeLevel?, band: SpiritBand, seconds: Double = 120, t0: Double = 9_000,
             travels: Bool = false) -> (drawn: [String], clips: Set<String>, poses: [FigurePose], seated: Double) {
    var drawn: [String] = [], clips: Set<String> = [], poses: [FigurePose] = [], seatFrames = 0
    for k in 0..<Int(seconds * 30) {
        var asked = request(withCell(sceneParameters(), level: level, band: band), time: t0 + Double(k) / 30)
        asked.travels = travels
        poses.append(source.pose(for: asked))
        let kind: String = source.caches.withLock { c -> String in
            guard let shown = c.shown?.source else { return "none" }
            switch shown {
            case .walk: return "walk"
            case .drawn: return "drawn"
            case .posture(_, let actions):
                if case .posture(let clips, _) = actions.program { return clips.enter == nil ? "stand" : "seat" }
                return "stage"
            }
        }
        if drawn.last != kind { drawn.append(kind) }
        if kind == "seat" { seatFrames += 1 }
        for name in stageTops(source) { clips.insert(name) }
    }
    return (drawn, clips, poses, Double(seatFrames) / (seconds * 30))
}

/// The walk's stops as Release plays them: the reference walks on when fine and stops for a deep breath when tired; the
/// grown-up stops (his hand on his back once lane A's clip is bundled); the older man pauses on his cane and sits down on the
/// ground, getting up before he walks on; the same seconds give the same poses on a fresh source (seeded by the second the walk
/// began showing); never while a focus session's walk moves him; and the drained older man sits more than the fine one.
func checkWalkStops() {
    let fine = walkRun(RigPoseSource(packs: .product), level: nil, band: .steady)
    expect(fine.drawn == ["walk"], "walk stops: the reference at steady walks on (\(fine.drawn))")
    let tired = walkRun(RigPoseSource(packs: .product), level: nil, band: .drained)
    expect(tired.drawn.contains("stand") && !tired.drawn.contains("seat") && tired.clips.contains("deep_breath"),
           "walk stops: the drained reference stops for a deep breath (\(tired.drawn), \(tired.clips.sorted()))")
    guard let old = try? FigureBody.load(contentsOf: bodyURL("old")), let middle = try? FigureBody.load(contentsOf: bodyURL("middle")) else {
        expect(false, "walk stops: the older man's and the grown-up's tables read")
        return
    }
    let grownUp = walkRun(RigPoseSource(packs: .product, body: middle), level: .middle, band: .low)
    expect(grownUp.drawn.contains("stand") && !grownUp.drawn.contains("seat"), "walk stops: the grown-up stops and stands (\(grownUp.drawn))")
    var shares: [SpiritBand: Double] = [:]
    for band in [SpiritBand.steady, .drained] {
        let run = walkRun(RigPoseSource(packs: .product, body: old), level: .old, band: band, seconds: 300)
        expect(run.drawn.contains("seat") && run.clips.isSuperset(of: ["sit_ground_down", "sit_ground_idle"]),
               "walk stops: the older man at \(band) sits on the ground (\(run.drawn), \(run.clips.sorted()))")
        expect(run.clips.contains("sit_ground_up"), "walk stops: he gets up before he walks on (\(run.clips.sorted()))")
        // The same seconds on a fresh source: the same poses (the schedule is seeded by the second the walk began showing).
        let again = walkRun(RigPoseSource(packs: .product, body: old), level: .old, band: band, seconds: 300)
        expect(again.poses == run.poses, "walk stops: reproducible at \(band)")
        shares[band] = run.seated
    }
    print(String(format: "walk stops: the older man seated %.0f %% of five minutes at steady, %.0f %% drained",
                 100 * (shares[.steady] ?? 0), 100 * (shares[.drained] ?? 0)))
    expect((shares[.drained] ?? 0) > 1.5 * (shares[.steady] ?? 1), "walk stops: drained sits more (\(shares))")
    // A focus session's walk that moves him: never a stop.
    let travelling = walkRun(RigPoseSource(packs: .product, body: old), level: .old, band: .drained, travels: true)
    expect(travelling.drawn == ["walk"], "walk stops: none while a session's walk moves him (\(travelling.drawn))")
}

/// Lane A's pieces wired by the packs (14 November 2026): the tired column's stages blink heavily and the fine column's normally,
/// switched on the stage drawn when the band crosses, not by a new stage; the reference walks the child day's walk on a child
/// day and C with no level or on another day; another body its own walk.
func checkPackWiring() {
    let source = RigPoseSource(packs: .product)
    func profile() -> FigureActionPlayer.BlinkProfile? { source.caches.withLock { $0.stages.last?.stage.blinkProfile } }
    let t0 = 11_000.0
    for k in 0..<60 { _ = source.pose(for: request(withCell(sceneParameters(posture: .standing), level: nil, band: .steady), time: t0 + Double(k) / 30)) }
    expect(profile() == .normal, "wiring: steady blinks normally (\(String(describing: profile())))")
    let stages: Int = source.caches.withLock { $0.stages.count }
    for k in 60..<120 { _ = source.pose(for: request(withCell(sceneParameters(posture: .standing), level: nil, band: .low), time: t0 + Double(k) / 30)) }
    expect(profile() == .heavy, "wiring: low blinks heavily (\(String(describing: profile())))")
    expect(source.caches.withLock { $0.stages.count } == stages, "wiring: the same stage takes the heavy blinks")
    for k in 120..<180 { _ = source.pose(for: request(withCell(sceneParameters(posture: .standing), level: nil, band: .high), time: t0 + Double(k) / 30)) }
    expect(profile() == .normal, "wiring: high blinks normally again")
    expect(RigPoseSource(packs: nil).blinkProfile(request(withCell(sceneParameters(), level: nil, band: .drained), time: t0)) == .normal,
           "wiring: without packs, normal blinks")
    // The walks.
    let reference = RigPoseSource(packs: .product)
    let child = reference.walkParameters(for: request(withCell(sceneParameters(), level: .child, band: .steady), time: t0))
    let none = reference.walkParameters(for: request(withCell(sceneParameters(), level: nil, band: .steady), time: t0))
    let middleDay = reference.walkParameters(for: request(withCell(sceneParameters(), level: .middle, band: .steady), time: t0))
    expect(child.gait == .childDay && none.gait == WalkParameters.defaultGait && middleDay.gait == WalkParameters.defaultGait,
           "wiring: the reference walks childDay on a child day, C otherwise")
    if let old = try? FigureBody.load(contentsOf: bodyURL("old")) {
        let walk = RigPoseSource(packs: .product, body: old).walkParameters(for: request(withCell(sceneParameters(), level: .child, band: .steady), time: t0))
        expect(walk.gait == old.gait, "wiring: the older man walks his own walk whatever the level")
    }
    // A child day's walk moves on the child day's beat (a cycle of 1.00 s, C's 1.08).
    expect(abs(child.cycleDuration - none.cycleDuration) > 0.01, "wiring: the child day's beat differs from C's (\(child.cycleDuration), \(none.cycleDuration))")
    print(String(format: "pack wiring: heavy blinks on the tired column, normal on the fine; the child day walks a %.2f s cycle (C %.2f s)",
                 child.cycleDuration, none.cycleDuration))
}

// MARK: - export-alive, measure-alive: the figure as Release plays it through Home's postures (4 November 2026)

/// The figure-alive notes' script: walking, standing (the breath, the trigger table's picks), resting (since 9 November 2026 the
/// sit-down on the ground and the seat), walking again; seconds each.
let aliveScript: [(Posture, Double)] = [(.walking, 3), (.standing, 64), (.resting, 8), (.walking, 4)]

/// The sit-on-the-ground notes' script (9 November 2026): walking, resting (sit down on the ground, rest), reading (the book comes
/// up from the resting seat, read), walking again (stand up first); seconds each.
let sitScript: [(Posture, Double)] = [(.walking, 3), (.resting, 20), (.reading, 30), (.walking, 6)]

/// The one-take tour through every posture (9 November 2026, the scarf-and-hair notes, docs/research/2026-11-09-scarf-hair.md):
/// walking, standing (the breath and a pick), resting on the hillside, reading, running, walking again; seconds each.
let tourScript: [(Posture, Double)] = [(.walking, 4), (.standing, 30), (.resting, 22), (.reading, 24), (.running, 9), (.walking, 6)]

/// export-alive's named scripts (`--script NAME`; the default is `alive`).
let aliveScripts: [String: [(Posture, Double)]] = ["alive": aliveScript, "sit": sitScript, "tour": tourScript]

/// Release's pose source (`RigPoseSource(packs: FigurePoseSources.packs)`) asked every frame at `fps` through `script`, as
/// Home's clock asks it, on `slope`; every frame's time, posture, the clips on the stage it drew (the standing figure's picks, a
/// posture's clips) and whether the book is drawn (reading, `WatercolorFigureStyle.holdsBook`); the poses of the frames inside
/// `windows` (seconds from the start), for tools/watercolor-art/render_figure_alive.py.
func exportAlive(_ path: String, fps: Double, script: [(Posture, Double)], windows: [ClosedRange<Double>], slope: SlopeTier = .steady,
                 what: String = "export-alive", body: FigureBody = .reference) -> Int32 {
    let source = body.isReference ? RigPoseSource(packs: FigurePoseSources.packs) : RigPoseSource(packs: FigurePoseSources.packs, body: body)
    let t0 = 800_000_000.0
    var frames: [[String: Any]] = []
    var picks: [String] = []
    var k = 0, last: [String] = []
    for (posture, seconds) in script {
        for _ in 0..<Int((seconds * fps).rounded()) {
            let t = Double(k) / fps
            let pose = source.pose(for: request(sceneParameters(slope: slope, posture: posture), time: t0 + t))
            let tops = source.caches.withLock { c -> Bool in c.shown?.source.kind == .walk && c.transition == nil } ? [] : stageTops(source)
            for name in tops where !last.contains(name) && name != "idle_breathe" { picks.append(String(format: "%@ at %.2f s", name, t)) }
            last = tops
            var frame: [String: Any] = ["t": (t * 1e4).rounded() / 1e4, "posture": posture.rawValue, "clips": tops,
                                        "book": posture == .reading && source.postures.readingHoldsBook()]
            if windows.contains(where: { $0.contains(t) }) { frame["pose"] = json(pose) }
            frames.append(frame)
            k += 1
        }
    }
    print("app-probe \(what): clips started \(picks.joined(separator: ", "))")
    let document: [String: Any] = [
        "state": String(format: "young body, %@, %@ slope (%.0f°), Release's pose source (the trigger table on), %.0f fps",
                        slope == .steady ? "Steady" : "the tier's spirit", slope.rawValue, slope.degrees, fps),
        "slopeDegrees": slope.degrees, "fps": fps, "body": body.id, "script": script.map { ["posture": $0.0.rawValue, "seconds": $0.1] },
        "picks": picks, "frames": frames,
    ]
    return write(document, to: path, what: what)
}

/// The cell of the packs an `export-home` or `export-cell` run asks for (the review media of the per-age packs, 15 November 2026;
/// `docs/research/2026-11-14-action-pruning.md` section 10). Every field left at its default asks what `export-home` asked
/// before: the slope tier's spirit, no reading, no level, not recovering.
struct HomeCell {
    /// `--band`: the energy reading (a prediction, so no check-in's tell is cued) and its band's spirit vector
    /// (`SpiritBand.spirit`: high the Go vector, steady Steady, low Care, drained Recover); nil, the slope tier's spirit, no reading.
    var band: SpiritBand?
    /// `--level`: the day's age (`SceneParameters.figureAge`); nil, no level.
    var level: FigureAgeLevel?
    /// `--recovering`: the body is recovering from a workout (`SceneParameters.recovering`).
    var recovering = false
    /// `--floor`: Roger's decision 2 ("the drained walk reads tired, not sad"), previewed by clamping the spirit's head pitch to at
    /// least `floorHeadPitch` and its foot lift to at least `floorFootLift` before the pose source sees it (on the walk and on the
    /// stand, both of which read the spirit). Roger approved it on 20 November 2026 and Release draws the same floor since
    /// SceneRendering 3.26.0 (`RigPoseSource.tiredFloor`), so this changes nothing now; kept for older command lines.
    var floor = false

    static let floorHeadPitch: Double = -4
    static let floorFootLift: Double = 0.55

    /// Whether any field asks for something `export-home` did not ask before.
    var isSet: Bool { band != nil || level != nil || recovering || floor }

    /// `parameters` in this cell.
    func parameters(_ parameters: SceneParameters) -> SceneParameters {
        let spirit: Spirit = band?.spirit ?? parameters.spirit
        let drawn: Spirit = floor
            ? Spirit(eyeBrightness: spirit.eyeBrightness, headPitchDegrees: max(spirit.headPitchDegrees, Self.floorHeadPitch),
                     footLift: max(spirit.footLift, Self.floorFootLift), cadenceScale: spirit.cadenceScale)
            : spirit
        let reading: SpiritReading? = band.map { SpiritReading(source: .predicted, band: $0) } ?? parameters.spiritReading
        return SceneParameters(
            slopeTier: parameters.slopeTier, position: parameters.position, projectedPosition: parameters.projectedPosition,
            weather: parameters.weather, body: parameters.body, spirit: drawn, posture: parameters.posture,
            keyframePhase: parameters.keyframePhase, sketch: parameters.sketch, figureOpacity: parameters.figureOpacity,
            subtitle: parameters.subtitle, ageLine: parameters.ageLine, sceneVersion: parameters.sceneVersion,
            spiritReading: reading, figureAge: level ?? parameters.figureAge, recovering: recovering || parameters.recovering
        )
    }

    /// The body Release draws on a day of `level` in the default family: the catalog's painting at that age, its nearest painted
    /// age, or the reference (`SceneFigureBody.resolved(family:level:)`, which builds only on the Mac, resolves the same way).
    static func body(level: FigureAgeLevel) -> FigureBody {
        let age = FigureAge(level: level)
        let entry = FigureBodyCatalog.bundled.resolve(family: FigureBodyCatalog.referenceFamily, age: age)
        guard entry.id != FigureBodyCatalog.referenceEntry.id else { return .reference }
        return FigureBody.bundled(entry.id) ?? .reference
    }

    /// The cell for the document.
    var json: [String: Any] {
        ["band": band?.rawValue ?? NSNull(), "level": level?.rawValue ?? NSNull(), "recovering": recovering, "floor": floor]
    }
}

/// What the source drew last: the walk, a stand (the standing posture, or a walk's stand stop), a seat (the ground seat, or a
/// walk's sit stop), the drawn pose or a DEBUG stage; while a posture change lets the old posture go (its exit: a sit stop's
/// getting up), the old one; and the clips on top of that stage's tracks.
func drawnNow(_ source: RigPoseSource) -> (kind: String, clips: [String]) {
    source.caches.withLock { c -> (kind: String, clips: [String]) in
        let leaving: RigPoseSource.Source? = c.transition.flatMap { $0.blendStart == nil ? $0.from : nil }
        guard let shown = leaving ?? c.shown?.source else { return ("none", []) }
        switch shown {
        case .walk: return ("walk", [])
        case .drawn: return ("drawn", [])
        case .posture(_, let actions):
            var kind = "stage"
            if case .posture(let clips, _) = actions.program { kind = clips.enter == nil ? "stand" : "seat" }
            guard let staged = c.stages.first(where: { $0.actions == actions }) else { return (kind, []) }
            let playing = staged.stage.engine.playing
            return (kind, FigureClip.Track.allCases.compactMap { track in playing.last { $0.track == track }?.clip })
        }
    }
}

/// Release's pose source asked every frame at `fps` through `script` (postures and seconds), as Home's clock asks it, on `slope`
/// (its tier's spirit, the young body, which a calibrating figure's locked body is): every frame's time, posture and the clips
/// on the stage it drew, whether the figure draws the reading book (`WatercolorFigureStyle`'s rule), and the poses inside
/// `windows` (seconds from the start), for tools/watercolor-art/render_figure_home.py. `before`: what Release played from 4 to
/// 9 November 2026 (`novemberFourth`), the same frames as that build's with no gap in them. `pick`: instead of the product's
/// tables, every posture of clips picks this one clip a second after it settles in its hold and every two seconds from then on,
/// to look at a candidate pick over a hold (the stage's own guard still applies: a clip that would not keep a seated hold's seat
/// is not played, `FigureActionStage.keepsSeat(_:over:)`). `cell`: the band, level, recovering and floor asked (`HomeCell`); a
/// level draws the body Release draws at it unless `body` is given. `seed`: Home opened `seed` seconds later (every stage and a
/// walk's stops are seeded by the second they start, `Staged.seed(startingAt:)`), to choose a run. Each frame also says what the
/// source drew (`drawnNow`): a walking posture's stops show as a stand or a seat with their clips.
func exportHome(_ path: String, script: [(Posture, Double)], slope: SlopeTier, fps: Double, before: Bool, windows: [ClosedRange<Double>],
                body: FigureBody = .reference, clip: String? = nil, pick: String? = nil, cell: HomeCell = HomeCell(),
                seed: Int = 0) -> Int32 {
    // `clip`: the DEBUG preview's actions instead of the postures (`-DVFigureClip`): the clip again and again through its chain.
    let actions: FigureActions? = clip.map { FigureActions(program: .clip($0), freezeAt: nil) }
    let postures: FigurePostures = before ? novemberFourth.postures : .bundled
    var packs: FigurePacks? = before ? .fixed(novemberFourth.triggers) : FigurePoseSources.packs
    if let pick {
        let table = FigureActionTriggers(idleWait: 2...2, firstWait: 1...1, idle: [.init(pick)])
        packs = .fixed(FigurePostureTriggers(Dictionary(uniqueKeysWithValues: Posture.allCases.map { ($0.rawValue, table) })))
    }
    let source = RigPoseSource(packs: packs, postures: postures, body: body)
    let t0 = 800_000_000.0 + Double(seed)
    var frames: [[String: Any]] = []
    var picks: [String] = [], changes: [String] = []
    var k = 0, last: [String] = [], lastKind = ""
    for (posture, seconds) in script {
        // A negative time is the picture out of sight (the app in the background, a sheet over Home): that long with no frame asked for.
        if seconds < 0 {
            k += Int((-seconds * fps).rounded())
            continue
        }
        let staged: Bool = { if case .clips = postures.plan(posture.rawValue) { return true } else { return false } }()
        let book: Bool = posture == .reading && postures.readingHoldsBook()
        let plan: FigurePostures.Plan = postures.plan(posture.rawValue)
        for _ in 0..<Int((seconds * fps).rounded()) {
            let t = Double(k) / fps
            var asked = request(cell.parameters(sceneParameters(slope: slope, posture: posture)), time: t0 + t)
            asked.actions = actions
            let pose = source.pose(for: asked)
            let drawn = drawnNow(source)
            // A walk's stop draws a stage of its own: its clips are the stop's.
            let stops: Bool = plan == .walk && actions == nil && (drawn.kind == "stand" || drawn.kind == "seat")
            // A stage draws while the posture plays clips and also while a change to the walk is under way (the seat rising, standing a
            // beat, stepping off: 13 November 2026), when the requested posture is the walk's.
            let stageDraws: Bool = actions == nil && source.caches.withLock { c in !c.stages.isEmpty && !(c.transition == nil && c.shown?.source.kind == .walk) }
            let onStage: Bool = staged || stageDraws
            let tops = onStage || actions != nil ? stageTops(source) : stops ? drawn.clips : []
            for name in tops where !last.contains(name) && name != "idle_breathe" { picks.append(String(format: "%@ at %.2f s", name, t)) }
            if drawn.kind != lastKind { changes.append(String(format: "%@ at %.2f s", drawn.kind, t)) }
            last = tops
            lastKind = drawn.kind
            var frame: [String: Any] = ["t": (t * 1e4).rounded() / 1e4, "posture": posture.rawValue, "clips": tops, "book": book,
                                        "plays": onStage || stops ? "clips" : (plan == .walk ? "walk" : plan == .run ? "run" : "drawn"),
                                        "drawn": drawn.kind]
            if onStage, let loco = source.caches.withLock({ $0.stages.last?.stage.engine.locomotion.rawValue }) { frame["loco"] = loco }
            if windows.isEmpty || windows.contains(where: { $0.contains(t) }) { frame["pose"] = json(pose) }
            frames.append(frame)
            k += 1
        }
    }
    let options: String = (before ? " --before" : "") + (pick.map { " --pick \($0)" } ?? "") + (seed != 0 ? " --seed \(seed)" : "")
    print("app-probe export-home\(options): clips started \(picks.isEmpty ? "none" : picks.joined(separator: ", "))")
    if cell.isSet { print("app-probe export-home: drawn \(changes.joined(separator: ", "))") }
    let document: [String: Any] = [
        "state": "\(before ? "Release 4–9 November 2026" : "Release"), \(body.isReference ? "the young figure" : "the body \(body.id)"), young body, \(slope) (\(slope.degrees)°), \(fps) fps",
        "slopeDegrees": slope.degrees, "fps": fps, "before": before, "body": body.id, "clip": clip ?? NSNull(),
        "script": script.map { ["posture": $0.0.rawValue, "seconds": $0.1] }, "picks": picks, "frames": frames,
        "cell": cell.json, "seed": seed, "drawnChanges": changes,
    ]
    return write(document, to: path, what: "export-home")
}

/// What the new holds cost, as Release plays them at 30 and 15 fps (Low Power Mode or heat): strips per pose and a frame's time
/// (the pose source's whole call, optimized), for the walk, the standing figure for 64 s (the breath and its picks), the resting
/// figure and the reading one (sitting down on the ground and the seat, 9 November 2026), each on a fresh source after a second
/// of walking (the change's blend included).
func measureAlive() -> Int32 {
    print("Release's pose source, young, Steady (\(SlopeTier.steady.degrees)°): strips per pose (mean, max) and a frame's time (mean / max, ms), Linux, optimized")
    for fps in [30.0, 15.0] {
        for (posture, seconds) in [(Posture.walking, 10.0), (.running, 10), (.standing, 64), (.resting, 30), (.reading, 30)] {
            let source = RigPoseSource(packs: FigurePoseSources.packs)
            let t0 = 800_000_000.0
            var counts: [Int] = []
            var total = 0.0, worst = 0.0, k = 0
            for (p, s) in [(Posture.walking, 1.0), (posture, seconds)] {
                for _ in 0..<Int((s * fps).rounded()) {
                    let r = request(sceneParameters(posture: p), time: t0 + Double(k) / fps)
                    k += 1
                    let clock = ContinuousClock()
                    var pose: FigurePose?
                    let elapsed = clock.measure { pose = source.pose(for: r) }
                    guard p == posture, let pose else { continue }
                    let ms = (Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18) * 1000
                    total += ms
                    worst = max(worst, ms)
                    counts.append(pose.parts.reduce(0) { $0 + ($1.isHidden ? 0 : $1.strips.count) })
                }
            }
            let mean = Double(counts.reduce(0, +)) / Double(max(counts.count, 1))
            print(String(format: "  %2.0f fps  %-8@ %3.0f s: strips %5.1f (max %3d)  frame %.3f ms (max %.2f)  %.1f ms a second", fps,
                         posture.rawValue as NSString, seconds, mean, counts.max() ?? 0, total / Double(max(counts.count, 1)), worst,
                         total / Double(max(counts.count, 1)) * fps))
        }
    }
    // The run bends its knees and elbows far more than the walk, so its strips at other tolerances (9 November 2026, the run
    // cycle): 10 s of each gait from a settled rig, 30 fps.
    print("The walk and the run cut at other strip tolerances: strips per pose (mean, max), 10 s at 30 fps")
    for (label, gait) in [("walk", RigPoseSource.walkGait), ("run", WalkGait.run)] {
        let parameters = RigPoseSource.parameters(for: request(sceneParameters(posture: .walking), time: nil), gait: gait)
        for tolerance in [3.0, 4, 5, 6] {
            var rig = FigureRig(parameters: parameters, stripTolerance: tolerance, time: 0)
            var counts: [Int] = []
            for frame in 0..<300 {
                rig.advance(to: 8 + Double(frame) / 30)
                counts.append(rig.pose().parts.reduce(0) { $0 + ($1.isHidden ? 0 : $1.strips.count) })
            }
            print(String(format: "  %-4@ %.0f px: strips %5.1f (max %3d)", label as NSString, tolerance,
                         Double(counts.reduce(0, +)) / Double(counts.count), counts.max() ?? 0))
        }
    }
    return 0
}

// MARK: - The Metal path's mesh frames (the GPU mesh plan, phase P2)

/// A mesh frame draws what the strips' pose draws: the same parts in the same order with the same attachments, and every part
/// placed by one map (the rigid parts; every part of the drawn pose) has it from its one strip's transform.
func sameDrawList(_ mesh: FigureMeshFrame, _ pose: FigurePose, _ label: String) {
    expect(mesh.items.map(\.part) == pose.parts.map(\.part), "\(label): the parts' order")
    expect(mesh.items.map(\.attachment) == pose.parts.map(\.attachment), "\(label): the attachments")
    for (item, part) in zip(mesh.items, pose.parts) {
        let rigid: Bool = !FigureMesh.standard.parts[item.meshPart].bends
        guard let map = item.map else {
            expect(!rigid, "\(label): \(item.part) is rigid and has a map")
            continue
        }
        guard let strip = part.strips.first, part.strips.count == 1 else {
            expect(false, "\(label): \(item.part) placed by one map is one strip")
            continue
        }
        let t = strip.transform
        let gap = [map.a - t.a, map.b - t.b, map.c - t.c, map.d - t.d, map.tx - t.tx, map.ty - t.ty].map(abs).max() ?? 0
        expect(gap < 1e-9, "\(label): \(item.part)'s map is its strip's (\(gap))")
    }
}

/// `RigPoseSource.meshPose(for:)` against `pose(for:)`: two sources asked the same requests in the same order, every branch (the
/// walk, a new body blending in, the stretch after a focus session with its hand-over, the drawn pose, a clip, the trigger
/// table, a frozen preview); whether a frame holds; and the bundled art as the draw list sees it.
func checkMeshPoses() {
    let t0 = 800_000_000.0
    let end = t0 + 3
    var requests: [(String, FigurePoseRequest)] = []
    for k in 0..<60 { requests.append(("walk \(k)", request(sceneParameters(), time: t0 + Double(k) / 30))) }
    for k in 60..<90 { requests.append(("an older body \(k)", request(sceneParameters(bodyTier: 3), time: t0 + Double(k) / 30))) }
    for k in 0..<150 {
        var r = request(sceneParameters(), time: end + Double(k) / 30)
        r.focusEnd = end
        requests.append(("focus end +\(k)", r))
    }
    // Half a second apart, so each is drawn as it is (no posture change's blend).
    for (k, posture) in [Posture.standing, .reading, .resting, .running].enumerated() {
        requests.append(("\(posture)", request(sceneParameters(posture: posture), time: end + 5 + 0.5 * Double(k))))
    }
    for k in 0..<40 {
        var r = request(sceneParameters(), time: end + 7 + Double(k) / 10)
        r.actions = FigureActions(program: .clip("scratch_head"), freezeAt: nil)
        requests.append(("scratch_head \(k)", r))
    }
    let strips = RigPoseSource(), meshes = RigPoseSource()
    for (label, r) in requests {
        let pose = strips.pose(for: r)
        guard let mesh = meshes.meshPose(for: r) else {
            expect(false, "\(label): a moving request has a mesh frame")
            continue
        }
        sameDrawList(mesh.frame, pose, label)
        expect(mesh.holds == strips.isSettled(r), "\(label): holds by the Canvas clock's rule")
        expect(mesh.holds == (strips.plan(for: r) == .drawn && r.actions == nil), "\(label): holds only for the drawn pose")
        expect(mesh.frame.items.allSatisfy(\.isDrawable), "\(label): drawable")
    }
    // The drawn pose's vertices are its strips' maps applied to the mesh's own points (reading drawn, as until 9 November 2026).
    let drawn = RestPoseProvider.pose(slopeDegrees: SlopeTier.steady.degrees)
    expect(RigPoseSource(postures: drawnReading).meshPose(for: request(sceneParameters(posture: .reading), time: end + 9))?.frame
           == FigureMesh.standard.frame(rigid: drawn), "the drawn pose as a mesh frame")
    expect(meshes.meshPose(for: request(sceneParameters(), time: nil)) == nil, "a still has no mesh frame")
    // The trigger table on a standing figure, and a frozen preview, which holds once frozen.
    let table = RigPoseSource(packs: .product), tableStrips = RigPoseSource(packs: .product)
    for k in 0..<30 {
        let r = request(sceneParameters(posture: .standing), time: t0 + Double(k) / 10)
        if let mesh = table.meshPose(for: r) {
            sameDrawList(mesh.frame, tableStrips.pose(for: r), "triggers \(k)")
            expect(!mesh.holds, "triggers \(k): the stand moves")
        } else {
            expect(false, "triggers \(k): a mesh frame")
        }
    }
    let frozen = RigPoseSource()
    var still = request(sceneParameters(), time: t0)
    still.actions = FigureActions(program: .clip("wave"), freezeAt: 1)
    expect(frozen.meshPose(for: still)?.holds == false, "a preview before its freeze moves")
    still.time = t0 + 0.9
    expect(frozen.meshPose(for: still)?.holds == false, "still moving at 0.9 s")
    still.time = t0 + 1.5
    let held = frozen.meshPose(for: still)
    expect(held?.holds == true, "frozen at 1 s")
    expect(frozen.isSettled(still), "a frozen preview holds by the Canvas clock's rule too (one rule, 8 November 2026)")
    still.time = t0 + 3
    expect(frozen.meshPose(for: still) == held, "the same frame after the freeze")
    // The strips of a frozen preview stay the same too (the budget decides nothing past the freeze), so the Canvas clock may hold.
    let frozenStrips = RigPoseSource()
    var strip = still
    strip.time = t0
    _ = frozenStrips.pose(for: strip)
    expect(!frozenStrips.isSettled(strip), "the strips' preview before its freeze moves")
    strip.time = t0 + 1.5
    let shown = frozenStrips.pose(for: strip)
    expect(frozenStrips.isSettled(strip), "the strips' preview holds once frozen")
    for later in [2.0, 4.0, 9.0] {
        strip.time = t0 + later
        expect(frozenStrips.pose(for: strip) == shown, "the frozen preview's strips \(later) s on are the held frame")
    }

    // The bundled art as the draw list sees it: each part's art chosen as the strips' renderer chooses it.
    let art = FigurePartArt.meshArt()
    let keys = Set(FigurePartArt.attachmentKeys)
    for part in FigurePart.allCases { expect(art.parts[part] == FigurePartArt.imageRect(part), "\(part)'s image rect") }
    for key in keys { expect(art.attachments[key]?.rect == FigurePartArt.imageRect(FigurePartArt.attachment(key)!.part, attachment: key), "\(key)'s rect") }
    var stage = FigureActionStage(program: .clip("scratch_head"), parameters: WalkParameters(), states: FigureStates.bundled,
                                  stripTolerance: RigPoseSource.stripTolerance, time: t0)
    var attached = 0
    for k in 1...45 {
        stage.advance(to: t0 + Double(k) / 15)
        let pose = stage.pose(), frame = stage.meshFrame()
        let draws = art.drawList(frame).draws
        let shown = pose.parts.filter { !$0.isHidden }
        expect(draws.map(\.part) == shown.map(\.part), "scratch_head \(k): the parts drawn")
        for (draw, part) in zip(draws, shown) {
            let expected: FigureMeshArt.Image = FigurePartArt.drawnAttachment(part, available: keys).map { .attachment($0) } ?? .part(part.part)
            expect(draw.image == expected, "scratch_head \(k): \(part.part) draws \(expected), not \(draw.image)")
            if case .attachment = expected { attached += 1 }
        }
        // An attachment whose image did not load: the part's own image, as the strips' renderer draws it.
        let partsOnly = FigurePartArt.meshArt(loaded: Set(FigurePart.allCases.map { FigureMeshArt.Image.part($0) }))
        expect(partsOnly.drawList(frame).draws.allSatisfy { $0.image == .part($0.part) }, "scratch_head \(k): no attachment images")
    }
    expect(attached > 10, "scratch_head shows its attachments (\(attached))")
}

// MARK: - A new body, spirit or slope while the figure walks (the smooth-player research, item 4)

/// The joints a walk's motion is judged by: head, hip, knees, ankles, elbows, wrists and hands.
func trackedPoints(_ j: FigureJoints) -> [FigureJoints.Point] {
    [j.head, j.hip] + j.legs.flatMap { [$0.knee, $0.ankle] } + j.arms.flatMap { [$0.elbow, $0.wrist, $0.hand] }
}

/// Over frames `dt` apart: the largest move of a tracked joint from one frame to the next (PSD px), and the largest change of a
/// joint's velocity between two consecutive moves (PSD px/s).
func motionPeaks(_ frames: [FigureJoints], dt: Double) -> (step: Double, velocityJump: Double) {
    let points = frames.map(trackedPoints)
    var step = 0.0, jump = 0.0
    for k in 1..<points.count {
        for i in points[k].indices {
            let vx = (points[k][i].x - points[k - 1][i].x) / dt, vy = (points[k][i].y - points[k - 1][i].y) / dt
            step = max(step, (vx * vx + vy * vy).squareRoot() * dt)
            guard k >= 2 else { continue }
            let ux = (points[k - 1][i].x - points[k - 2][i].x) / dt, uy = (points[k - 1][i].y - points[k - 2][i].y) / dt
            jump = max(jump, ((vx - ux) * (vx - ux) + (vy - uy) * (vy - uy)).squareRoot())
        }
    }
    return (step, jump)
}

/// A walk on Home changing from `from` to `to` at `switchAt` (s), as `RigPoseSource.Caches.walkingPose` shows it: `from` started
/// at gait `phase` 0.2 s before and drawn a frame before, the new walk asked for at `switchAt`; the shown skeleton from `switchAt − before` to
/// `switchAt + after`, every `dt` seconds. `blends`: false replays the cut the pose source made before 1 November 2026 (the new
/// walk at once, at the phase shown).
func walkChange(from: WalkParameters, to: WalkParameters, phase: Double, switchAt: Double, before: Double = 0.1, after: Double = 0.9,
                dt: Double, blends: Bool = true) -> [FigureJoints] {
    // The walk starts 0.2 s before the change (its first frame fast-forwards the warm-up; from then on any times give the same
    // frames), is drawn, and is drawn again a frame before the change.
    let begin = switchAt - max(0.2, before + 0.05)
    var caches = RigPoseSource.Caches()
    caches.walks = [RigPoseSource.Walk(parameters: from, firstTime: begin, phase: phase)]
    _ = caches.walkingPose(from, at: begin)
    var same = caches.walks[0]
    var frames: [FigureJoints] = []
    for k in stride(from: Int((before / dt).rounded()), to: 0, by: -1) { frames.append(same.frame(at: switchAt - Double(k) * dt).figureJoints) }
    _ = caches.walkingPose(from, at: switchAt - 1.0 / 30)
    let old = caches.walks.last!
    var shown: RigPoseSource.Walk
    if blends {
        _ = caches.walkingPose(to, at: switchAt)
        shown = caches.walks.last!
    } else {
        shown = RigPoseSource.Walk(parameters: to, firstTime: switchAt, phase: old.phase(at: switchAt))
    }
    for k in 0...Int((after / dt).rounded()) { frames.append(shown.frame(at: switchAt + Double(k) * dt).figureJoints) }
    return frames
}

/// The changes Home makes while the figure walks (a data refresh: a new body tier, a new spirit, a new slope), each at 20 moments
/// of the cycle: with the blend, no joint's velocity changes by more than 600 px/s between two 240 Hz steps (the transition
/// audit's threshold), and no tracked joint moves more in a 30 fps frame than the walks' own fastest point (sampled at the same
/// moments; 0.05 px of slack for the sampling). A new slope moves the feet onto the steeper ground (about 40 px at the swing foot
/// from 5° to 11°), which the half-second blend adds to the walk's own motion: it may exceed the walks' fastest by up to 20 %,
/// smoothly (measured: 61.3 px against 56.5 from Steady's 5° to Care's 11°; since 2 December 2026, D-UI-24, Steady's flat ground
/// is 11° below Care's: 65.1 against 56.5). Prints the cut each replaced.
func checkWalkChanges() {
    // The blend starts from the walk shown and ends in the new walk's own pose; a walk not on screen is not blended
    // (SceneRenderingTests' RigPoseSourceTests.blendEnds).
    let t0 = 800_000_000.0
    let older = RigPoseSource.walk(for: request(sceneParameters(bodyTier: 1), time: nil))!
    var caches = RigPoseSource.Caches()
    caches.walks = [RigPoseSource.Walk(parameters: WalkParameters(), firstTime: t0 - 1.0 / 30, phase: 0.3)]
    _ = caches.walkingPose(WalkParameters(), at: t0 - 1.0 / 30)
    var outgoing = caches.walks[0]
    let carried = outgoing.phase(at: t0)
    let first = caches.walkingPose(older, at: t0)
    let blending = caches.walks[caches.walks.count - 1]
    expect(blending.blendStart == t0 && blending.blendWeight(at: t0) == 0, "a new walk blends in from its first frame")
    expect(first == blending.rig.pose(outgoing.frame(at: t0)), "the blend starts from the walk shown")
    let later = caches.walkingPose(older, at: t0 + 0.6)
    // (asked at the same times: a rig's first advance fast-forwards its warm-up, so its frames follow from when it started)
    var alone = RigPoseSource.Walk(parameters: older, firstTime: t0, phase: carried)
    _ = alone.pose(at: t0)
    expect(later == alone.pose(at: t0 + 0.6), "after the blend, the new walk's own pose")
    var away = RigPoseSource.Caches()
    _ = away.walkingPose(WalkParameters(), at: t0 - 1)
    let cut = away.walkingPose(older, at: t0)
    var fresh = RigPoseSource.Walk(parameters: older, firstTime: t0, phase: away.walks[0].phase(at: t0))
    expect(cut == fresh.pose(at: t0), "a walk not on screen: the new walk at once")

    let steady = RigPoseSource.walk(for: request(sceneParameters(), time: nil))!
    let changes: [(String, WalkParameters, WalkParameters)] = [
        ("body 0 → 1", steady, RigPoseSource.walk(for: request(sceneParameters(bodyTier: 1), time: nil))!),
        ("body 1 → 2", RigPoseSource.walk(for: request(sceneParameters(bodyTier: 1), time: nil))!,
         RigPoseSource.walk(for: request(sceneParameters(bodyTier: 2), time: nil))!),
        ("spirit Go → Steady", RigPoseSource.walk(for: request(sceneParameters(spirit: SceneConstants.Scene.SpiritByTier.go), time: nil))!, steady),
        ("spirit Steady → Care", steady, RigPoseSource.walk(for: request(sceneParameters(spirit: SceneConstants.Scene.SpiritByTier.care), time: nil))!),
        (String(format: "slope %.0f° → %.0f°", steady.slopeDegrees, SlopeTier.care.degrees), steady,
         RigPoseSource.walk(for: request(sceneParameters(slope: .care, spirit: SceneConstants.Scene.SpiritByTier.steady), time: nil))!),
    ]
    let start = 800_000_000.0
    for (name, from, to) in changes {
        var blended = (step: 0.0, jump: 0.0), cut = (step: 0.0, jump: 0.0)
        // The walks' own: either walk on its own (no change), sampled at the same moments.
        var own30 = 0.0, own240 = 0.0
        for moment in 0..<20 {
            let phase = Double(moment) / 20
            for walk in [from, to] {
                own30 = max(own30, motionPeaks(walkChange(from: walk, to: walk, phase: phase, switchAt: start, dt: 1.0 / 30), dt: 1.0 / 30).step)
                own240 = max(own240, motionPeaks(walkChange(from: walk, to: walk, phase: phase, switchAt: start, dt: 1.0 / 240), dt: 1.0 / 240).velocityJump)
            }
            let a30 = motionPeaks(walkChange(from: from, to: to, phase: phase, switchAt: start, dt: 1.0 / 30), dt: 1.0 / 30)
            let a240 = motionPeaks(walkChange(from: from, to: to, phase: phase, switchAt: start, dt: 1.0 / 240), dt: 1.0 / 240)
            let c30 = motionPeaks(walkChange(from: from, to: to, phase: phase, switchAt: start, dt: 1.0 / 30, blends: false), dt: 1.0 / 30)
            let c240 = motionPeaks(walkChange(from: from, to: to, phase: phase, switchAt: start, dt: 1.0 / 240, blends: false), dt: 1.0 / 240)
            blended = (max(blended.step, a30.step), max(blended.jump, a240.velocityJump))
            cut = (max(cut.step, c30.step), max(cut.jump, c240.velocityJump))
        }
        let allowed = from.slopeDegrees == to.slopeDegrees ? own30 + 0.05 : own30 * 1.2
        expect(blended.step <= allowed, String(format: "%@: a joint moves %.2f px in a frame (the walks' own fastest: %.2f)", name, blended.step, own30))
        expect(blended.jump <= 600, String(format: "%@: a velocity jump of %.0f px/s", name, blended.jump))
        print(String(format: "app-probe check: walk change %@: the cut moved a joint %5.1f px in a frame, velocity jump %5.0f px/s; blended %5.2f px (walks' own fastest %5.2f), %4.0f px/s (own %3.0f)",
                     (name as NSString).padding(toLength: 20, withPad: " ", startingAt: 0) as NSString, cut.step, cut.jump, blended.step, own30, blended.jump, own240))
    }
}

// MARK: - The run (9 November 2026)

/// Every vertex's largest velocity change from one frame to the next over mesh frames `dt` apart (PSD px/s; every 4th vertex).
func meshVelocityJump(_ frames: [FigureMeshFrame], dt: Double) -> Double {
    var jump = 0.0
    guard frames.count >= 3 else { return 0 }
    for k in 2..<frames.count {
        let a = frames[k - 2].positions, b = frames[k - 1].positions, c = frames[k].positions
        for i in stride(from: 0, to: c.count, by: 4) {
            let dx = Double(c[i].x - 2 * b[i].x + a[i].x), dy = Double(c[i].y - 2 * b[i].y + a[i].y)
            jump = max(jump, (dx * dx + dy * dy).squareRoot() / dt)
        }
    }
    return jump
}

/// Running plays the run (the postures manifest's `run`): its still is the settled run mid-flight; it never holds a frame; a
/// change between walking and running on screen is a change of gait on the rig shown (one rig, the phase running on, the joints'
/// velocity changing no more than the gaits' own); leaving the run for standing slows it to the walk first and then blends; coming
/// into it from standing blends into a walk that speeds up. Prints the numbers.
func checkRun() {
    let t0 = 800_000_000.0
    let source = RigPoseSource(packs: FigurePoseSources.packs)
    let still = request(sceneParameters(posture: .running), time: nil)
    expect(source.plan(for: still) == .run, "running plays the run")
    let run = RigPoseSource.parameters(for: still, gait: .run)
    expect(run.gait == .run && run == { var w = WalkParameters(slopeDegrees: SlopeTier.steady.degrees); w.gait = .run; return w }(), "the young body's run on a Steady day")
    expect(source.pose(for: still) == FigureRig.settledPose(phase: RigPoseSource.runStillPhase, parameters: run,
                                                            stripTolerance: RigPoseSource.stripTolerance), "the run's still: the settled run mid-flight")
    for k in 0..<30 {
        let r = request(sceneParameters(posture: .running), time: t0 + Double(k) / 30)
        _ = source.pose(for: r)
        expect(!source.isSettled(r), "the run never holds a frame")
    }

    // Walking to running and back on screen: the same rig, its gait changed (on Steady's slope, as the run above).
    var caches = RigPoseSource.Caches()
    let walk = WalkParameters(slopeDegrees: SlopeTier.steady.degrees)
    _ = caches.walkingPose(walk, at: t0)
    _ = caches.walkingPose(walk, at: t0 + 1.0 / 30)
    let phase = caches.walks.last!.phase(at: t0 + 2.0 / 30)
    _ = caches.walkingPose(run, at: t0 + 2.0 / 30)
    expect(caches.walks.count == 1 && caches.walks[0].parameters == run, "walking to running changes the gait of the walk shown")
    expect(abs(caches.walks[0].phase(at: t0 + 2.0 / 30) - phase) < 1e-9, "the phase runs on")
    _ = caches.walkingPose(run, at: t0 + 3.0 / 30)
    expect(caches.walks[0].rig.isEasingGait, "the run eases in (from the step after the change)")
    _ = caches.walkingPose(run, at: t0 + 1)
    expect(!caches.walks[0].rig.isEasingGait, "the run is in after 0.7 s")
    _ = caches.walkingPose(walk, at: t0 + 1 + 1.0 / 30)
    _ = caches.walkingPose(walk, at: t0 + 1 + 2.0 / 30)
    expect(caches.walks.count == 1 && caches.walks[0].parameters == walk && caches.walks[0].rig.isEasingGait, "and back")

    // The joints through a change of gait, at ten moments of the cycle each way, against the gaits' own.
    var own30 = 0.0, own240 = 0.0, changed30 = 0.0, changed240 = 0.0
    for moment in 0..<10 {
        let phase = Double(moment) / 10
        for gait in [walk, run] {
            own30 = max(own30, motionPeaks(walkChange(from: gait, to: gait, phase: phase, switchAt: t0, after: 1.4, dt: 1.0 / 30), dt: 1.0 / 30).step)
            own240 = max(own240, motionPeaks(walkChange(from: gait, to: gait, phase: phase, switchAt: t0, after: 1.4, dt: 1.0 / 240), dt: 1.0 / 240).velocityJump)
        }
        for (from, to) in [(walk, run), (run, walk)] {
            changed30 = max(changed30, motionPeaks(walkChange(from: from, to: to, phase: phase, switchAt: t0, after: 1.4, dt: 1.0 / 30), dt: 1.0 / 30).step)
            changed240 = max(changed240, motionPeaks(walkChange(from: from, to: to, phase: phase, switchAt: t0, after: 1.4, dt: 1.0 / 240), dt: 1.0 / 240).velocityJump)
        }
    }
    // A swing under way when the gait changes carries the foot from where the old gait lifted it to where the new one lands it, a
    // little faster than either gait's own fastest point (measured: 15 % more, smoothly): within 20 %.
    expect(changed30 <= own30 * 1.2, String(format: "walk ↔ run: a joint moves %.2f px in a 30 fps frame (the gaits' own fastest %.2f)", changed30, own30))
    expect(changed240 <= max(600, own240 * 1.25), String(format: "walk ↔ run: a velocity jump of %.0f px/s (the gaits' own %.0f)", changed240, own240))
    print(String(format: "app-probe check: run: walk ↔ run on one rig: a joint's step %.2f px a frame (the gaits' own %.2f), velocity jump %.0f px/s (own %.0f)",
                 changed30, own30, changed240, own240))

    // Running to standing and back on the app screen (Release's pose source, the mesh path at 240 Hz): no vertex's velocity jumps
    // above what the run itself does.
    func frames(_ script: [(Posture, Double)], from start: Double) -> [FigureMeshFrame] {
        let meshes = RigPoseSource(packs: FigurePoseSources.packs)
        var out: [FigureMeshFrame] = [], t = start
        for (posture, seconds) in script {
            for _ in 0..<Int((seconds * 240).rounded()) {
                if let m = meshes.meshPose(for: request(sceneParameters(posture: posture), time: t)) { out.append(m.frame) }
                t += 1.0 / 240
            }
        }
        return out
    }
    let ownRun = meshVelocityJump(frames([(.running, 2)], from: t0), dt: 1.0 / 240)
    let toStand = meshVelocityJump(frames([(.running, 1), (.standing, 2.5)], from: t0), dt: 1.0 / 240)
    let fromStand = meshVelocityJump(frames([(.standing, 1), (.running, 2.5)], from: t0), dt: 1.0 / 240)
    let walkRunWalk = meshVelocityJump(frames([(.walking, 1), (.running, 1.5), (.walking, 1.5)], from: t0), dt: 1.0 / 240)
    for (name, jump) in [("running → standing", toStand), ("standing → running", fromStand), ("walking → running → walking", walkRunWalk)] {
        expect(jump <= max(ownRun * 1.25, 600), String(format: "%@: a vertex's velocity jumps %.0f px/s (the run's own %.0f)", name, jump, ownRun))
    }
    print(String(format: "app-probe check: run: a vertex's largest velocity jump at 240 Hz: the run %.0f px/s; running → standing %.0f, standing → running %.0f, walking → running → walking %.0f",
                 ownRun, toStand, fromStand, walkRunWalk))
}

/// The scripts `export-run` plays: walking into the run and back, and the run stopping to stand and starting again.
let runScripts: [String: [(Posture, Double)]] = [
    "walk-run-walk": [(.walking, 1.6), (.running, 3.2), (.walking, 2.6)],
    "run-stand-run": [(.running, 1.6), (.standing, 2.6), (.running, 2.6)],
]

/// Release's running figure on Home (the pose source as Release makes it), `seconds` at `fps`, or a script of postures, as
/// poses for render_figure_walk.py with a caption a frame (Chinese, for Roger).
func exportRun(_ path: String, slope: SlopeTier, bodyTier: Int, seconds: Double, fps: Double, script: [(Posture, Double)]?) -> Int32 {
    let source = RigPoseSource(packs: FigurePoseSources.packs)
    let t0 = 800_000_000.0
    let steps = script ?? [(.running, seconds)]
    let name: [Posture: String] = [.walking: "走", .running: "跑", .standing: "站", .reading: "读", .resting: "歇"]
    let bodies = ["年轻", "年轻一级", "持平", "偏老一级", "偏老二级"]
    let spirits: [SlopeTier: String] = [.go: "Go", .steady: "Steady", .care: "Care", .recover: "Recover"]
    var poses: [[[String: Any]]] = [], captions: [String] = []
    var t = 0.0, previous: Posture?, since = 0.0
    for (posture, length) in steps {
        if let previous, previous != posture { since = t }
        for _ in 0..<Int((length * fps).rounded()) {
            let parameters = sceneParameters(slope: slope, bodyTier: bodyTier, posture: posture)
            poses.append(json(source.pose(for: request(parameters, time: t0 + t))))
            let changing = previous != nil && previous != posture && t - since < 1.2
            let what = changing ? "\(name[previous!] ?? "")→\(name[posture] ?? "")" : (name[posture] ?? "")
            // The time last: a GIF stores the box that changes from one frame to the next.
            captions.append(String(format: "%@ · %.0f° 坡 · %@身体 · %@ · %.1f 秒", what, slope.degrees, bodies[min(max(bodyTier, 0), 4)],
                                   spirits[slope] ?? "", t))
            t += 1 / fps
        }
        if previous != posture { previous = posture }
    }
    let document: [String: Any] = [
        "state": "body row \(bodyTier), \(slope) slope (\(slope.degrees)°), Release's pose source at \(fps) fps: "
            + steps.map { "\($0.0.rawValue) \($0.1) s" }.joined(separator: ", "),
        "slopeDegrees": slope.degrees, "fps": fps, "frames": poses, "captions": captions,
    ]
    return write(document, to: path, what: "\(poses.count) frames")
}

// MARK: - measure

/// Points per PSD px on Home: a 402-pt iPhone (the scene 354 pt across inside its insets) and a 440-pt one.
let homeScales: [(name: String, k: Double)] = [("402 pt", 0.26 * 354 * 1.2 / 1168), ("440 pt", 0.26 * 388.9 * 1.2 / 1168)]

func measure() -> Int32 {
    let walks: [(String, WalkParameters)] = [
        ("young, Steady, 5°", WalkParameters()),
        ("level, Care, 11°", RigPoseSource.walk(for: request(sceneParameters(slope: .care, bodyTier: 2), time: nil))!),
        ("old, Recover, 18°", RigPoseSource.walk(for: request(sceneParameters(slope: .recover, bodyTier: 4), time: nil))!),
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
    measureStretch()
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
                if tolerance == nil {
                    budget.advance(&stage, to: t0 + Double(frame) / fps)
                    pose = stage.pose(stripTolerance: budget.tolerance)
                } else {
                    stage.advance(to: t0 + Double(frame) / fps)
                    pose = stage.pose()
                }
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

// MARK: - shimmer

/// How far each part's drawing moves between two cuts of the same pose (`a` and `b`, as `pose(stripTolerance:)` gives them, cut at
/// `insetA` and `insetB` px of overlap): points on a 4 px grid in part space, each drawn by the strip whose own tile holds it (its
/// source less the overlap it reaches past the tile; the last such strip, as the strips are drawn in order), mapped through that
/// strip in each cut; per part, the largest distance (PSD px) over the points both cuts hold. With insets of 0 the whole sources
/// count, overlaps and folds included (an upper bound). Rigid parts (one strip at any tolerance) read 0. Over the tiles, not the
/// painted pixels.
func drawnDifference(_ a: FigurePose, _ b: FigurePose, insetA: Double = 0, insetB: Double = 0) -> [(part: String, max: Double)] {
    var out: [(part: String, max: Double)] = []
    let step = 4.0
    for pa in a.parts {
        guard !pa.isHidden, let pb = b.parts.first(where: { $0.part == pa.part }), !pb.isHidden else { continue }
        guard pa.strips.count > 1 || pb.strips.count > 1 else {
            out.append((pa.part.rawValue, 0))
            continue
        }
        var x0 = Double.infinity, y0 = Double.infinity, x1 = -Double.infinity, y1 = -Double.infinity
        for s in pa.strips + pb.strips {
            x0 = min(x0, s.source.x)
            y0 = min(y0, s.source.y)
            x1 = max(x1, s.source.x + s.source.width)
            y1 = max(y1, s.source.y + s.source.height)
        }
        let cols = Int(((x1 - x0) / step).rounded(.down)) + 1, rows = Int(((y1 - y0) / step).rounded(.down)) + 1
        func owners(_ strips: [StripPose], inset: Double) -> [Int32] {
            var own = [Int32](repeating: -1, count: cols * rows)
            for (k, s) in strips.enumerated() {
                let e = strips.count > 1 ? inset : 0
                let c0 = max(0, Int(((s.source.x + e - x0) / step).rounded(.up)))
                let c1 = min(cols - 1, Int(((s.source.x + s.source.width - e - x0) / step).rounded(.down)))
                let r0 = max(0, Int(((s.source.y + e - y0) / step).rounded(.up)))
                let r1 = min(rows - 1, Int(((s.source.y + s.source.height - e - y0) / step).rounded(.down)))
                guard c0 <= c1, r0 <= r1 else { continue }
                for r in r0...r1 {
                    for c in c0...c1 { own[r * cols + c] = Int32(k) }
                }
            }
            return own
        }
        let oa = owners(pa.strips, inset: insetA), ob = owners(pb.strips, inset: insetB)
        var worst = 0.0
        for r in 0..<rows {
            for c in 0..<cols {
                let ia = oa[r * cols + c], ib = ob[r * cols + c]
                guard ia >= 0, ib >= 0 else { continue }
                let x = x0 + Double(c) * step, y = y0 + Double(r) * step
                let p = pa.strips[Int(ia)].transform.apply(x: x, y: y)
                let q = pb.strips[Int(ib)].transform.apply(x: x, y: y)
                worst = max(worst, ((p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y)).squareRoot())
            }
        }
        out.append((pa.part.rawValue, worst))
    }
    return out
}

/// The strip budget's shimmer (`RigPoseSource.stripBudget`): each bundled clip as the DEBUG preview plays it (as `clips --adaptive`,
/// one turn, a seated clip sitting down first), at 30 fps: how often the budget switches tolerance from one frame to the next, how
/// often the strip count changes between frames at one tolerance (the tiles re-cut as the pose bends), and how far a part's
/// drawing moves from the tolerance alone (the same pose cut at `fine` and at `coarse`, `drawnDifference`): at each switch, and over
/// every third frame (what a switch there would cost). The walk (`FigureRig`, 3 px, no budget) and the director's tour for
/// comparison. Prints a table; with a path, writes the numbers as JSON for `tools/motion.js smooth --shimmer`.
func shimmer(_ path: String?, fps: Double = 30) -> Int32 {
    let library = FigureClipLibrary.bundled
    let rule = RigPoseSource.stripBudget
    // The drawn change over "every third frame" at 30 fps: every 0.1 s at any rate.
    let sampleEvery = max(1, Int((fps / 10).rounded()))
    print(String(format: "Strip shimmer, %.0f fps, young, Steady, 5°; budget fine %.0f px, coarse %.0f px: coarse above %d strips at fine, fine below %d, at least %.2f s in a state, decided every %.2f s.",
                 fps, rule.fine, rule.coarse, rule.high, rule.low, rule.dwell, rule.every))
    print("Per clip: frames, tolerance switches, frames cut coarse, strip-count changes between frames at one tolerance (mean |change|),")
    print("the largest drawn change of a part at a switch (fine against coarse, same pose, each strip's own tile; PSD px), over every")
    print("third frame (max, median), and over every third frame counting the strips' overlaps and folds too (max: an upper bound).")
    // The overlap each cut's tiles reach past their sides (StripLayout: the tolerance, at least 2 px)
    let insetFine = max(2, rule.fine), insetCoarse = max(2, rule.coarse)
    var rows: [[String: Any]] = []
    let padded = { (s: String) in (s as NSString).padding(toLength: 18, withPad: " ", startingAt: 0) as NSString }
    func run(_ label: String, _ program: FigureActionStage.Program, seconds: Double) {
        let t0 = 800_000_000.0
        var stage = FigureActionStage(program: program, parameters: WalkParameters(), clips: library, states: FigureStates.bundled,
                                      stripTolerance: RigPoseSource.stripTolerance, time: t0)
        var budget = rule
        var switches = 0, coarseFrames = 0, countChanges = 0, countDelta = 0
        var lastCoarse: Bool?
        var lastCount: Int?
        var switchMax = 0.0, switchPart = "", anyMax = 0.0, boundMax = 0.0
        var anys: [Double] = []
        var switchTimes: [Double] = []
        let frames = Int((seconds * fps).rounded(.up))
        for frame in 1...frames {
            budget.advance(&stage, to: t0 + Double(frame) / fps)
            let now = stage
            let pose = now.pose(stripTolerance: budget.tolerance)
            let coarse = budget.isCoarse, count = pose.stripCount
            if coarse { coarseFrames += 1 }
            let switched = lastCoarse.map { $0 != coarse } ?? false
            if switched {
                switches += 1
                switchTimes.append((Double(frame) / fps * 1000).rounded() / 1000)
            } else if let last = lastCount, last != count {
                countChanges += 1
                countDelta += abs(count - last)
            }
            lastCoarse = coarse
            lastCount = count
            guard switched || frame % sampleEvery == 0 else { continue }
            let fine = now.pose(stripTolerance: rule.fine), coarsePose = now.pose(stripTolerance: rule.coarse)
            let drawn = drawnDifference(fine, coarsePose, insetA: insetFine, insetB: insetCoarse)
            let worst = drawn.max { $0.max < $1.max } ?? (part: "", max: 0)
            if switched, worst.max > switchMax { switchMax = worst.max; switchPart = worst.part }
            guard frame % sampleEvery == 0 else { continue }
            anys.append(worst.max)
            anyMax = max(anyMax, worst.max)
            boundMax = max(boundMax, drawnDifference(fine, coarsePose).map(\.max).max() ?? 0)
        }
        anys.sort()
        let median = anys.isEmpty ? 0 : anys[anys.count / 2]
        let meanChange = countChanges > 0 ? Double(countDelta) / Double(countChanges) : 0
        print(String(format: "  %@ %4d frames  switches %2d  coarse %4d  count changes %4d (mean %4.1f)  at a switch %5.2f px %@  any frame max %5.2f, median %5.2f, with overlaps %5.2f",
                     padded(label), frames, switches, coarseFrames, countChanges, meanChange, switchMax, switchPart as NSString, anyMax, median, boundMax))
        let r3 = { (x: Double) in (x * 1000).rounded() / 1000 }
        rows.append(["name": label, "frames": frames, "switches": switches, "switchTimes": switchTimes, "coarseFrames": coarseFrames,
                     "countChanges": countChanges, "meanCountChange": r3(meanChange), "switchDrawnMax": r3(switchMax), "switchPart": switchPart,
                     "anyDrawnMax": r3(anyMax), "anyDrawnMedian": r3(median), "withOverlapsMax": r3(boundMax)])
    }
    // The walk: FigureRig at 3 px, no budget (strip-count changes only)
    var walk = FigureRig(parameters: WalkParameters(), stripTolerance: RigPoseSource.stripTolerance)
    var walkChanges = 0, walkDelta = 0
    var walkLast: Int?
    for frame in 0..<90 {
        walk.advance(to: 8 + Double(frame) / fps)
        let count = walk.pose().stripCount
        if let last = walkLast, last != count { walkChanges += 1; walkDelta += abs(count - last) }
        walkLast = count
    }
    print(String(format: "  %@   90 frames  (3 px, no budget)  count changes %4d (mean %4.1f)", padded("walk (FigureRig)"),
                 walkChanges, walkChanges > 0 ? Double(walkDelta) / Double(walkChanges) : 0))
    rows.append(["name": "walk (FigureRig, 3 px)", "frames": 90, "switches": 0, "switchTimes": [Double](), "coarseFrames": 0, "countChanges": walkChanges,
                 "meanCountChange": walkChanges > 0 ? Double(walkDelta) / Double(walkChanges) : 0, "switchDrawnMax": 0, "switchPart": "",
                 "anyDrawnMax": 0, "anyDrawnMedian": 0, "withOverlapsMax": 0])
    for name in library.names {
        guard let clip = library[name] else { continue }
        let seated = clip.entryPosture == .seated || name == "sit_down"
        let seconds = clip.duration + (seated ? 1.84 + 1.5 + 3.2 + 1.4 + 0.5 : 0) + (clip.loop.map { max(2.5, $0.end - $0.start) } ?? 0) + 0.6
        run(name, .clip(name), seconds: seconds)
    }
    run("director tour", .director, seconds: 60)
    let recut = recutJumps(fps: fps)
    guard let path else { return 0 }
    let document: [String: Any] = [
        "note": String(format: "tools/figure-rig/app-probe/run.sh shimmer: RigPoseSource.stripBudget (fine %.0f px, coarse %.0f px; coarse above %d strips at fine, fine below %d, %.2f s dwell, decided every %.2f s) on each bundled clip as the DEBUG preview plays it (FigureActionStage .clip, one turn), %.0f fps, young, Steady, 5°. Drawn change: the same pose cut at fine and at coarse, the largest move of a part's drawing on a 4 px grid of each strip's own tile (its source less the overlap; PSD px; tiles, not painted pixels); withOverlapsMax counts the whole sources, overlaps and folds included (an upper bound).", rule.fine, rule.coarse, rule.high, rule.low, rule.dwell, rule.every, fps),
        "budget": ["fine": rule.fine, "coarse": rule.coarse, "high": rule.high, "low": rule.low, "dwell": rule.dwell, "every": rule.every],
        "fps": fps,
        "clips": rows,
        "recut": recut,
    ]
    return write(document, to: path, what: "\(rows.count) rows")
}

// MARK: - shimmer: the jump a re-cut makes

/// How far each part's drawing moves when a frame is drawn with `a`'s strips instead of `b`'s, the same pose cut two ways:
/// for each painted 4 px cell of the part (`FigurePart.paintedPoints`), the strip that draws it in each (the last strip whose
/// source holds the point: a part's strips replace one another in order, `FigureDrawing`), the distance between where the two
/// strips put it; per part, the largest (PSD px). Only `parts` are measured (the others' strips did not change).
func recutJump(_ a: FigurePose, _ b: FigurePose, parts: Set<FigurePart>) -> (max: Double, part: FigurePart?, p99: Double) {
    var worst = 0.0
    var worstPart: FigurePart?
    var moves: [Double] = []
    for pa in a.parts where parts.contains(pa.part) && !pa.isHidden {
        guard let pb = b.parts.first(where: { $0.part == pa.part }) else { continue }
        let points = paintedPointsCache[pa.part] ?? pa.part.paintedPoints
        paintedPointsCache[pa.part] = points
        let box = pa.part.artBox
        let columns = Int((box.width / 4).rounded(.up)), rows = Int((box.height / 4).rounded(.up))
        func owners(_ strips: [StripPose]) -> [Int32] {
            var own = [Int32](repeating: -1, count: columns * rows)
            for (k, s) in strips.enumerated() {
                // Cells whose centre ((c + 0.5) × 4) lies in the source.
                let c0 = max(0, Int((s.source.x / 4 - 0.5).rounded(.up))), c1 = min(columns - 1, Int(((s.source.x + s.source.width) / 4 - 0.5).rounded(.down)))
                let r0 = max(0, Int((s.source.y / 4 - 0.5).rounded(.up))), r1 = min(rows - 1, Int(((s.source.y + s.source.height) / 4 - 0.5).rounded(.down)))
                guard c0 <= c1, r0 <= r1 else { continue }
                for r in r0...r1 {
                    for c in c0...c1 { own[r * columns + c] = Int32(k) }
                }
            }
            return own
        }
        let oa = owners(pa.strips), ob = owners(pb.strips)
        for p in points {
            let index = Int(p.y / 4) * columns + Int(p.x / 4)
            guard index < oa.count, oa[index] >= 0, ob[index] >= 0 else { continue }
            let u = pa.strips[Int(oa[index])].transform.apply(x: p.x, y: p.y)
            let v = pb.strips[Int(ob[index])].transform.apply(x: p.x, y: p.y)
            let d = ((u.x - v.x) * (u.x - v.x) + (u.y - v.y) * (u.y - v.y)).squareRoot()
            moves.append(d)
            if d > worst { worst = d; worstPart = pa.part }
        }
    }
    moves.sort()
    let p99 = moves.isEmpty ? 0 : moves[min(moves.count - 1, Int(Double(moves.count - 1) * 0.99))]
    return (worst, worstPart, p99)
}

nonisolated(unsafe) var paintedPointsCache: [FigurePart: [(x: Double, y: Double)]] = [:]

/// One frame of a sequence the re-cut probe follows: the pose drawn, its tiles, the same pose with the previous frame's tiles,
/// and whether the strip budget switched.
struct RecutFrame {
    let pose: FigurePose
    let tiling: FigureTiling
    let withPrevious: FigurePose?
    let switched: Bool
}

/// The re-cut jump (the smooth-player research, items 3 and 11): for the sequences Home shows or will show, frame by frame at
/// `fps`, the same pose drawn with the previous frame's tiles and with its own (`FigureTiling`), so the difference is the
/// tessellation alone: how often the tiles change, and how far a part's drawing jumps when they do (p95 and max over the
/// frames, the worst part each frame), with the strip budget's switches. Rows for the shimmer JSON (`recut`).
func recutJumps(fps: Double) -> [[String: Any]] {
    let t0 = 800_000_000.0
    let walk = WalkParameters()
    print("")
    print(String(format: "Re-cut jump, %.0f fps: the same pose drawn with the previous frame's tiles and with its own, the largest move of a", fps))
    print("part's drawing over its painted 4 px cells (PSD px; 1 PSD px = 0.1 pt on Home). Frames whose tiles changed; the jump over")
    print("all frames (p95, max) and over the frames whose tiles changed (median, p95); the same for each frame's 99th percentile")
    print("over the moved parts' cells (without the few cells in a fold, where strips overlap with different maps at any cut);")
    print("the worst part; budget switches a second; strips a pose.")
    var rows: [[String: Any]] = []
    func measure(_ label: String, seconds: Double, _ next: (Double, FigureTiling?) -> RecutFrame) {
        let frames = Int((seconds * fps).rounded())
        var previous: FigureTiling?
        var changed = 0, switches = 0
        var all: [Double] = [], whenChanged: [Double] = [], typical: [Double] = []
        var parts: [FigurePart: Double] = [:]
        var strips: [Int] = []
        for frame in 0..<frames {
            let f = next(t0 + Double(frame) / fps, previous)
            strips.append(f.pose.stripCount)
            if f.switched { switches += 1 }
            defer { previous = f.tiling }
            guard let before = previous, let drawn = f.withPrevious else { continue }
            let moved = Set(f.tiling.changedParts(from: before))
            guard !moved.isEmpty else {
                all.append(0)
                typical.append(0)
                continue
            }
            changed += 1
            let jump = recutJump(f.pose, drawn, parts: moved)
            all.append(jump.max)
            typical.append(jump.p99)
            whenChanged.append(jump.max)
            if let part = jump.part { parts[part, default: 0] = max(parts[part, default: 0], jump.max) }
        }
        func q(_ values: [Double], _ p: Double) -> Double {
            guard !values.isEmpty else { return 0 }
            let s = values.sorted()
            return s[min(s.count - 1, Int((Double(s.count - 1) * p).rounded()))]
        }
        let compared = max(all.count, 1)
        let worst = parts.max { $0.value < $1.value }?.key.rawValue ?? "-"
        let r2 = { (x: Double) in (x * 100).rounded() / 100 }
        print(String(format: "  %@ %5d frames  tiles changed %5.1f %%  jump p95 %5.2f, max %5.2f  when changed: median %5.2f, p95 %5.2f  cells' p99: p95 %5.2f, max %5.2f  worst %@  switches %.2f/s  strips %.0f",
                     (label as NSString).padding(toLength: 22, withPad: " ", startingAt: 0) as NSString, frames,
                     Double(changed) / Double(compared) * 100, q(all, 0.95), all.max() ?? 0, q(whenChanged, 0.5), q(whenChanged, 0.95),
                     q(typical, 0.95), typical.max() ?? 0, worst as NSString, Double(switches) / seconds,
                     Double(strips.reduce(0, +)) / Double(max(strips.count, 1))))
        rows.append(["name": label, "fps": fps, "frames": frames, "tilesChangedShare": r2(Double(changed) / Double(compared)),
                     "jumpP95": r2(q(all, 0.95)), "jumpMax": r2(all.max() ?? 0), "changedMedian": r2(q(whenChanged, 0.5)),
                     "changedP95": r2(q(whenChanged, 0.95)), "cellsP99P95": r2(q(typical, 0.95)), "cellsP99Max": r2(typical.max() ?? 0),
                     "worstPart": worst, "switchesPerSecond": r2(Double(switches) / seconds),
                     "meanStrips": r2(Double(strips.reduce(0, +)) / Double(max(strips.count, 1)))])
    }
    // Home's walk (Release): the pose source's rig at 3 px, its own tiles every frame.
    var caches = RigPoseSource.Caches()
    measure("walk (Home)", seconds: fps > 60 ? 3 : 8) { time, previous in
        let pose = caches.walkingPose(walk, at: time)
        let rig = caches.walks.last!.rig
        if time == t0 { expect(rig.pose(tiling: rig.tiling()) == pose, "recut: the walk's own tiles draw its pose") }
        return RecutFrame(pose: pose, tiling: rig.tiling(), withPrevious: previous.map { rig.pose(tiling: $0) }, switched: false)
    }
    // The stretch at a focus session's end (Release), from the end to where the walk takes over: the clip player at 3 px.
    if let clip = FigureActionClips.stretch, let handover = RigPoseSource.Handover.find(walk, clip: clip) {
        var player = RigPoseSource.Stretch.player(walk, clip: clip)
        var shown = 0.0
        measure("stretch (focus end)", seconds: handover.elapsed) { time, previous in
            RigPoseSource.Stretch.run(&player, from: shown, to: time - t0)
            shown = time - t0
            return RecutFrame(pose: player.pose(), tiling: player.tiling(), withPrevious: previous.map { player.pose(tiling: $0) }, switched: false)
        }
    }
    // Actions as the DEBUG preview (and the trigger table) play them: the stage within the strip budget.
    for (label, name, seconds) in [("sit chain (sit_idle)", "sit_idle", 7.8), ("pick_up", "pick_up", 4.4), ("idle_breathe", "idle_breathe", 8.0),
                                   ("hands_on_knees", "hands_on_knees", 4.5)] {
        var staged = RigPoseSource.Staged(parameters: walk, actions: FigureActions(program: .clip(name), freezeAt: nil), firstTime: t0)
        measure(label, seconds: seconds) { time, previous in
            let wasCoarse = staged.budget.isCoarse
            let pose = staged.pose(at: time)
            let stage = staged.stage
            let tiling = stage.tiling(stripTolerance: staged.budget.tolerance)
            if time == t0 + 1 { expect(stage.pose(tiling: tiling) == pose, "recut: \(label)'s own tiles draw its pose") }
            return RecutFrame(pose: pose, tiling: tiling, withPrevious: previous.map { stage.pose(tiling: $0) },
                              switched: staged.budget.isCoarse != wasCoarse)
        }
    }
    return rows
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
        // Another body's slot: the image it draws (`PartPose.image`).
        if let image = part.image { entry["image"] = image }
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
        "state": "young body, Steady (\(parameters.slopeTier.degrees)°), actions \(program), strip budget", "slopeDegrees": parameters.slopeTier.degrees,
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
        "state": "young body, Steady (\(parameters.slopeTier.degrees)°), walk set C, strip tolerance \(RigPoseSource.stripTolerance) px",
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

/// The app's walk for one slope tier and body row (`sceneParameters`: the tier's spirit, the cane on the last row), `seconds` at
/// `rate` Hz, already walking: from Home's pose source (its 3 px strips), or, with `tolerance`, from `FigureRig` cut at that
/// tolerance (the widget bake's 1 px). For the shoes' speck check (tools/watercolor-art/check_figure_seams.py --specks).
func exportWalk(_ path: String, slope: SlopeTier, bodyTier: Int, rate: Double, seconds: Double, tolerance: Double?) -> Int32 {
    let parameters = sceneParameters(slope: slope, bodyTier: bodyTier)
    let t0 = 800_000_000.0
    let frames = max(1, Int((seconds * rate).rounded()))
    let poses: [[[String: Any]]]
    if let tolerance {
        let walk = RigPoseSource.walk(for: request(parameters, time: nil))!
        var rig = FigureRig(parameters: walk, stripTolerance: tolerance, time: 0)
        poses = (0..<frames).map { frame in
            rig.advance(to: 8 + Double(frame) / rate)
            return json(rig.pose())
        }
    } else {
        let source = RigPoseSource()
        poses = (0..<frames).map { frame in json(source.pose(for: request(parameters, time: t0 + Double(frame) / rate))) }
    }
    let strips = tolerance.map { "strip tolerance \($0) px" } ?? "strip tolerance \(RigPoseSource.stripTolerance) px"
    let document: [String: Any] = [
        "state": "body row \(bodyTier), \(slope) slope (\(slope.degrees)°), walk set C at \(rate) Hz, \(strips)",
        "slopeDegrees": slope.degrees, "fps": rate, "frames": poses,
    ]
    return write(document, to: path, what: "\(frames) frames")
}

// MARK: - The stretch at a focus session's end (check, measure, export-focus-end)

/// A walking request on the app screen's clock, after a focus session that ended at `focusEnd`.
func request(_ parameters: SceneParameters, time: Double?, focusEnd: Double?) -> FigurePoseRequest {
    FigurePoseRequest(parameters: parameters, slopeDegrees: parameters.slopeTier.degrees, time: time, focusEnd: focusEnd)
}

/// The clip player as `RigPoseSource.Stretch` scripts it, run on its own to `elapsed` (s after the end), at most a second a call.
func scriptedStretch(_ walk: WalkParameters, clip: FigureClip, to elapsed: Double) -> FigureActionPlayer {
    var player = RigPoseSource.Stretch.player(walk, clip: clip)
    RigPoseSource.Stretch.run(&player, from: 0, to: elapsed)
    return player
}

/// Every strip's corners in figure space: the union, PSD px.
func extent(_ pose: FigurePose) -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
    var e = (minX: Double.infinity, minY: Double.infinity, maxX: -Double.infinity, maxY: -Double.infinity)
    for part in pose.parts {
        for strip in part.strips {
            let s = strip.source
            for (x, y) in [(s.x, s.y), (s.x + s.width, s.y), (s.x, s.y + s.height), (s.x + s.width, s.y + s.height)] {
                let p = strip.transform.apply(x: x, y: y)
                e = (min(e.minX, p.x), min(e.minY, p.y), max(e.maxX, p.x), max(e.maxY, p.y))
            }
        }
    }
    return e
}

func checkStretch() {
    // The bundled clip is the stretch Roger approved on main: the lab's version 1 stretch, frozen in tools/fixtures/clips-v1/
    // (the same file but its $schema path), and it reads.
    let lab = URL(fileURLWithPath: "examples/character-parts-lab/tools/fixtures/clips-v1/stretch.json")
    let bundled = FigureActionClips.url(named: "stretch")
    let labData = try? Data(contentsOf: lab)
    func lines(_ data: Data?) -> [Substring]? {
        data.map { String(decoding: $0, as: UTF8.self).split(separator: "\n").filter { !$0.contains("\"$schema\"") } }
    }
    expect(labData != nil && lines(bundled.flatMap { try? Data(contentsOf: $0) }) == lines(labData),
           "Resources/figure-clip-stretch.json is the frozen version 1 stretch (tools/fixtures/clips-v1/stretch.json)")
    guard let clip = FigureActionClips.stretch, let labClip = labData.flatMap({ try? FigureClip(json: $0) }) else {
        expect(false, "the stretch clip reads")
        return
    }
    expect(clip == labClip && clip.name == "stretch" && clip.track == .body && clip.entry == .stand, "the stretch, from the stand")

    let end = 800_000_000.0
    let parameters = sceneParameters()
    let walk = RigPoseSource.walk(for: request(parameters, time: nil))!
    guard let handover = RigPoseSource.Handover.find(walk, clip: clip) else {
        expect(false, "the stretch hands over to the walk")
        return
    }
    // After the clip (3 s) and one step (0.35–0.8 s); at the heel strike that ends the step (phase 0.5: the far foot steps).
    expect(handover.elapsed > clip.duration && handover.elapsed < clip.duration + 1, "the hand-over at \(handover.elapsed) s")
    expect(abs(handover.phase - 0.5) < 0.02, "the hand-over at the far heel strike: phase \(handover.phase)")

    // Frames after the end come from the stretch (the scripted player, the same pose), then the walk blends in, then the walk.
    let source = RigPoseSource()
    var lastStretch: FigurePose?
    var frame = 1
    while Double(frame) / 30 < handover.elapsed {
        let elapsed = Double(frame) / 30
        let pose = source.pose(for: request(parameters, time: end + elapsed, focusEnd: end))
        if frame % 9 == 0 {
            let player = scriptedStretch(walk, clip: clip, to: (end + elapsed) - end)
            expect(pose == RigPoseSource.Stretch.drawn(player.pose()), "frame \(frame) (\(elapsed) s) is the stretch's")
            expect(pose.parts.allSatisfy { $0.attachment == nil }, "frame \(frame): every part its own art, as on main")
        }
        lastStretch = pose
        frame += 1
    }
    // Mid-stretch the hands are overhead: the stretch, not a walk or a stand.
    let overhead = scriptedStretch(walk, clip: clip, to: 1.3).joints()
    expect(overhead.arms.allSatisfy { $0.hand.y < overhead.head.y }, "at 1.3 s both hands above the head")
    var walkFrames: [FigurePose] = []
    while Double(frame) / 30 < handover.elapsed + RigPoseSource.Handover.blend + 1.5 {
        walkFrames.append(source.pose(for: request(parameters, time: end + Double(frame) / 30, focusEnd: end)))
        frame += 1
    }
    expect(lastStretch != nil && walkFrames.count > 50, "frames on both sides of the hand-over")
    // After the blend, the walk from the hand-over at the player's phase (`Walk.anchor`).
    var anchored = RigPoseSource.Walk(parameters: walk, firstTime: end + handover.elapsed, phase: handover.phase, anchor: end)
    anchored.advance(to: end + handover.elapsed)
    let after = end + Double(frame - 1) / 30
    expect(walkFrames.last == anchored.pose(at: after), "after the blend, the walk from the hand-over")
    let cycles = (after - end - handover.elapsed) / walk.cycleDuration
    let expected = (handover.phase + cycles).truncatingRemainder(dividingBy: 1)
    var cache = RigPoseSource.Caches()
    _ = cache.focusEndPose(walk, end: end, at: after, clip: clip)
    let shown = cache.walks.last!.phase(at: after)
    expect(min(abs(shown - expected), 1 - abs(shown - expected)) < 0.01, "the walk carries the player's step on: \(shown) vs \(expected)")

    // The same pose for the same time, whatever was asked before: a fresh source, one asked backwards, one asked every frame.
    // Through the blend, strictly; after it the walk keeps the walk's rules (a time under a second behind gives its latest pose),
    // and its first two seconds are the same however often they were asked for (it starts from the hand-over).
    for elapsed in [0.0, 0.7, 2.0, 2.9, handover.elapsed + 0.1, handover.elapsed + 0.45, handover.elapsed + 1.2] {
        let time = end + elapsed
        let fresh = RigPoseSource().pose(for: request(parameters, time: time, focusEnd: end))
        let every = source.pose(for: request(parameters, time: time, focusEnd: end))
        expect(fresh == every, "\(elapsed) s after the end: the same pose as frame by frame")
        guard elapsed < handover.elapsed + RigPoseSource.Handover.blend else { continue }
        let backwards = RigPoseSource()
        _ = backwards.pose(for: request(parameters, time: time + 0.3, focusEnd: end))
        expect(backwards.pose(for: request(parameters, time: time, focusEnd: end)) == fresh,
               "\(elapsed) s after the end: the same pose after a frame 0.3 s later")
        _ = backwards.pose(for: request(parameters, time: end + 5.5, focusEnd: end))
        expect(backwards.pose(for: request(parameters, time: time, focusEnd: end)) == fresh,
               "\(elapsed) s after the end: the same pose after the walk's frames")
    }
    // Before the end, a walk as usual; the stills, Reduce Motion and widgets, never stretch; the other postures keep the drawn pose.
    let plain = RigPoseSource()
    expect(RigPoseSource().pose(for: request(parameters, time: end - 0.5, focusEnd: end)) == plain.pose(for: request(parameters, time: end - 0.5)),
           "before the end: the walk")
    expect(source.pose(for: request(parameters, time: nil, focusEnd: end))
           == FigureRig.settledPose(phase: RigPoseSource.stillPhase, parameters: walk, stripTolerance: RigPoseSource.stripTolerance),
           "a still ignores the session's end")
    // The other postures after a session play as they would without it (a posture that plays the walk alone stretches; running
    // runs since 9 November 2026 and does not; the trigger table's cue on a standing figure is checkStanding's): the drawn ones
    // the drawn pose, the standing breath, the run and the ground seat their own.
    for posture in [Posture.standing, .running, .reading, .resting] {
        let after = RigPoseSource().pose(for: request(sceneParameters(posture: posture), time: end + 1, focusEnd: end))
        expect(after == RigPoseSource().pose(for: request(sceneParameters(posture: posture), time: end + 1)), "\(posture) after a session: no stretch")
        if RigPoseSource().plan(for: request(sceneParameters(posture: posture), time: end + 1)) == .drawn {
            expect(after == RestPoseProvider.pose(slopeDegrees: SlopeTier.steady.degrees), "\(posture) after a session keeps the drawn pose")
        }
    }
    // A manifest that has running play the walk (as Release's did for a day before the run cycle) stretches as walking does.
    var walkingRun = FigurePostures.bundled
    walkingRun.figures["young"]?.postures["running"] = .walk
    expect(RigPoseSource(postures: walkingRun).pose(for: request(sceneParameters(posture: .running), time: end + 1, focusEnd: end))
           == RigPoseSource().pose(for: request(parameters, time: end + 1, focusEnd: end)), "a running figure that walks stretches as walking does")
    // Without the clip, the figure only walks.
    expect(RigPoseSource(stretch: nil).pose(for: request(parameters, time: end + 1, focusEnd: end))
           == RigPoseSource(stretch: nil).pose(for: request(parameters, time: end + 1)), "no clip: the walk")

    // The stretch stays inside the figure's canvas (WatercolorArt.figureCanvas: 0.8 of the drawn height to either side of the
    // ground point, 1.3 above, 0.25 below), on every slope and body.
    let h = FigurePartArt.figureHeight
    var reach = (up: 0.0, side: 0.0, down: 0.0)
    for slope in SlopeTier.allCases {
        for tier in [0, 2, 4] {
            let scene = sceneParameters(slope: slope, bodyTier: tier)
            let s = RigPoseSource()
            for f in 0...Int(5.5 * 30) {
                let e = extent(s.pose(for: request(scene, time: end + Double(f) / 30, focusEnd: end)))
                reach = (max(reach.up, -e.minY / h), max(reach.side, max(-e.minX, e.maxX) / h), max(reach.down, e.maxY / h))
            }
        }
    }
    expect(reach.up <= 1.3 && reach.side <= 0.8 && reach.down <= 0.25,
           String(format: "the stretch inside the figure's canvas: up %.2f, side %.2f, down %.2f of the height", reach.up, reach.side, reach.down))
    print(String(format: "app-probe check: the stretch hands over %.3f s after the end at phase %.3f; reaches %.2f h up, %.2f h aside",
                 handover.elapsed, handover.phase, reach.up, reach.side))
}

func measureStretch() {
    print("The stretch at a focus session's end on Home (young, Steady, \(SlopeTier.steady.degrees)°), 30 fps, optimized:")
    let parameters = sceneParameters()
    let source = RigPoseSource()
    let end = 800_000_000.0
    var times: [Double] = []
    var strips: [Int] = []
    for frame in 0..<Int(5.5 * 30) {
        let clock = ContinuousClock()
        var pose: FigurePose?
        let elapsed = clock.measure { pose = source.pose(for: request(parameters, time: end + Double(frame) / 30, focusEnd: end)) }
        times.append((Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18) * 1000)
        strips.append(pose?.parts.reduce(0) { $0 + $1.strips.count } ?? 0)
    }
    let rest = times.dropFirst()
    print(String(format: "  first frame (finding the hand-over, starting the player) %.2f ms; then mean %.2f ms, max %.2f ms; strips %d–%d",
                 times[0], rest.reduce(0, +) / Double(rest.count), rest.max() ?? 0, strips.min() ?? 0, strips.max() ?? 0))
}

/// Home at a focus session's end: half a second of the reading posture's drawn pose, then the stretch, the step and the walk.
func exportFocusEnd(_ path: String) -> Int32 {
    let reading = sceneParameters(posture: .reading)
    let walking = sceneParameters()
    let source = RigPoseSource()
    let end = 800_000_000.0
    guard let clip = FigureActionClips.stretch, let handover = RigPoseSource.Handover.find(RigPoseSource.walk(for: request(walking, time: nil))!, clip: clip) else {
        print("app-probe export-focus-end: no stretch")
        return 1
    }
    var frames: [[String: Any]] = []
    for frame in -15..<Int(((handover.elapsed + RigPoseSource.Handover.blend + 1.6) * 30).rounded(.up)) {
        let time = end + Double(frame) / 30
        let before = frame < 0
        let pose = source.pose(for: request(before ? reading : walking, time: time, focusEnd: before ? nil : end))
        let elapsed = Double(frame) / 30
        let stage = before ? "reading" : elapsed < handover.elapsed ? "stretch" : elapsed < handover.elapsed + RigPoseSource.Handover.blend ? "handover" : "walk"
        frames.append(["pose": json(pose), "book": before, "stage": stage, "t": (elapsed * 1e4).rounded() / 1e4])
    }
    let document: [String: Any] = [
        "state": "Home at a focus session's end: reading, then (posture walking, focusEnd set) the stretch, one step, the walk; young body, Steady (\(walking.slopeTier.degrees)°)",
        "slopeDegrees": walking.slopeTier.degrees, "fps": 30, "handover": handover.elapsed, "blend": RigPoseSource.Handover.blend,
        "frames": frames,
    ]
    return write(document, to: path, what: "\(frames.count) frames (the session ends at frame 15)")
}

func write(_ document: [String: Any], to path: String, what: String) -> Int32 {
    do {
        let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
        try data.write(to: URL(fileURLWithPath: path))
        print("app-probe export: \(what) -> \(path) (\(data.count) bytes)")
        return 0
    } catch {
        print("app-probe export: \(error)")
        return 1
    }
}

// MARK: - export-clips: the lab's three action scenes, played by the Swift player

/// The parts lab's action scene (`lab/scene.js`, as the review GIFs in docs/specs/ui-mocks/actions run it) with the Swift player:
/// walking (walk set C, 5°, seed 7), a stop asked for midway between two foot plants after `walkIn`, the clip and its chain
/// (a held loop released after 2.4 s), a 0.45 s pause, then walking on. Stepped as the lab steps it: `update(by:)` once a frame.
func actionScene(_ name: String, clips: [FigureClip], walkIn wanted: Double, walkOut: Double) -> [[String: Any]] {
    let byName = Dictionary(uniqueKeysWithValues: clips.map { ($0.name, $0) })
    let fps = 30.0
    func make() -> FigureActionPlayer {
        FigureActionPlayer(parameters: WalkParameters(), clips: FigureClipLibrary(clips), seed: 7, stripTolerance: RigPoseSource.stripTolerance)
    }
    // The foot plants of a walk from 0, and the stop's root when asked for at `walkIn` (the lab's dryRun).
    var probe = make()
    probe.placeWalking(at: 0)
    probe.update(by: 1 / 240)
    var plants: [Double] = []
    var t = 0.0
    while t < wanted + 1.5 {
        t += 1 / fps
        if probe.update(by: 1 / fps).contains(where: { $0.name == "footPlant" }) { plants.append(t) }
    }
    var walkIn = wanted
    if let before = plants.last(where: { $0 <= wanted }), let after = plants.first(where: { $0 > wanted }) { walkIn = (before + after) / 2 }
    var dry = make()
    dry.placeWalking(at: 0)
    dry.update(by: 1 / 240)
    t = 0
    while t < walkIn { t += 1 / fps; dry.update(by: 1 / fps) }
    dry.stopWalking()
    for _ in 0..<90 where dry.locomotion != .standing { dry.update(by: 1 / fps) }
    let x0 = -dry.distance

    // No seat is set: a clip with seat targets uses the one it was authored with, placed where it starts. The stop lands at
    // root 0, so that is the lab scene's seat (its stage seat at world x).
    var player = make()
    player.placeWalking(at: x0 / FigureActionPlayer.pixelsPerUnit)
    player.update(by: 1 / 240)
    var frames: [[String: Any]] = []
    var time = 0.0, acting = false, releaseAt: Double?, pauseAt: Double?, outAt: Double?
    while outAt.map({ time < $0 + walkOut }) ?? (time < 40) {
        time += 1 / fps
        if !acting && time >= walkIn {
            player.play(clip: name)
            acting = true
        }
        let events = player.update(by: 1 / fps)
        for e in events where e.name == "clipStart" && byName[e.source]?.loop != nil { releaseAt = time + 2.4 }
        if let at = releaseAt, time >= at {
            player.release()
            releaseAt = nil
        }
        if acting && outAt == nil && player.locomotion == .standing && !player.isBusy {
            if let at = pauseAt {
                if time >= at {
                    player.startWalking()
                    outAt = time
                }
            } else {
                pauseAt = time + 0.45
            }
        }
        var frame: [String: Any] = ["pose": json(player.pose()), "rootX": (player.distance * 1e3).rounded() / 1e3,
                                    "t": (time * 1e4).rounded() / 1e4, "clip": player.playing.last?.clip ?? ""]
        if let seat = player.seat {
            frame["seat"] = [seat.x, seat.height, seat.depth].map { ($0 * FigureActionPlayer.pixelsPerUnit * 1e3).rounded() / 1e3 }
        }
        frames.append(frame)
    }
    return frames
}

func exportClips(_ path: String) -> Int32 {
    let folder = URL(fileURLWithPath: "examples/character-parts-lab/clips")
    var clips: [FigureClip] = []
    for name in ["sit_down", "sit_idle", "stand_up", "scratch_head", "stretch"] {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name + ".json")), let clip = try? FigureClip(json: data) else {
            print("app-probe export-clips: cannot read \(name)")
            return 1
        }
        clips.append(clip)
    }
    var scenes: [String: Any] = [:]
    var counts: [String] = []
    for name in ["sit_down", "scratch_head", "stretch"] {
        let frames = actionScene(name, clips: clips, walkIn: 1.2, walkOut: 1.4)
        scenes[name] = frames
        counts.append("\(name) \(frames.count)")
    }
    let document: [String: Any] = [
        "state": "the lab's action scenes (lab/scene.js) with the Swift FigureActionPlayer (format versions 1 to 3): walk set C, 5°, seed 7, update(by: 1/30) a frame",
        "slopeDegrees": 5.0, "fps": 30, "scenes": scenes,
    ]
    return write(document, to: path, what: counts.joined(separator: ", ") + " frames")
}

// MARK: - export-walk-change, export-seated: the smooth-render notes' before-and-after media

/// Home's walk (young body, Steady, 5°) changing to `to` at 0.8 s, at 30 fps for `seconds`, as the pose source shows it (`blend`:
/// the new walk blends in, 1 November 2026) or as it showed it before (the new walk at once, at the phase shown), for
/// render_figure_pair.py.
func exportWalkChange(_ path: String, to: WalkParameters, label: String, blend: Bool, seconds: Double = 2.4) -> Int32 {
    let t0 = 800_000_000.0
    let change = t0 + 0.8
    var caches = RigPoseSource.Caches()
    var cut: RigPoseSource.Walk?
    var frames: [[[String: Any]]] = []
    for frame in 0..<Int((seconds * 30).rounded()) {
        let time = t0 + Double(frame) / 30
        if time < change - 1e-9 {
            frames.append(json(caches.walkingPose(WalkParameters(), at: time)))
        } else if blend {
            frames.append(json(caches.walkingPose(to, at: time)))
        } else {
            if cut == nil { cut = RigPoseSource.Walk(parameters: to, firstTime: time, phase: caches.walks.last!.phase(at: time)) }
            frames.append(json(cut!.pose(at: time)))
        }
    }
    let document: [String: Any] = [
        "state": "Home's walk (young body, Steady, 5°) changing to \(label) at 0.8 s, " + (blend ? "blended over 0.5 s" : "cut (before 1 November 2026)"),
        "slopeDegrees": 5.0, "fps": 30, "frames": frames,
    ]
    return write(document, to: path, what: "\(frames.count) frames")
}

/// The previous strip budget (until 1 November 2026): the strips at fine against `high`, the strips at coarse against `low`,
/// decided on every frame asked for; for the before-and-after media only.
struct LegacyStripBudget {
    var isCoarse = false
    mutating func pose(_ layout: (Double) -> FigurePose) -> FigurePose {
        if isCoarse {
            let pose = layout(6)
            guard pose.stripCount < 150 else { return pose }
            isCoarse = false
            return layout(3)
        }
        let pose = layout(3)
        guard pose.stripCount > 260 else { return pose }
        isCoarse = true
        return layout(6)
    }
}

/// The sit chain (`sit_idle` as the DEBUG preview plays it) at `rate` frames a second from `from` to `to` seconds, cut within the
/// strip budget (`legacy`: the rule until 1 November 2026, decided on every frame), for render_figure_pair.py.
func exportSeated(_ path: String, rate: Double, from: Double, to: Double, legacy: Bool) -> Int32 {
    let t0 = 800_000_000.0
    let walk = WalkParameters()
    var staged = RigPoseSource.Staged(parameters: walk, actions: FigureActions(program: .clip("sit_idle"), freezeAt: nil), firstTime: t0)
    var stage = FigureActionStage(program: .clip("sit_idle"), parameters: walk, clips: .bundled, states: FigureStates.bundled,
                                  stripTolerance: RigPoseSource.stripTolerance, time: t0)
    var old = LegacyStripBudget()
    var frames: [[[String: Any]]] = []
    var tolerances: [Double] = []
    for frame in 0...Int(((to - from) * rate).rounded()) {
        let time = t0 + from + Double(frame) / rate
        if legacy {
            stage.advance(to: time)
            let now = stage
            frames.append(json(old.pose { now.pose(stripTolerance: $0) }))
            tolerances.append(old.isCoarse ? 6 : 3)
        } else {
            frames.append(json(staged.pose(at: time)))
            tolerances.append(staged.budget.tolerance)
        }
    }
    let switches = zip(tolerances, tolerances.dropFirst()).filter { $0 != $1 }.count
    let document: [String: Any] = [
        "state": String(format: "sit_idle as the DEBUG preview plays it, %.2f to %.2f s at %.0f fps, ", from, to, rate)
            + (legacy ? "the strip budget until 1 November 2026" : "the steady strip budget"),
        "slopeDegrees": 5.0, "fps": rate, "frames": frames, "tolerances": tolerances,
    ]
    print("app-probe export-seated: \(switches) tolerance switches")
    return write(document, to: path, what: "\(frames.count) frames")
}

// MARK: - The clock's hold (3 November 2026)

/// One stretch of a scripted Home for `replayHold`: the figure asked for `frames` frames at 30 fps.
struct HoldStep {
    var posture: Posture
    var slope: SlopeTier = .steady
    var bodyTier: Int = 0
    var frames: Int
    /// The picture out of sight: the clock's other pauses (the app not active, a sheet over Home, scrolled away).
    var hidden = false
    /// When the focus session shown last ended, in seconds after the replay's start.
    var focusEnd: Double? = nil
    /// The figure travels along the line (a session's walking segment): the figure layer never holds then.
    var travels = false
}

/// What `replayHold` found.
struct HoldReplay {
    var drawn = 0, skipped = 0, hidden = 0
    var mismatches: [String] = []
}

/// Replays `steps` from `t0` at 30 fps through two pose sources and the clock's hold, called as `SceneAnimationClock` calls it.
/// `every` is asked at every frame in sight, as the clock asked before 3 November 2026. `held` is asked only at the frames the
/// hold lets through, with `resumesHold` on the first `stale` frames after a hold ends: the clock reads the flag when its body
/// runs, which can be a frame late. The held frame is drawn again once, at its own date, when the clock switches to it.
/// Mismatches: a frame drawn differently, or a frame left out that is not the one on screen.
func replayHold(_ steps: [HoldStep], every: RigPoseSource, held: RigPoseSource, stale: Int = 2, t0: Double = 3_000) -> HoldReplay {
    struct Subject: Equatable {
        let request: FigurePoseRequest
        let travels: Bool
    }
    var out = HoldReplay()
    var hold = SceneAnimationHold<Subject>()
    var onScreen: FigurePose?
    var wasHidden = false
    var resumesLeft = 0
    var k = 0
    for (index, step) in steps.enumerated() {
        for _ in 0..<step.frames {
            let time = t0 + Double(k) / 30
            k += 1
            var asked = request(sceneParameters(slope: step.slope, bodyTier: step.bodyTier, posture: step.posture), time: time)
            asked.focusEnd = step.focusEnd.map { t0 + $0 }
            var key = asked
            key.time = nil
            let subject = Subject(request: key, travels: step.travels)
            if step.hidden {
                // The clock pauses as before; the hold ends when the pause starts.
                if !wasHidden { hold.release() }
                wasHidden = true
                out.hidden += 1
                continue
            }
            wasHidden = false
            let before: FigurePose = every.pose(for: asked)
            if hold.heldDate(for: subject) != nil {
                out.skipped += 1
                if before != onScreen { out.mismatches.append("step \(index), frame \(k): a frame left out differs from the one on screen") }
                continue
            }
            if hold.resumes(subject) { resumesLeft = stale }
            var resumed = asked
            resumed.resumesHold = resumesLeft > 0
            resumesLeft = max(0, resumesLeft - 1)
            let now: FigurePose = held.pose(for: resumed)
            out.drawn += 1
            if now != before { out.mismatches.append("step \(index), frame \(k): drawn differently") }
            onScreen = now
            let settled: Bool = !step.travels && held.isSettled(asked)
            hold.drew(settled: settled ? subject : nil, at: Date(timeIntervalSinceReferenceDate: time))
            if let date = hold.heldDate(for: subject) {
                var again = asked
                again.time = date.timeIntervalSinceReferenceDate
                if held.pose(for: again) != now { out.mismatches.append("step \(index), frame \(k): the held frame drawn again differs") }
            }
        }
    }
    return out
}

/// Finds the stretch's hand-over for every walk the steps ask for, so no background task finds one during a replay.
func prepareHandovers(_ source: RigPoseSource, for steps: [HoldStep]) {
    guard let clip = source.stretch else { return }
    for step in steps {
        let walk = RigPoseSource.parameters(for: request(sceneParameters(slope: step.slope, bodyTier: step.bodyTier, posture: step.posture), time: 0))
        if !source.knowsHandover(walk, clip: clip) { source.prepareHandover(walk, clip: clip) }
    }
}

/// The bundled manifest with reading and resting drawing the drawn pose, as before 9 November 2026 (they sit on the ground since):
/// the clock's hold replays hold its drawn frames.
let drawnSeats: FigurePostures = {
    var manifest = FigurePostures.bundled
    manifest.figures["young"]?.postures["reading"] = .drawn
    manifest.figures["young"]?.postures["resting"] = .drawn
    return manifest
}()

/// The clock stops while nothing moves (`SceneAnimationHold`): a scripted Home through walking, reading, standing on two slopes,
/// out of sight, travelling, a session's end with its stretch, and a new body, replayed with every frame and with the hold.
/// Every frame drawn is the frame drawn before; every frame left out is the frame on screen; most frames of the drawn
/// postures are left out. The same holds with the trigger table on and with a posture of clips. Without `resumesHold` the walk
/// after a hold would cut, so the flag is needed.
func checkHold() {
    // Seconds from the start: 60 + 300 + 90 + 120 + 60 + 45 + 60 + 30 + 90 + 60 + 60 frames = 32.5 s before the session's end.
    let end = 32.5
    let steps: [HoldStep] = [
        HoldStep(posture: .walking, frames: 60),
        HoldStep(posture: .reading, frames: 300),                              // blends into the drawn pose, then held
        HoldStep(posture: .walking, frames: 90),                               // from the held pose: blended, as before
        HoldStep(posture: .standing, frames: 120),
        HoldStep(posture: .standing, slope: .care, frames: 60),              // a new slope: drawn once, held at once
        HoldStep(posture: .standing, slope: .care, frames: 45, hidden: true),
        HoldStep(posture: .standing, slope: .care, frames: 60),              // back in sight: drawn afresh, then held
        HoldStep(posture: .walking, slope: .care, frames: 30, hidden: true), // a change out of sight: no blend after, as before
        HoldStep(posture: .walking, slope: .care, frames: 90),
        HoldStep(posture: .resting, frames: 60, travels: true),                // travelling: every frame drawn
        HoldStep(posture: .resting, frames: 60),
        HoldStep(posture: .walking, frames: 150, focusEnd: end),              // the stretch after a session, then the walk
        HoldStep(posture: .reading, frames: 90, focusEnd: end),
        HoldStep(posture: .walking, bodyTier: 2, frames: 60, focusEnd: end),
    ]
    // The postures that draw the drawn pose hold (standing breathes since 4 November 2026; resting and reading sit on the ground
    // since 9 November, so the replays run on the manifest with them drawn, as before, and the bundled one holds nothing here).
    let drawnPostures = drawnSeats
    let staticFrames: Int = steps.filter { !$0.hidden && !$0.travels && drawnPostures.plan($0.posture.rawValue) == .drawn }
        .reduce(0) { $0 + max(0, $1.frames - 20) }
    func replay(_ make: () -> RigPoseSource, stale: Int = 2) -> HoldReplay {
        let every = make(), held = make()
        prepareHandovers(every, for: steps)
        prepareHandovers(held, for: steps)
        return replayHold(steps, every: every, held: held, stale: stale)
    }
    let product = replay { RigPoseSource(postures: drawnSeats) }
    expect(product.mismatches.isEmpty, "the hold: \(product.mismatches.prefix(5))")
    let bundled = replay { RigPoseSource() }
    expect(bundled.mismatches.isEmpty && bundled.skipped == 0, "the bundled manifest: every posture of the script moves, every frame as before: \(bundled.mismatches.prefix(3)), \(bundled.skipped)")
    expect(product.skipped >= staticFrames, "the hold leaves out most frames of the drawn postures: \(product.skipped) of at least \(staticFrames)")
    print("the clock's hold: \(product.drawn) frames drawn, \(product.skipped) left out (each the frame on screen), \(product.hidden) out of sight; every drawn frame as before")
    let prompt = replay({ RigPoseSource(postures: drawnSeats) }, stale: 1)
    expect(prompt.mismatches.isEmpty && prompt.skipped == product.skipped, "the hold with the flag on the first frame only: \(prompt.mismatches.prefix(3))")
    let unflagged = replay({ RigPoseSource(postures: drawnSeats) }, stale: 0)
    expect(!unflagged.mismatches.isEmpty, "without resumesHold the posture change after a hold would differ (it would cut)")
    print("without resumesHold: \(unflagged.mismatches.count) frames would differ (the walk after a hold would cut)")
    let triggered = replay { RigPoseSource(packs: .product, postures: drawnSeats) }
    expect(triggered.mismatches.isEmpty, "the hold with the trigger tables: \(triggered.mismatches.prefix(5))")
    expect(triggered.skipped > 0 && triggered.skipped == product.skipped,
           "with the trigger tables the same frames are left out (the stand breathes either way; a drawn reading figure holds): \(triggered.skipped)")
    // Release since 9 November 2026: every posture moves, so nothing is left out, and every frame is drawn as before.
    let release = replay { RigPoseSource(packs: FigurePoseSources.packs) }
    expect(release.mismatches.isEmpty && release.skipped == 0, "Release's figure moves in every posture: \(release.skipped) left out")
    let clips = FigurePostures.Clips(enter: "sit_down", hold: "sit_idle", exit: "stand_up", stillClip: "sit_idle", stillAt: 1)
    var manifest = drawnSeats
    manifest.figures["young"]?.postures["reading"] = .clips(clips)
    let seated = manifest.checked(against: .bundled)
    let sitting = replay { RigPoseSource(postures: seated) }
    expect(sitting.mismatches.isEmpty, "the hold with a posture of clips: \(sitting.mismatches.prefix(5))")
    expect(sitting.skipped < product.skipped, "a posture of clips is never held: \(sitting.skipped)")

    // The Metal path's display link stops by the same rule: the same script as mesh frames, every frame against the frames its
    // gate lets through (a frame that holds stops the link until the request changes; the next frame carries resumesHold).
    let meshEvery = RigPoseSource(postures: drawnSeats), meshHeld = RigPoseSource(postures: drawnSeats)
    prepareHandovers(meshEvery, for: steps)
    prepareHandovers(meshHeld, for: steps)
    var heldKey: FigurePoseRequest?, shownMesh: FigureMeshPose?, wasHidden = false, meshSkipped = 0, meshMismatches = 0, holdsDiffer = 0
    var k = 0
    for step in steps {
        for _ in 0..<step.frames {
            let time = 3_000 + Double(k) / 30
            k += 1
            var asked = request(sceneParameters(slope: step.slope, bodyTier: step.bodyTier, posture: step.posture), time: time)
            asked.focusEnd = step.focusEnd.map { 3_000 + $0 }
            var key = asked
            key.time = nil
            if step.hidden {
                if !wasHidden { heldKey = nil }
                wasHidden = true
                continue
            }
            wasHidden = false
            guard let before = meshEvery.meshPose(for: asked) else { meshMismatches += 1; continue }
            if heldKey == key {
                meshSkipped += 1
                if before.frame != shownMesh?.frame { meshMismatches += 1 }
                continue
            }
            var resumed = asked
            resumed.resumesHold = heldKey != nil
            guard let now = meshHeld.meshPose(for: resumed) else { meshMismatches += 1; continue }
            if now.frame != before.frame { meshMismatches += 1 }
            if now.holds != meshHeld.isSettled(asked) { holdsDiffer += 1 }
            shownMesh = now
            heldKey = now.holds && !step.travels ? key : nil
        }
    }
    expect(meshMismatches == 0, "the Metal path's hold: \(meshMismatches) frames differ from every frame's")
    expect(holdsDiffer == 0, "a mesh frame holds exactly when the Canvas clock's rule says so: \(holdsDiffer) differ")
    expect(meshSkipped == product.skipped, "the display link skips what the Canvas clock skips: \(meshSkipped) against \(product.skipped)")
    print("the Metal path's hold: \(meshSkipped) mesh frames left out, every drawn frame as before")
    let seatedTable = RigPoseSource(packs: .product, postures: drawnSeats)
    _ = seatedTable.meshPose(for: request(sceneParameters(posture: .reading), time: 3_000))
    expect(seatedTable.meshPose(for: request(sceneParameters(posture: .reading), time: 3_001))?.holds == true,
           "with the trigger table a drawn reading mesh frame holds (its long-seated cue waits for a seated hold)")
    // The UI tests' pin (DEBUG `-DVFigureAt 0`): the standing figure's clips stop at their first frame and the frame holds.
    let pinned = RigPoseSource(packs: .product)
    var frozen = request(sceneParameters(posture: .standing), time: 3_000)
    frozen.postureFreezeAt = 0
    let first = pinned.pose(for: frozen)
    expect(pinned.isSettled(frozen), "a posture's clips stopped at their first frame hold")
    frozen.time = 3_007
    expect(pinned.pose(for: frozen) == first, "the pinned standing figure shows the same frame 7 s later")
    expect(pinned.meshPose(for: frozen)?.holds == true, "and its mesh frame holds")

    // The hold's own rules.
    var hold = SceneAnimationHold<Int>()
    let t = Date(timeIntervalSinceReferenceDate: 5)
    expect(hold.heldDate(for: 1) == nil && !hold.resumes(1), "nothing held at first")
    hold.drew(settled: nil, at: t)
    expect(hold.heldDate(for: 1) == nil, "a moving frame is not held")
    hold.drew(settled: 1, at: t)
    expect(hold.heldDate(for: 1) == t && !hold.resumes(1), "a settled frame is held while its subject stays")
    expect(hold.heldDate(for: 2) == nil && hold.resumes(2), "a new subject draws, resuming from the held picture")
    hold.release()
    expect(hold.heldDate(for: 1) == nil && !hold.resumes(2), "out of sight: released")
    // Travelling: before the segment, during it, after it; a segment that goes nowhere does not move.
    let start = Date(timeIntervalSinceReferenceDate: 100)
    let travel = SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(60), from: 0.2, to: 0.6)
    expect(travel.moves(after: start.addingTimeInterval(-5)) && travel.moves(after: start.addingTimeInterval(30)), "a segment moves before and while it runs")
    expect(!travel.moves(after: start.addingTimeInterval(60)), "a segment that has ended does not move")
    expect(!SceneFocusTimer.Travel(interval: start...start.addingTimeInterval(60), from: 0.4, to: 0.4).moves(after: start), "a segment that goes nowhere")
    // The one rule both paths stop by (`FigureHold`): travelling never holds, and then the pose source is not even asked.
    expect(FigureHold.travels(showsGround: true, travel: travel, at: start) && !FigureHold.travels(showsGround: false, travel: travel, at: start)
        && !FigureHold.travels(showsGround: true, travel: nil, at: start), "FigureHold: a segment moves the figure only on a ground line")
    var asked = 0
    func settled() -> Bool { asked += 1; return true }
    expect(!FigureHold.mayStop(settled: settled(), showsGround: true, travel: travel, at: start) && asked == 0,
           "FigureHold: a travelling frame does not hold, and the pose source is not asked")
    expect(FigureHold.mayStop(settled: settled(), showsGround: true, travel: travel, at: start.addingTimeInterval(60)) && asked == 1,
           "FigureHold: a settled frame after its segment holds")
    expect(!FigureHold.mayStop(settled: false, showsGround: false, travel: travel, at: start), "FigureHold: a moving pose does not hold")
}

/// Each picture's own posture state (`FigurePoseRequest.picture`, 8 November 2026): a picture with its own draws exactly what a
/// picture without one draws alone (Home's frames unchanged: one picture through walking, reading, standing with the trigger
/// table, a session's end with its stretch, resting), and two moving pictures at once no longer take each other's postures for
/// changes: each draws what it draws alone, where with the shared state they blend into each other.
func checkPictures() {
    let script: [(Posture, Int, Double?)] = [(.walking, 60, nil), (.reading, 120, nil), (.walking, 90, nil), (.standing, 150, nil),
                                             (.walking, 150, 16), (.resting, 90, 16)]
    func asked(_ posture: Posture, _ k: Int, focusEnd: Double?, picture: FigurePicture?) -> FigurePoseRequest {
        var r = request(sceneParameters(posture: posture), time: 3_000 + Double(k) / 30)
        r.focusEnd = focusEnd.map { 3_000 + $0 }
        r.picture = picture
        return r
    }
    func alone(_ picture: FigurePicture?) -> [FigurePose] {
        let source = RigPoseSource(packs: .product)
        var out: [FigurePose] = [], k = 0
        for (posture, count, end) in script {
            for _ in 0..<count {
                out.append(source.pose(for: asked(posture, k, focusEnd: end, picture: picture)))
                k += 1
            }
        }
        return out
    }
    let shared = alone(nil)
    expect(alone(FigurePicture()) == shared, "pictures: a picture with its own state draws what one without draws (\(shared.count) frames)")
    // Two pictures at once: the script, and a reading figure beside it, asked at the same times.
    func together(_ a: FigurePicture?, _ b: FigurePicture?) -> (a: [FigurePose], b: [FigurePose]) {
        let source = RigPoseSource(packs: .product)
        var first: [FigurePose] = [], second: [FigurePose] = [], k = 0
        for (posture, count, end) in script {
            for _ in 0..<count {
                first.append(source.pose(for: asked(posture, k, focusEnd: end, picture: a)))
                second.append(source.pose(for: asked(.reading, k, focusEnd: nil, picture: b)))
                k += 1
            }
        }
        return (first, second)
    }
    let readingAlone: [FigurePose] = {
        let source = RigPoseSource(packs: .product)
        return (0..<shared.count).map { source.pose(for: asked(.reading, $0, focusEnd: nil, picture: nil)) }
    }()
    let own = together(FigurePicture(), FigurePicture())
    expect(own.a == shared && own.b == readingAlone, "pictures: two at once each draw what they draw alone")
    let mixed = together(nil, nil)
    let crossed = zip(mixed.a, shared).filter { $0 != $1 }.count + zip(mixed.b, readingAlone).filter { $0 != $1 }.count
    expect(crossed > 0, "pictures: with the one shared state the two pictures blend into each other")
    print("pictures: one picture's \(shared.count) frames as before; two at once each as alone (with the shared state \(crossed) frames would differ)")
}

/// The power and heat policy (`SceneEnergy`): Roger's cap with nothing to save, half of it under Low Power Mode or when seriously
/// hot, the still when critically hot (the context then stops the animation, SceneRenderingTests' `SceneEnergyTests`).
func checkEnergy() {
    for lowPower in [false, true] {
        for thermal in SceneEnergy.Thermal.allCases {
            let rate = SceneEnergy(lowPowerMode: lowPower, thermal: thermal).frameRate
            let expected: SceneEnergy.FrameRate = thermal == .critical ? .still : (lowPower || thermal == .serious ? .reduced : .full)
            expect(rate == expected, "energy: low power \(lowPower), \(thermal) gives \(rate)")
        }
    }
    expect(SceneEnergy.normal.frameRate == .full && SceneEnergy.FrameRate.full.minimumInterval == 1.0 / 30, "energy: Roger's cap by default")
    expect(SceneEnergy.FrameRate.reduced.minimumInterval == 2.0 / 30 && SceneEnergy.FrameRate.still.minimumInterval == nil
        && !SceneEnergy.FrameRate.still.animates, "energy: 15 fps reduced, no clock for the still")
    // The app's reading of the device (`SceneEnergyObserver` through `init(lowPowerMode:systemThermalState:)`): ProcessInfo's raw
    // values 0–3 in order, one this build does not know as serious.
    for thermal in SceneEnergy.Thermal.allCases {
        expect(SceneEnergy.Thermal(systemState: thermal.rawValue) == thermal, "energy: the system's \(thermal) read as itself")
    }
    expect(SceneEnergy.Thermal(systemState: 4) == .serious && SceneEnergy.Thermal(systemState: -1) == .serious, "energy: an unknown state reduces")
    expect(SceneEnergy(lowPowerMode: true, systemThermalState: 2).frameRate == .reduced, "energy: a reading's rate")
    // The Metal path's display link asks for the clock's rate (`FigureMetalPlayer.rate(for:)`).
    expect(FigurePlayback.FrameRate.every(SceneEnergy.FrameRate.full.minimumInterval) == .exactly(30)
        && FigurePlayback.FrameRate.every(SceneEnergy.FrameRate.reduced.minimumInterval) == .exactly(15)
        && FigurePlayback.FrameRate.every(SceneEnergy.FrameRate.still.minimumInterval) == nil, "energy: the display link's 30, 15 or nothing")
}

/// Home's figure alive and never stuck (10 November 2026; Roger on TestFlight 1594.2: "不够在手机里活动度，感觉有时候卡住了也不确
/// 定"), through Release's pose source:
/// - **A clock set back** (the device's clock moved back by hand or by the network): before, a standing Home drew the stage's last
///   pose until the clock caught up, a figure frozen for as long as the clock went back; now the stage goes on from where it was
///   (`RigPoseSource.Staged.offset`): every frame after the set-back moves, and the first follows the last before it.
/// - **A stage's seed** follows the second it starts (`RigPoseSource.Staged.seed(startingAt:)`): Home opened at another second picks
///   in another order; the same times give the same frames; a frozen stage (the UI tests' stills) draws the same still whenever
///   it starts.
/// - **Never still**: over a minute of a standing Home, some joint moves at least 1 pt (10.5 PSD px) in every second.
func checkHomeAlive() {
    let t0 = 5_000.0
    func standing(_ source: RigPoseSource, at time: Double, freezeAt: Double? = nil) -> FigurePose {
        var r = request(sceneParameters(posture: .standing), time: time)
        r.postureFreezeAt = freezeAt
        return source.pose(for: r)
    }
    // A clock set back by a minute after 5 s of standing.
    let product = RigPoseSource(packs: FigurePoseSources.packs)
    var before: [FigurePose] = []
    for k in 0..<150 { before.append(standing(product, at: t0 + Double(k) / 30)) }
    var after: [FigurePose] = []
    for k in 0..<90 { after.append(standing(product, at: t0 + 5 - 60 + Double(k) / 30)) }
    let still = zip(after, after.dropFirst()).filter { $0 == $1 }.count
    expect(still == 0, "home alive: \(still) of 89 frames after the clock was set back repeat the one before (frozen)")
    let jump = hypot(torsoCentre(after[0]).x - torsoCentre(before.last!).x, torsoCentre(after[0]).y - torsoCentre(before.last!).y)
    expect(jump < 5, "home alive: the first frame after the clock was set back follows the last before it (\(jump) px)")
    // Seeds: the same times give the same frames; another second, other picks; a frozen stage, the same still.
    func picks(startingAt start: Double) -> [String] {
        let source = RigPoseSource(packs: FigurePoseSources.packs)
        var out: [String] = [], last: [String] = []
        for k in 0..<(60 * 30) {
            _ = standing(source, at: start + Double(k) / 30)
            let tops = stageTops(source)
            for name in tops where !last.contains(name) && name != "idle_breathe" { out.append(name) }
            last = tops
        }
        return out
    }
    let here = picks(startingAt: t0), again = picks(startingAt: t0), elsewhere = picks(startingAt: t0 + 7)
    expect(here == again, "home alive: the same times give the same picks")
    expect(here != elsewhere, "home alive: Home opened at another second picks in another order (\(here) and \(elsewhere))")
    let frozen = [t0, t0 + 7, t0 + 123].map { start in standing(RigPoseSource(packs: FigurePoseSources.packs), at: start, freezeAt: 0) }
    expect(frozen.dropFirst().allSatisfy { $0 == frozen[0] }, "home alive: a frozen stage draws the same still whenever it starts")
    // Never still: in every second of a minute of standing, some joint (the head, a hand, the scarf's tip) moves at least 1 pt.
    let source = RigPoseSource(packs: FigurePoseSources.packs)
    var points: [[FigureJoints.Point]] = []
    for k in 0..<(60 * 30) {
        _ = standing(source, at: t0 + Double(k) / 30)
        guard let j = source.caches.withLock({ $0.stages.last?.stage.engineNow().joints() }) else { continue }
        points.append([j.head, j.arms[0].hand, j.arms[1].hand, j.scarf[j.scarf.count - 1]])
    }
    var stillest = Double.infinity
    for start in stride(from: 30, to: points.count - 30, by: 5) {
        var most = 0.0
        for joint in 0..<4 {
            let xs = points[start..<(start + 30)].map { $0[joint].x }, ys = points[start..<(start + 30)].map { $0[joint].y }
            most = max(most, hypot(xs.max()! - xs.min()!, ys.max()! - ys.min()!))
        }
        stillest = min(stillest, most)
    }
    expect(points.count == 60 * 30, "home alive: a stage every frame")
    print(String(format: "home alive: picks in the first minute %@; the stillest second moves %.1f PSD px (%.2f pt)",
                 here.joined(separator: ", "), stillest, stillest * 0.095))
    expect(stillest >= 10.5, "home alive: some part moves at least 1 pt in every second (\(stillest) px)")
}


// MARK: - A calm figure (13 November 2026)

/// What the stage the source drew last plays, and how its legs move: the clips on top of its tracks, its locomotion, and whether it
/// has left its posture (nil: no stage, the walk's rig draws).
func stageState(_ source: RigPoseSource) -> (clips: [String], locomotion: FigureActionPlayer.Locomotion, hasLeft: Bool)? {
    source.caches.withLock { c -> (clips: [String], locomotion: FigureActionPlayer.Locomotion, hasLeft: Bool)? in
        guard let staged = c.stages.last else { return nil }
        return (staged.stage.engine.playing.map(\.clip), staged.stage.engine.locomotion, staged.stage.hasLeft)
    }
}

/// One frame of `playCalm`: the posture asked for, what the stage drawn plays (empty while the walk's rig draws), its locomotion
/// (nil while the rig draws) and the torso's step since the frame before.
struct CalmFrame {
    var t: Double
    var posture: Posture
    var clips: [String]
    var locomotion: FigureActionPlayer.Locomotion?
    var hasLeft: Bool
    var step: Double
}

/// Frames of a script of (posture, seconds) from `t0`; a nil posture is the picture out of sight for that long.
func playCalm(_ source: RigPoseSource, _ script: [(Posture?, Double)], slope: SlopeTier = .steady, tier: Int = 0) -> [CalmFrame] {
    let t0 = 2_000.0, fps = 30.0
    var frames: [CalmFrame] = []
    var k = 0
    var last: (x: Double, y: Double)?
    for (posture, seconds) in script {
        guard let posture else {
            k += Int((seconds * fps).rounded())
            last = nil
            continue
        }
        for _ in 0..<Int((seconds * fps).rounded()) {
            let t = Double(k) / fps
            let pose = source.pose(for: request(sceneParameters(slope: slope, bodyTier: tier, posture: posture), time: t0 + t))
            let c = torsoCentre(pose)
            let state = stageState(source)
            let byStage = source.caches.withLock { !($0.transition == nil && $0.shown?.source.kind == .walk) }
            frames.append(CalmFrame(t: t, posture: posture, clips: byStage ? (state?.clips ?? []) : [], locomotion: byStage ? state?.locomotion : nil,
                                    hasLeft: state?.hasLeft ?? false, step: last.map { hypot(c.x - $0.x, c.y - $0.y) } ?? 0))
            last = c
            k += 1
        }
    }
    return frames
}

/// Roger, 13 November 2026 ("走着走着突然蹲下来，就是非常不自然"): the figure never sits down from a stride (the stride finishes, slows and
/// stops on a planted foot, the figure stands a beat, then lowers itself); rises, stands a beat and steps off instead of a blend
/// from the seat into mid-stride; and a posture change nobody watched (a cold launch, the picture out of sight) is not acted out.
func checkCalm() {
    let t0 = 2_000.0, fps = 30.0
    var walkStep = 0.0
    do {
        let walker = RigPoseSource()
        var last: (x: Double, y: Double)?
        for k in 0..<90 {
            let c = torsoCentre(walker.pose(for: request(sceneParameters(), time: t0 + Double(k) / fps)))
            if let last { walkStep = max(walkStep, hypot(c.x - last.x, c.y - last.y)) }
            last = c
        }
    }
    let bound = 1.5 * walkStep + 1
    func first(_ frames: [CalmFrame], from: Double = 0, _ test: (CalmFrame) -> Bool) -> Double? {
        frames.first { $0.t >= from && test($0) }?.t
    }

    // Walk -> resting and reading, watched: the stage takes over from the stride, stops, stands a beat, lowers itself.
    let down = FigureClipLibrary.bundled["sit_ground_down"]!
    expect(down.duration >= 2.5, "calm: the lowering is unhurried (\(down.duration) s)")
    for (slope, tier) in [(SlopeTier.go, 0), (.steady, 0), (.care, 1), (.recover, 2)] {
        for posture in [Posture.resting, .reading] {
            let label = "\(posture.rawValue) on \(slope.rawValue), body \(tier)"
            let run = playCalm(RigPoseSource(packs: .product), [(.walking, 1), (posture, 9)], slope: slope, tier: tier)
            let change = 1.0
            let stood = first(run, from: change) { $0.locomotion == .standing }
            let lowers = first(run, from: change) { $0.clips.contains("sit_ground_down") }
            expect(stood != nil && lowers != nil, "calm: \(label): it stops (\(String(describing: stood))) and lowers itself (\(String(describing: lowers)))")
            guard let stood, let lowers else { continue }
            expect(stood - change <= 1.6, "calm: \(label): the stride finishes and stops within \(stood - change) s")
            // (14 November 2026: the beat is the clip's own, so only a tick or two stand between the stop and the lowering)
            expect(lowers - stood >= FigureActionStage.standBeat - 0.05 && lowers - stood <= 0.3, "calm: \(label): stands \(lowers - stood) s before it lowers itself")
            expect(run.filter { $0.t >= change && $0.t < lowers && $0.locomotion != .standing }.allSatisfy { $0.clips.isEmpty },
                   "calm: \(label): no clip over a stride")
            let worst = run.filter { $0.t >= change && $0.t < lowers + 0.1 }.map(\.step).max() ?? 0
            expect(worst <= bound, "calm: \(label): the torso moves \(worst) px a frame on the way to the seat (the walk's \(walkStep))")
            print(String(format: "calm walk -> %@: stride stops %.2f s after the change, stands %.2f s, lowers itself for %.1f s (largest torso step %.1f px, the walk's %.1f)",
                         label, stood - change, lowers - stood, down.duration, worst, walkStep))
        }
    }
    // Walk -> standing: the stride stops on a planted foot too.
    do {
        let run = playCalm(RigPoseSource(packs: .product), [(.walking, 1), (.standing, 6)])
        let stood = first(run, from: 1) { $0.locomotion == .standing }
        expect(stood.map { $0 - 1 <= 1.6 } == true, "calm: walk -> standing: the stride stops (\(String(describing: stood)))")
        expect(run.filter { $0.t >= 1 && $0.locomotion != .standing && $0.t < (stood ?? 99) }.allSatisfy { $0.clips.isEmpty },
               "calm: walk -> standing: nothing over the stride")
        expect((run.filter { $0.t >= 1 }.map(\.step).max() ?? 0) <= bound, "calm: walk -> standing: no jump")
    }
    // Resting -> walking, watched: rise, stand a beat, step off, the walk's rig takes over.
    for (slope, tier) in [(SlopeTier.go, 0), (.recover, 2)] {
        let label = "on \(slope.rawValue), body \(tier)"
        let run = playCalm(RigPoseSource(packs: .product), [(.walking, 1), (.resting, 12), (.walking, 9)], slope: slope, tier: tier)
        let leave = 13.0
        let rose = first(run, from: leave) { $0.clips.contains("sit_ground_up") }
        let left = first(run, from: leave) { $0.hasLeft && $0.locomotion == .standing }
        let steps = first(run, from: leave) { $0.locomotion == .starting }
        let walks = first(run, from: leave) { $0.locomotion == nil && $0.posture == .walking }
        expect(rose != nil && left != nil && steps != nil && walks != nil,
               "calm: seat -> walk \(label): rose \(String(describing: rose)), stood \(String(describing: left)), stepped \(String(describing: steps)), walks \(String(describing: walks))")
        guard let left, let steps, let walks else { continue }
        // (14 November 2026: the rise ends in its balance, so the beat before the step is `stepOffBeat`)
        expect(steps - left >= FigureActionStage.stepOffBeat - 0.05 && steps - left <= FigureActionStage.stepOffBeat + 0.2, "calm: seat -> walk \(label): stands \(steps - left) s before the first step")
        let worst = run.filter { $0.t >= left }.map(\.step).max() ?? 0
        expect(worst <= bound, "calm: seat -> walk \(label): the torso moves \(worst) px a frame from the stand to the stride (the walk's \(walkStep))")
        print(String(format: "calm resting -> walk %@: rises (%.1f s), stands %.2f s, steps off %.2f s later, the rig walks %.1f s after the change (largest torso step %.1f px)",
                     label, left - leave, steps - left, walks - steps, walks - leave, worst))
    }

    // Coming into sight: a cold launch, the app back from the background, a sheet closing over the picture.
    for posture in [Posture.resting, .reading, .standing] {
        let hold: String = posture == .resting ? "sit_ground_idle" : posture == .reading ? "read_ground_idle" : "idle_breathe"
        // A cold launch: the first frame is in the posture, and no frame of the next 12 s lowers it.
        let coldSource = RigPoseSource(packs: .product)
        let clock = ContinuousClock()
        let cold = clock.measure { _ = coldSource.pose(for: request(sceneParameters(posture: posture), time: t0 - 50)) }
        let coldMs = (Double(cold.components.seconds) + Double(cold.components.attoseconds) * 1e-18) * 1000
        print(String(format: "calm: the first frame of a cold launch on %@ takes %.1f ms (the settled stage runs its enter chain first; Linux, optimized)", posture.rawValue as NSString, coldMs))
        expect(coldMs < 250, "calm: a cold launch on \(posture.rawValue): the first frame takes \(coldMs) ms")
        let launch = playCalm(RigPoseSource(packs: .product), [(posture, 12)])
        expect(launch[0].clips == [hold], "calm: a cold launch of \(posture.rawValue): the hold at the first frame (\(launch[0].clips))")
        expect(launch.allSatisfy { !$0.clips.contains("sit_ground_down") }, "calm: a cold launch of \(posture.rawValue) never sits down")
        // Away (30 s with no frame), the posture changed meanwhile: it is already there when the picture comes back.
        let away = playCalm(RigPoseSource(packs: .product), [(.walking, 3), (nil, 30), (posture, 12)])
        let back = away.first { $0.t >= 33 }
        expect(back.map { $0.clips == [hold] } == true, "calm: \(posture.rawValue) after 30 s out of sight: the hold at once (\(String(describing: back?.clips)))")
        expect(away.filter { $0.t >= 33 }.allSatisfy { !$0.clips.contains("sit_ground_down") && $0.locomotion != .stopping && $0.locomotion != .starting },
               "calm: \(posture.rawValue) after 30 s out of sight: not acted out")
        // Seated and away, the posture changes to walking meanwhile: no stand-up is played for a change nobody watched.
        if posture != .standing {
            let walkAfter = playCalm(RigPoseSource(packs: .product), [(posture, 12), (nil, 30), (.walking, 3)])
            expect(walkAfter.filter { $0.t >= 42 }.allSatisfy { !$0.clips.contains("sit_ground_up") && $0.locomotion == nil },
                   "calm: the walk after \(posture.rawValue) and 30 s away: no stand-up")
            // The same posture before and after the gap: the stage goes on (no new stage), it neither sits down again nor restarts.
            let same = RigPoseSource(packs: .product)
            _ = playCalm(same, [(posture, 12)])
            let stagesBefore = same.caches.withLock { $0.stages.count }
            let again = playCalm(same, [(nil, 42.0), (posture, 3)])
            expect(again.allSatisfy { !$0.clips.contains("sit_ground_down") && !$0.clips.contains("sit_ground_up") }, "calm: \(posture.rawValue) after a gap: the seat is kept")
            expect(same.caches.withLock { $0.stages.count } == stagesBefore, "calm: \(posture.rawValue) after a gap: the same stage")
        }
    }
    // Left as it was, and reported (not asserted): the walk's stretch at a focus session's end still cuts from the stride to the stand
    // (a function of the session's end alone, `Stretch`; the session's end is its cause).
    do {
        let source = RigPoseSource(packs: .product)
        var last: (x: Double, y: Double)?, worst = 0.0
        for k in 0..<75 {
            var r = request(sceneParameters(), time: t0 + Double(k) / fps)
            if k >= 30 { r.focusEnd = t0 + 1 }
            let c = torsoCentre(source.pose(for: r))
            if let last, k >= 29 && k <= 33 { worst = max(worst, hypot(c.x - last.x, c.y - last.y)) }
            last = c
        }
        print(String(format: "calm (left as it was) walk -> focus-end stretch: the torso's step at the cut %.1f px (the walk's own %.1f)", worst, walkStep))
    }
    // A sheet that hides the picture while the figure walks, the posture changing to resting beneath it: already seated afterwards.
    let sheet = playCalm(RigPoseSource(packs: .product), [(.walking, 3), (nil, 20), (.resting, 8)])
    expect(sheet.filter { $0.t >= 23 }.allSatisfy { !$0.clips.contains("sit_ground_down") }, "calm: a sheet over the walk, resting beneath: already seated")
}


/// `report-transitions` (13 November 2026): what the posture changes of Release's figure are, per slope tier and body (`reference`,
/// `middle`, `old`; the tiers' body shapes 0, 1 and 2), as numbers: walk -> resting and resting -> walk, watched. For each: how
/// long the stride takes to stop (nil: the stage never walked, the stride was cut), how long the figure stands before it lowers
/// itself, how long the lowering lasts, the time from the change to the seat held, the time from leaving the seat to the walk
/// alone, and the torso's largest step in a frame (PSD px; Home draws 0.095 pt per px) in the window of each change. Runs on any
/// checkout that has `PostureMapper`'s postures and the pose source, so it reports the before and the after of a change.
func reportTransitions() -> Int32 {
    let t0 = 2_000.0, fps = 30.0
    /// One point for each part of the legs and the torso: the centre of its first strip's source rectangle through the strip's
    /// transform (the scarf, the hair and the arms sway and swing on their own, whatever the posture).
    func lowerPoints(_ pose: FigurePose) -> [FigurePart: (x: Double, y: Double)] {
        var out: [FigurePart: (x: Double, y: Double)] = [:]
        for part in pose.parts where !part.isHidden {
            guard [FigurePart.shoeNear, .shoeFar, .shinNear, .shinFar, .thighNear, .thighFar, .torso].contains(part.part),
                  let strip = part.strips.first else { continue }
            out[part.part] = strip.transform.apply(x: strip.source.x + strip.source.width / 2, y: strip.source.y + strip.source.height / 2)
        }
        return out
    }
    func largestStep(_ a: [FigurePart: (x: Double, y: Double)]?, _ b: [FigurePart: (x: Double, y: Double)]) -> Double {
        guard let a else { return 0 }
        return b.map { part, q in a[part].map { hypot(q.x - $0.x, q.y - $0.y) } ?? 0 }.max() ?? 0
    }
    print("slope   body       | walk -> resting: stop stand lower seated | resting -> walk: up stand-to-step walks | largest leg or torso step in a frame, px: down | up | the walk's own")
    for slope in SlopeTier.allCases {
        for (tier, id) in [(0, "reference"), (1, "middle"), (2, "old")] {
            guard let body = id == "reference" ? FigureBody.reference : FigureBody.bundled(id) else { continue }
            func run(_ script: [(Posture, Double)]) -> [(t: Double, posture: Posture, clips: [String], loco: FigureActionPlayer.Locomotion?, left: Bool, step: Double)] {
                let source = RigPoseSource(packs: FigurePoseSources.packs, body: body)
                var out: [(t: Double, posture: Posture, clips: [String], loco: FigureActionPlayer.Locomotion?, left: Bool, step: Double)] = []
                var k = 0
                var last: [FigurePart: (x: Double, y: Double)]?
                for (posture, seconds) in script {
                    for _ in 0..<Int((seconds * fps).rounded()) {
                        let t = Double(k) / fps
                        let c = lowerPoints(source.pose(for: request(sceneParameters(slope: slope, bodyTier: tier, posture: posture), time: t0 + t)))
                        let state = source.caches.withLock { c -> (clips: [String], loco: FigureActionPlayer.Locomotion, left: Bool)? in
                            c.stages.last.map { ($0.stage.engine.playing.map(\.clip), $0.stage.engine.locomotion, $0.stage.hasLeft) }
                        }
                        let rig = source.caches.withLock { $0.transition == nil && $0.shown?.source.kind == .walk }
                        out.append((t, posture, rig ? [] : (state?.clips ?? []), rig ? nil : state?.loco, state?.left ?? false,
                                    largestStep(last, c)))
                        last = c
                        k += 1
                    }
                }
                return out
            }
            let walkOnly = run([(.walking, 3)]).map(\.step).max() ?? 0
            let down = run([(.walking, 1), (.resting, 10)])
            let stood = down.first { $0.t >= 1 && $0.loco == .standing }?.t
            let lowers = down.first { $0.t >= 1 && $0.clips.contains("sit_ground_down") }?.t
            let seated = down.first { $0.t >= 1 && $0.clips == ["sit_ground_idle"] }?.t
            let jumpDown = down.filter { $0.t >= 1 && $0.t < (seated ?? 11) }.map(\.step).max() ?? 0
            let up = run([(.walking, 1), (.resting, 12), (.walking, 12)])
            let rose = up.first { $0.t >= 13 && $0.left && $0.loco == .standing }?.t
            let steps = up.first { $0.t >= 13 && $0.loco == .starting }?.t
            let walks = up.first { $0.t >= 13 && $0.loco == nil && $0.posture == .walking && $0.clips.isEmpty }?.t
            let jumpUp = up.filter { $0.t >= 13 }.map(\.step).max() ?? 0
            func f(_ v: Double?, from: Double = 0) -> String { v.map { String(format: "%5.2f", $0 - from) } ?? "  nil" }
            let standFor: Double? = lowers.flatMap { l in stood.map { l - $0 } }
            let lowerFor: Double? = lowers.map { _ in FigureClipLibrary.bundled["sit_ground_down"]!.duration }
            let stepsAfter: Double? = steps.flatMap { s in rose.map { s - $0 } }
            let walksAfter: Double? = walks.map { $0 - 13 }
            let jumps = String(format: "%6.1f | %6.1f | %5.1f", jumpDown, jumpUp, walkOnly)
            print("\(slope.rawValue.padding(toLength: 7, withPad: " ", startingAt: 0)) \(id.padding(toLength: 10, withPad: " ", startingAt: 0)) | "
                  + "\(f(stood, from: 1)) \(f(standFor)) \(f(lowerFor)) \(f(seated, from: 1)) | \(f(rose, from: 13)) \(f(stepsAfter)) \(f(walksAfter)) | " + jumps)
        }
    }
    // The walk's stretch at a focus session's end (left as it was): the walk is cut to the stand at the session's end.
    for slope in [SlopeTier.steady, .recover] {
        let source = RigPoseSource(packs: FigurePoseSources.packs)
        var last: [FigurePart: (x: Double, y: Double)]?, cut = 0.0, own = 0.0
        for k in 0..<90 {
            var r = request(sceneParameters(slope: slope), time: t0 + Double(k) / fps)
            if k >= 30 { r.focusEnd = t0 + 1 }
            let now = lowerPoints(source.pose(for: r))
            let step = largestStep(last, now)
            if k == 30 { cut = step } else if k < 30 { own = max(own, step) }
            last = now
        }
        print(String(format: "focus end while walking on %@ (left as it was): the leg and torso step at the cut %.1f px (the walk's own %.1f)", slope.rawValue as NSString, cut, own))
    }
    return 0
}


// MARK: - main

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "check":
    exit(check())
case "report-transitions":
    exit(reportTransitions())
case "export-focus-end" where arguments.count >= 2:
    exit(exportFocusEnd(arguments[1]))
case "export-clips" where arguments.count >= 2:
    exit(exportClips(arguments[1]))
case "measure":
    exit(measure())
case "clips":
    exit(clipCosts(tolerances: [3, 4, 5, 6], adaptive: arguments.contains("--adaptive")))
case "shimmer":
    let rate = arguments.firstIndex(of: "--rate").flatMap { arguments.indices.contains($0 + 1) ? Double(arguments[$0 + 1]) : nil } ?? 30
    let out = arguments.dropFirst().first { $0.hasSuffix(".json") }
    let status = shimmer(out, fps: rate)
    exit(failures == 0 ? status : 1)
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
        : arguments[2] == "triggers" ? .triggers(youngSteadyStanding) : .clip(arguments[2])
    exit(exportActions(arguments[1], program: program, seconds: Double(arguments[3]) ?? 5,
                       freezeAt: arguments.count >= 5 ? Double(arguments[4]) : nil))
case "export-walk-change" where arguments.count >= 2:
    // The body tier 0 -> 2 change: the young figure to a stooping one, the clearest of Home's changes.
    let older = RigPoseSource.walk(for: request(sceneParameters(bodyTier: 2), time: nil))!
    exit(exportWalkChange(arguments[1], to: older, label: "body tier 2 (older)", blend: !arguments.contains("cut")))
case "export-seated" where arguments.count >= 2:
    func value(_ flag: String, _ fallback: Double) -> Double {
        arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? Double(arguments[$0 + 1]) : nil } ?? fallback
    }
    exit(exportSeated(arguments[1], rate: value("--rate", 50), from: value("--from", 0.4), to: value("--to", 0.8),
                      legacy: arguments.contains("--legacy-budget")))
case "export" where arguments.count >= 2:
    exit(export(arguments[1], frames: arguments.count >= 3 ? Int(arguments[2]) ?? 90 : 90))
case "export-walk" where arguments.count >= 2:
    // export-walk OUT.json [--slope flat|gentle|uphill|steep] [--body ROW] [--rate HZ] [--seconds S] [--tolerance PX]
    func option(_ flag: String) -> String? {
        arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }
    guard let slope = SlopeTier(rawValue: option("--slope") ?? "gentle") else {
        print("app-probe export-walk: --slope is one of \(SlopeTier.allCases.map(\.rawValue).joined(separator: ", "))")
        exit(2)
    }
    exit(exportWalk(arguments[1], slope: slope, bodyTier: option("--body").flatMap { Int($0) } ?? 0,
                    rate: option("--rate").flatMap { Double($0) } ?? 30, seconds: option("--seconds").flatMap { Double($0) } ?? 1.1,
                    tolerance: option("--tolerance").flatMap { Double($0) }))
case "export-alive" where arguments.count >= 2:
    // export-alive OUT.json [FPS] [FROM-TO ...] [--script alive|sit|tour]: the windows (seconds) whose poses are written; none:
    // every frame's.
    var rest = Array(arguments.dropFirst(2)), scriptName = "alive"
    if let k = rest.firstIndex(of: "--script"), rest.indices.contains(k + 1) {
        scriptName = rest[k + 1]
        rest.removeSubrange(k...(k + 1))
    }
    guard let script = aliveScripts[scriptName] else {
        print("app-probe export-alive: --script is one of \(aliveScripts.keys.sorted().joined(separator: ", "))")
        exit(2)
    }
    let fps = rest.first.flatMap { Double($0) } ?? 30
    let windows: [ClosedRange<Double>] = rest.dropFirst().compactMap { spec in
        let ends = spec.split(separator: "-").compactMap { Double($0) }
        return ends.count == 2 && ends[0] <= ends[1] ? ends[0]...ends[1] : nil
    }
    exit(exportAlive(arguments[1], fps: fps, script: script, windows: windows.isEmpty ? [0...1e9] : windows,
                     what: scriptName == "alive" ? "export-alive" : "export-alive --script \(scriptName)"))
case "export-sit" where arguments.count >= 2:
    // export-sit OUT.json [--slope TIER] [--fps F] [FROM-TO ...]: walking, resting and reading on the ground, walking (sitScript).
    var slope: SlopeTier = .steady, fps = 30.0, windows: [ClosedRange<Double>] = [], body = FigureBody.reference
    var rest = Array(arguments.dropFirst(2))
    while let first = rest.first {
        rest.removeFirst()
        if first == "--slope", let value = rest.first { slope = SlopeTier(rawValue: value) ?? slope; rest.removeFirst() }
        else if first == "--body", let id = rest.first {
            guard let found = FigureBody.bundled(id) ?? (try? FigureBody.load(contentsOf: bodyURL(id))) else {
                print("export-sit: --body names no body (FigureRig's resources or App/Debug/FigureBodies)")
                exit(2)
            }
            body = found
            rest.removeFirst()
        }
        else if first == "--fps", let value = rest.first { fps = Double(value) ?? fps; rest.removeFirst() }
        else {
            let ends = first.split(separator: "-").compactMap { Double($0) }
            if ends.count == 2 && ends[0] <= ends[1] { windows.append(ends[0]...ends[1]) }
        }
    }
    exit(exportAlive(arguments[1], fps: fps, script: sitScript, windows: windows.isEmpty ? [0...1e9] : windows, slope: slope, what: "export-sit", body: body))
case "export-home" where arguments.count >= 3, "export-cell" where arguments.count >= 2:
    // export-home OUT.json SCRIPT [--slope TIER] [--fps N] [--before] [--body ID] [--clip NAME] [--pick CLIP] [CELL ...]
    //     [FROM-TO ...]; SCRIPT "walking:3,standing:45".
    // export-cell OUT.json --posture walking|standing|resting|reading|running [--seconds S] [the same options]: one posture for S
    //     seconds (default 30), Home opened on it.
    // CELL (HomeCell): --band high|steady|low|drained, --level child|middle|old|none (the body follows the level as Release
    //     picks it, unless --body), --recovering, --seed N (Home opened N seconds later: another run of the seeded picks and
    //     stops), --floor (decision 2's floor, Release's own since SceneRendering 3.26.0: no change).
    let what: String = arguments[0]
    var script: [(Posture, Double)] = what == "export-cell" ? [] : arguments[2].split(separator: ",").compactMap { item in
        let parts = item.split(separator: ":")
        guard parts.count == 2, let seconds = Double(parts[1]) else { return nil }
        // "away:30": the picture out of sight for 30 s (no frames asked for), then the next posture.
        if parts[0] == "away" { return (.standing, -seconds) }
        guard let posture = Posture(rawValue: String(parts[0])) else { return nil }
        return (posture, seconds)
    }
    var slope = SlopeTier.steady, fps = 30.0, before = false, windows: [ClosedRange<Double>] = [], body: FigureBody? = nil
    var clip: String?, pick: String? = nil, cell = HomeCell(), seed = 0, posture: Posture?, seconds = 30.0
    var rest = Array(arguments.dropFirst(what == "export-cell" ? 2 : 3))
    func value(_ flag: String) -> String {
        guard let first = rest.first else {
            print("\(what): \(flag) needs a value")
            exit(2)
        }
        rest.removeFirst()
        return first
    }
    while let argument = rest.first {
        rest.removeFirst()
        switch argument {
        case "--slope": slope = rest.first.flatMap { SlopeTier(rawValue: $0) } ?? slope; if !rest.isEmpty { rest.removeFirst() }
        case "--fps": fps = rest.first.flatMap { Double($0) } ?? fps; if !rest.isEmpty { rest.removeFirst() }
        case "--pick": pick = rest.first; if !rest.isEmpty { rest.removeFirst() }
        case "--before": before = true
        case "--body":
            // Another body's table (`figure-body-<id>.json`): FigureRig's bundle, else App/Debug/FigureBodies (TEST-ONLY bodies).
            guard let id = rest.first, let found = FigureBody.bundled(id) ?? (try? FigureBody.load(contentsOf: bodyURL(id))) else {
                print("\(what): --body names no body (FigureRig's resources or App/Debug/FigureBodies)")
                exit(2)
            }
            body = found
            rest.removeFirst()
        case "--clip":
            clip = rest.first
            if !rest.isEmpty { rest.removeFirst() }
        case "--band":
            guard let band = SpiritBand(rawValue: value(argument)) else {
                print("\(what): --band is one of \(SpiritBand.allCases.map(\.rawValue).joined(separator: ", "))")
                exit(2)
            }
            cell.band = band
        case "--level":
            let name = value(argument)
            guard name == "none" || FigureAgeLevel(rawValue: name) != nil else {
                print("\(what): --level is one of \(FigureAgeLevel.allCases.map(\.rawValue).joined(separator: ", ")), none")
                exit(2)
            }
            cell.level = FigureAgeLevel(rawValue: name)
        case "--recovering": cell.recovering = true
        case "--floor": cell.floor = true
        case "--seed":
            guard let n = Int(value(argument)), abs(n) < 1_000_000_000 else {
                print("\(what): --seed is a whole number of seconds")
                exit(2)
            }
            seed = n
        case "--posture":
            guard let named = Posture(rawValue: value(argument)) else {
                print("\(what): --posture is one of \(Posture.allCases.map(\.rawValue).joined(separator: ", "))")
                exit(2)
            }
            posture = named
        case "--seconds":
            guard let s = Double(value(argument)), s > 0, s.isFinite else {
                print("\(what): --seconds is a positive number")
                exit(2)
            }
            seconds = s
        default:
            let ends = argument.split(separator: "-").compactMap { Double($0) }
            if ends.count == 2 && ends[0] <= ends[1] { windows.append(ends[0]...ends[1]) }
        }
    }
    if what == "export-cell" {
        guard let posture else {
            print("export-cell: --posture names the posture Home is opened on")
            exit(2)
        }
        script = [(posture, seconds)]
    }
    guard !script.isEmpty else {
        print("export-home: SCRIPT is postures and seconds, e.g. walking:3,standing:45")
        exit(2)
    }
    if let pick, FigureClipLibrary.bundled[pick] == nil {
        print("\(what): --pick is a bundled clip, not \(pick)")
        exit(2)
    }
    let drawnBody: FigureBody = body ?? cell.level.map { HomeCell.body(level: $0) } ?? .reference
    exit(exportHome(arguments[1], script: script, slope: slope, fps: fps, before: before, windows: windows, body: drawnBody, clip: clip,
                    pick: pick, cell: cell, seed: seed))
case "measure-alive":
    exit(measureAlive())
case "export-run" where arguments.count >= 2:
    // export-run OUT.json [--slope flat|gentle|uphill|steep] [--body ROW] [--seconds S] [--fps F] [--script NAME]
    func option(_ flag: String) -> String? {
        arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }
    guard let slope = SlopeTier(rawValue: option("--slope") ?? "gentle") else {
        print("app-probe export-run: --slope is one of \(SlopeTier.allCases.map(\.rawValue).joined(separator: ", "))")
        exit(2)
    }
    let script = option("--script").flatMap { runScripts[$0] }
    if option("--script") != nil && script == nil {
        print("app-probe export-run: --script is one of \(runScripts.keys.sorted().joined(separator: ", "))")
        exit(2)
    }
    exit(exportRun(arguments[1], slope: slope, bodyTier: option("--body").flatMap { Int($0) } ?? 0,
                   seconds: option("--seconds").flatMap { Double($0) } ?? 2.1, fps: option("--fps").flatMap { Double($0) } ?? 30,
                   script: script))
case "check-reach":
    // Only the figure's reach round its ground point (`FigureReach`, picture.swift), with the table it measures, as Swift.
    checkFigureReach()
    print(failures == 0 ? "check-reach: all passed" : "check-reach: \(failures) failed")
    exit(failures == 0 ? 0 : 1)
case "check-picture":
    // Only the picture's composition and the shadows (picture.swift): the quick loop for retuning SceneLayoutMetrics.
    checkPicture()
    checkLivingShadow()
    print(failures == 0 ? "check-picture: all passed" : "check-picture: \(failures) failed")
    exit(failures == 0 ? 0 : 1)
case "export-layout" where arguments.count >= 2:
    // Every family's layout, for tools/watercolor-art/check_scene_picture.py (picture.swift); `run.sh check` runs that script on it.
    exit(exportLayout(arguments[1]))
case "export-coast" where arguments.count >= 3:
    // The coast's layers and his drawings in a list of pictures, for tools/coast/probe.py (coast.swift).
    exit(exportCoast(arguments[1], to: arguments[2]))
case "export-widgets" where arguments.count >= 2:
    // The living widget's picture, for tools/watercolor-art/render_living_widget.py (widgets.swift); `run.sh check` runs that on it.
    exit(exportWidgets(arguments[1]))
case "stand-frames" where arguments.count >= 2:
    exit(standFrames(arguments[1]))
case "release-poses":
    for line in releasePoses() { print(line) }
    // What the by-age cases drew, on stderr (the digests on stdout are the fixture's lines).
    for (name, seen) in releasePosesSeen.sorted(by: { $0.key < $1.key }) {
        FileHandle.standardError.write(Data("# \(name) draws \(seen.sorted().joined(separator: ", "))\n".utf8))
    }
    exit(0)
default:
    print("usage: run.sh check | measure | clips [--adaptive] | shimmer [OUT.json] [--rate HZ] | export OUT.json [frames] | export-walk OUT.json [--slope TIER] [--body ROW] [--rate HZ] [--seconds S] [--tolerance PX] | export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT] | export-focus-end OUT.json | export-clips OUT.json | export-walk-change OUT.json [cut] | export-seated OUT.json [--rate HZ] [--from S] [--to S] [--legacy-budget] | export-run OUT.json [--slope TIER] [--body ROW] [--seconds S] [--fps F] [--script walk-run-walk|run-stand-run] | export-alive OUT.json [FPS] [FROM-TO ...] [--script alive|sit|tour] | export-sit OUT.json [--slope TIER] [--fps F] [FROM-TO ...] | export-home OUT.json SCRIPT [--slope TIER] [--fps N] [--before] [--body ID] [--clip NAME] [--pick CLIP] [CELL] [FROM-TO ...] | export-cell OUT.json --posture P [--seconds S] [OPTIONS] | measure-alive | report-transitions | check-picture | check-reach | export-layout OUT.json | export-coast CASES.json OUT.json | export-widgets OUT.json | stand-frames LIST.json | release-poses")
    exit(2)
}
