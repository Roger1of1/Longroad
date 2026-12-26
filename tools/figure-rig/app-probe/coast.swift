import FigureRig
import Foundation
import SceneEngine

// The coast off the Mac (25 December 2026): SceneRendering's `SceneCoastLayout`, `SceneCoastLight`, `SceneDaylight` and the drawn
// figure's player are pure, so the probe links them and gives their numbers for a list of pictures; tools/coast/probe.py lays the baked
// art and the drawn frames by them, as `WatercolorCoast` and `WatercolorFigureLayer` do, into pictures to look at and to check.
//
//   run.sh export-coast CASES.json OUT.json    what stands where in each picture, tick by tick
//   run.sh stand-frames LIST.json              drawn frames stood on their slope (`SceneFrameGround`), RGBA files in and out

/// One picture asked for. Left out: the scene Home's composition on a 402 x 874 pt screen, a known road and sky, at rest.
private struct CoastCase: Decodable {
    let name: String
    let size: [Double]?
    let bottomInset: Double?
    let composition: String?
    /// The scene's insets, shares of the picture: top, leading, bottom, trailing.
    let insets: [Double]?
    let slope: String
    let position: Double?
    /// Whose drawings; "none", a picture of the backdrop alone.
    let age: String?
    /// What he does and for how many seconds before the picture, one after the other ("walking:3"); the last goes on.
    let script: [String]?
    let tired: Bool?
    let weather: String?
    let knowsRoad: Bool?
    let minute: Double
    let tower: Double?
    /// How far the road has gone back (points); nil, what he has covered in the script.
    let gone: Double?
    /// How many ticks, 30 a second, from the script's end on; 1 by default.
    let ticks: Int?
}

private struct CoastCases: Decodable {
    let cases: [CoastCase]
}

private func pair(_ point: CGPoint) -> [Double] { [Double(point.x), Double(point.y)] }

/// Where a row stands, and its first copy once the road has gone back `gone`.
private func numbers(_ row: SceneCoastLayout.Row) -> [String: Any] {
    [
        "length": Double(row.length), "depth": Double(row.depth), "copies": row.copies, "mirrors": row.mirrors, "deep": Double(row.deep),
        "top": Double(row.top), "fall": Double(row.fall), "period": Double(row.period), "isInSight": row.isInSight,
    ]
}

private func numbers(_ frame: SceneFramePlayhead.Frame) -> [Any] { [frame.clip, frame.index] }

private let coastWeathers: [String: Weather] = ["clear": .clear, "cloudy": .cloudy, "rain": .rain]

/// The pool under the rig's still of `body`, as `WatercolorPathShadow` lays it on the path (points).
private func pool(
    posture: Posture, slope: SlopeTier, layout: PlaceholderLayout, position: Double, body: FigureBody?, weather: Weather?,
    daylight: SceneDaylight
) -> [String: Any] {
    let source = RigPoseSource(packs: FigurePoseSources.packs, body: body ?? .reference)
    let parameters: SceneParameters = sceneParameters(slope: slope, posture: posture)
    let pose: FigurePose = source.pose(
        for: FigurePoseRequest(parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: nil)
    )
    let height: Double = FigurePartArt.figureHeight * FigureBodyFit.heightRatio(of: body)
    let light = FigureGroundShadow.Light(
        side: Double(layout.weatherPlace(figureAt: position).side), glow: daylight.glow, night: daylight.night, weather: weather
    )
    let lit: FigureGroundShadow = FigureGroundShadow
        .pool(under: pose, slopeDegrees: layout.figureSlopeDegrees, bodyHeight: height).lit(by: light).onPath
    let placed = FigurePlacement.scene(layout, at: position, bodyScale: FigureBodyFit.scale(of: body))
    let along: Double = lit.center * placed.pointsPerUnit
    let middle = CGPoint(x: Double(placed.origin.x) + along, y: Double(placed.origin.y) - along * tan(layout.slopeRadians))
    return [
        "middle": pair(middle), "length": lit.length * placed.pointsPerUnit, "depth": lit.depth * placed.pointsPerUnit,
        "strength": lit.strength,
    ]
}

/// Every picture of `cases`, by the app's own layout, light and player. A composition this tree does not have is left out, by name.
func exportCoast(_ cases: String, to path: String) -> Int32 {
    do {
        let asked: [CoastCase] = try JSONDecoder().decode(CoastCases.self, from: Data(contentsOf: URL(fileURLWithPath: cases))).cases
        let table: SceneCoastTable = try SceneCoastTable.read(Data(contentsOf: URL(fileURLWithPath: "App/Coast/coast.json")))
        let frames: SceneFrameTable = try SceneFrameTable.read(Data(contentsOf: URL(fileURLWithPath: "App/DrawnHome/drawn-home.json")))
        var pictures: [[String: Any]] = []
        for one in asked {
            guard let composition = SceneComposition(rawValue: one.composition ?? SceneComposition.fullScreen.rawValue) else {
                print("export-coast: \(one.name) is left out: this tree has no composition \(one.composition ?? "")")
                continue
            }
            pictures.append(coastPicture(one, composition: composition, table: table, frames: frames))
        }
        return write(["pictures": pictures], to: path, what: "export-coast, \(pictures.count) pictures")
    } catch {
        print("export-coast: \(error)")
        return 1
    }
}

private func coastPicture(
    _ one: CoastCase, composition: SceneComposition, table: SceneCoastTable, frames: SceneFrameTable
) -> [String: Any] {
    let size = CGSize(width: one.size?[0] ?? 402, height: one.size?[1] ?? 874)
    let inset: [Double] = one.insets ?? [0, 0, 0, 0]
    let slope = SlopeTier(rawValue: one.slope) ?? .steady
    let layout = PlaceholderLayout(
        size: size, canvas: .appScreen, slope: slope,
        insets: SceneLayoutInsets(top: inset[0], leading: inset[1], bottom: inset[2], trailing: inset[3]), composition: composition,
        screenBottomInset: CGFloat(one.bottomInset ?? 34)
    )
    let position: Double = one.position ?? 0.62
    let weather: Weather? = one.weather.flatMap { coastWeathers[$0] }
    let daylight = SceneDaylight(minuteOfDay: one.minute)
    let light = SceneCoastLight(weather: weather, knowsRoad: one.knowsRoad ?? true, night: daylight.night)
    let place = SceneCoastLayout(table: table, layout: layout, position: position, tower: one.tower)
    let placement = FigurePlacement.scene(layout, at: position)
    var picture: [String: Any] = [
        "name": one.name, "size": [Double(size.width), Double(size.height)], "slopeDegrees": layout.figureSlopeDegrees,
        "ground": pair(layout.groundPoint(at: position)), "line": Double(layout.groundY(at: 0)), "shear": Double(layout.figureShear),
        "groundPolyline": layout.groundPolyline.map(pair), "childHeight": Double(layout.figureHeight),
        "origin": pair(placement.origin), "pointsPerUnit": placement.pointsPerUnit, "pixelsPerUnit": frames.pixelsPerUnit,
        "rows": ["bay": numbers(place.bay), "dunes": numbers(place.dunes), "path": numbers(place.path), "bank": numbers(place.bank)],
        "twilight": [
            "horizon": place.twilight.horizon, "rose": place.twilight.rose, "violet": place.twilight.violet, "nightTo": place.twilight.nightTo,
            "nightStops": daylight.nightStops(band: place.twilight.nightBand).map { [$0.location, $0.opacity] },
        ] as [String: Any],
        "minute": one.minute, "weatherSize": Double(layout.weatherSize),
        "lights": ["bay": [light.bay.day, light.bay.night], "strips": [light.strips.day, light.strips.night]],
        "night": daylight.night, "glow": daylight.glow, "isDawn": daylight.isDawn,
    ]
    if let dashes = light.dashes {
        picture["dashes"] = ["ink": Int(dashes.ink), "strength": dashes.strength] as [String: Any]
    }
    if let weather {
        picture["weather"] = weather.rawValue
        // A close-up without its piece has a weather size of 0: a page's header shows the sky's piece on Energy only.
        if layout.weatherSize > 0 {
            picture["pieces"] = WatercolorSky.pieces(weather, in: layout, figureAt: position).map {
                [$0.art.rawValue, [Double($0.rect.minX), Double($0.rect.minY), Double($0.rect.width), Double($0.rect.height)], $0.isMirrored] as [Any]
            }
        }
    }

    guard one.age != "none" else {
        picture["ticks"] = [tick(place, gone: CGFloat(one.gone ?? 0))]
        return picture
    }
    let age = SceneFrameAge(bodyAge: one.age)
    let body: FigureBody? = age == .child ? nil : try? FigureBody.load(contentsOf: bodyURL(age.rawValue))
    let steps: [(posture: Posture, seconds: Double)] = (one.script ?? ["walking:0"]).compactMap { step in
        let parts: [Substring] = step.split(separator: ":")
        guard parts.count == 2, let posture = Posture(rawValue: String(parts[0])), let seconds = Double(parts[1]) else { return nil }
        return (posture, seconds)
    }
    let last: Posture = steps.last?.posture ?? .walking
    if one.knowsRoad ?? true {
        picture["pool"] = pool(
            posture: last, slope: slope, layout: layout, position: position, body: body, weather: weather, daylight: daylight
        )
    }

    // The app's own player at 30 ticks a second, from a moment at which every loop is at its first drawing.
    var play = SceneFigurePlay()
    let level: Bool = layout.figureSlopeDegrees == 0
    let start: Double = 800_000_000
    var ticks: [[String: Any]] = []
    let before: Int = steps.reduce(0) { $0 + Int(($1.seconds * 30).rounded()) }
    let wanted: Int = max(one.ticks ?? 1, 1)
    for count in 0..<(before + wanted) {
        var left: Int = count
        var posture: Posture = last
        for step in steps {
            let length = Int((step.seconds * 30).rounded())
            if left < length { posture = step.posture; break }
            left -= length
        }
        let state = SceneFrameState(posture: posture, band: one.tired == true ? .low : .steady, recovering: false)
        let cell: SceneIdleCell? = frames.idleCell(state, age: age)
        guard let name = cell?.rest ?? SceneFrameReels.clip(state, age: age, has: { frames.clips[$0] != nil }),
              let moment = play.show(
                  name, moves: cell, of: frames.clips, at: start + Double(count) / 30, level: level, travels: false
              )
        else { continue }
        guard count >= before else { continue }
        let gone: Double = one.gone ?? play.travelled / frames.pixelsPerUnit * placement.pointsPerUnit
        var now: [String: Any] = tick(place, gone: CGFloat(gone))
        now["current"] = numbers(moment.shot.current)
        if let previous = moment.shot.previous { now["previous"] = numbers(previous) }
        now["mix"] = moment.shot.mix
        ticks.append(now)
    }
    picture["ticks"] = ticks
    return picture
}

private func tick(_ place: SceneCoastLayout, gone: CGFloat) -> [String: Any] {
    [
        "gone": Double(gone),
        "corners": [
            "bay": pair(place.bay.corner(gone: gone)), "dunes": pair(place.dunes.corner(gone: gone)),
            "path": pair(place.path.corner(gone: gone)), "bank": pair(place.bank.corner(gone: gone)),
        ],
    ]
}

/// One drawn frame to stand: its clip and number, the slope in hundredths of a degree, and the files of its pixels (premultiplied RGBA,
/// rows from the top) before and after.
private struct FrameToStand: Decodable {
    let clip: String
    let index: Int
    let slope: Int
    let source: String
    let stood: String
}

/// Stands each frame of `list` on its slope as `SceneFigureFrames.decode` does, and prints a JSON line for each: its size and origin.
func standFrames(_ list: String) -> Int32 {
    do {
        let table: SceneFrameTable = try SceneFrameTable.read(Data(contentsOf: URL(fileURLWithPath: "App/DrawnHome/drawn-home.json")))
        let asked: [FrameToStand] = try JSONDecoder().decode([FrameToStand].self, from: Data(contentsOf: URL(fileURLWithPath: list)))
        for one in asked {
            guard let clip = table.clips[one.clip] else { print("stand-frames: no clip \(one.clip)"); return 1 }
            let bytes = [UInt8](try Data(contentsOf: URL(fileURLWithPath: one.source)))
            guard let pixels = SceneFramePixels(width: clip.width, height: clip.height, bytes: bytes) else {
                print("stand-frames: \(one.source) does not hold \(clip.width) x \(clip.height) pixels")
                return 1
            }
            let stood: SceneStoodFrame = clip.ground?.stand(
                pixels, originX: clip.originX, originY: clip.originY, slopeDegrees: Double(one.slope) / 100, frame: one.index
            ) ?? SceneStoodFrame(pixels: pixels, originX: clip.originX, originY: clip.originY)
            try Data(stood.pixels.bytes).write(to: URL(fileURLWithPath: one.stood))
            print("{\"width\": \(stood.pixels.width), \"height\": \(stood.pixels.height), "
                + "\"originX\": \(stood.originX), \"originY\": \(stood.originY)}")
        }
        return 0
    } catch {
        print("stand-frames: \(error)")
        return 1
    }
}
