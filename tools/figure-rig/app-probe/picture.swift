import FigureRig
import Foundation
import SceneEngine
import VitalsCore

// The picture's composition off the Mac (picture 2, 10 November 2026): SceneRendering's `PlaceholderLayout` with
// `SceneLayoutMetrics`, `WatercolorSky` and the figure's placement import only Foundation, SceneEngine and FigureRig, so the
// probe links them beside the pose source and checks the picture with the poses Release plays:
//
//   run.sh check                    also `checkPicture()`: on Home, on every slope tier and along the whole road, the walking,
//                                   standing, resting and stretching figure stays inside the wash and clear of the sky's pieces
//   run.sh export-layout OUT.json   every family's layout, for tools/watercolor-art/check_scene_picture.py (the Python mirror)
//
// A file of its own, so the figure's probe (main.swift) and the picture's change apart.

/// A frame a picture is drawn in: a family at its reference size, or one of the app's wash frames with the scene laid out
/// inside it (`WashMasks.home`, `WashMasks.tourExample`: 22 pt from the top and 16 pt from the other sides).
struct PictureFrame {
    let name: String
    let canvas: SceneCanvas
    let size: CGSize
    /// Points from the top, leading, bottom and trailing edges.
    let insets: [Double]
    /// How the app screen is composed (`SceneComposition`): the framed picture, or the picture over the whole screen.
    var composition: SceneComposition = .framed
    /// The screen's bottom safe-area inset (pt), read by the full-screen composition only (`SceneRenderContext.screenBottomInset`).
    var bottomInset: Double = 0

    var layoutInsets: SceneLayoutInsets {
        SceneLayoutInsets(
            top: insets[0] / Double(size.height), leading: insets[1] / Double(size.width),
            bottom: insets[2] / Double(size.height), trailing: insets[3] / Double(size.width)
        )
    }

    func layout(_ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(
            size: size, canvas: canvas, slope: slope, insets: layoutInsets, composition: composition,
            screenBottomInset: CGFloat(bottomInset)
        )
    }

    static let home = PictureFrame(name: "home", canvas: .appScreen, size: CGSize(width: 386, height: 428), insets: [22, 16, 16, 16])
    static let tour = PictureFrame(name: "tour", canvas: .systemMedium, size: CGSize(width: 386, height: 204), insets: [22, 16, 16, 16])
    /// The scene Home's full-screen picture on the screens it runs on: 375 x 667 pt (iPhone SE, no bottom inset) up to 440 x 956 pt
    /// (Pro Max), each with its bottom safe-area inset (34 pt on every screen with a home indicator).
    static let fullScreens: [PictureFrame] = [(402.0, 874.0, 34.0), (375.0, 667.0, 0.0), (390.0, 844.0, 34.0), (430.0, 932.0, 34.0),
                                              (440.0, 956.0, 34.0)].map {
        PictureFrame(
            name: "full-\(Int($0.0))x\(Int($0.1))", canvas: .appScreen, size: CGSize(width: $0.0, height: $0.1), insets: [0, 0, 0, 0],
            composition: .fullScreen, bottomInset: $0.2
        )
    }
    /// The close-ups at the top of the pages behind Home's picture (`SceneLayoutMetrics.CloseUp`) on the narrowest, the reference and the
    /// widest sheet; the sky's also as the middle of three stretches of the day.
    static let closeUps: [PictureFrame] = [375.0, 402.0, 440.0].flatMap { width in
        let compositions: [SceneComposition] = SceneComposition.allCases.filter { $0 != .framed && $0 != .fullScreen && $0 != .living }
        let whole: [PictureFrame] = compositions.map { composition in
            PictureFrame(
                name: "\(composition.rawValue)-\(Int(width))", canvas: .appScreen, size: CGSize(width: width, height: 196), insets: [0, 0, 0, 0],
                composition: composition
            )
        }
        let stretch = PictureFrame(
            name: "closeSky-\(Int(width))-stretch", canvas: .appScreen, size: CGSize(width: width, height: 196),
            insets: [0, width / 3, 0, width / 3 + 14], composition: .closeSky
        )
        return whole + [stretch]
    }
    /// The Home Screen widgets in which he lives (`SceneLayoutMetrics.living`), the largest, a middle and the smallest of each family.
    static let living: [PictureFrame] = [(SceneCanvas.systemSmall, 170.0, 170.0), (.systemSmall, 158, 158), (.systemSmall, 141, 141),
                                         (.systemMedium, 364, 170), (.systemMedium, 338, 158), (.systemMedium, 292, 141)].map {
        PictureFrame(
            name: "living-\(Int($0.1))x\(Int($0.2))", canvas: $0.0, size: CGSize(width: $0.1, height: $0.2), insets: [0, 0, 0, 0],
            composition: .living
        )
    }
    static let all: [PictureFrame] = SceneCanvas.allCases.map {
        PictureFrame(name: $0.rawValue, canvas: $0, size: $0.referenceSize, insets: [0, 0, 0, 0])
    } + [home, tour]
}

private let weathers: [(name: String, weather: Weather)] = [("clear", .clear), ("cloudy", .cloudy), ("rain", .rain)]

// MARK: - export-layout

/// Every frame's layout on every slope tier: its numbers, and along the road (u from 0 to 1 in twentieths) the ground point,
/// the weather place and each sky's pieces, for tools/watercolor-art/check_scene_picture.py. In the app's two wash frames also
/// `reach`, the rect that holds every part of the figure Release draws there (Home: the everyday frames and the stretch; the
/// onboarding example: the stills), which that script holds against the frame's own wash-edge mask.
func exportLayout(_ path: String) -> Int32 {
    func point(_ p: CGPoint) -> [Double] { [Double(p.x), Double(p.y)] }
    func rect(_ r: CGRect) -> [Double] { [Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)] }
    var layouts: [[String: Any]] = []
    for frame in PictureFrame.all + PictureFrame.fullScreens + PictureFrame.closeUps + PictureFrame.living {
        for slope in SlopeTier.allCases {
            let layout = frame.layout(slope)
            let washed: Bool = frame.name == PictureFrame.home.name || frame.name == PictureFrame.tour.name || frame.composition == .fullScreen
            // Every body Release draws: the reach holds the child's, the grown-up's and the older man's figures.
            let poses: [(pose: FigurePose, bodyScale: Double)] = !washed ? [] : pictureBodies.flatMap { body in
                let made = picturePoses(slope, body: body)
                let poses: [FigurePose] = frame.canvas == .appScreen ? made.everyday + made.stretch : made.stills
                return poses.map { (pose: $0, bodyScale: FigureBodyFit.scale(of: body)) }
            }
            var road: [[String: Any]] = []
            for step in 0...20 {
                let u = Double(step) / 20
                let place = layout.weatherPlace(figureAt: u)
                var skies: [String: Any] = [:]
                for (name, weather) in weathers {
                    skies[name] = WatercolorSky.pieces(weather, in: layout, figureAt: u).map { [$0.art.rawValue, rect($0.rect)] as [Any] }
                }
                let placement = FigurePlacement.scene(layout, at: u)
                var entry: [String: Any] = [
                    "u": u, "ground": point(layout.groundPoint(at: u)), "weather": point(place.center), "side": Double(place.side),
                    "skies": skies, "figureUnit": placement.pointsPerUnit, "figureOrigin": point(placement.origin),
                ]
                let parts: [CGRect] = poses.flatMap { entry in
                    let placed = FigurePlacement.scene(layout, at: u, bodyScale: entry.bodyScale)
                    return entry.pose.parts.compactMap { drawnBounds($0, placed) }
                }
                if let first = parts.first {
                    entry["reach"] = rect(parts.dropFirst().reduce(first) { $0.union($1) })
                }
                road.append(entry)
            }
            let projection = layout.projectionSegment(from: 0.3, to: 0.72)
            layouts.append([
                "frame": frame.name, "canvas": frame.canvas.rawValue, "composition": frame.composition.rawValue, "size": [Double(frame.size.width), Double(frame.size.height)],
                "bottomInset": frame.bottomInset,
                "insets": frame.insets, "slope": slope.rawValue, "slopeDegrees": slope.degrees,
                "drawnDegrees": layout.slopeRadians * 180 / .pi,
                "groundStart": point(layout.groundStart), "groundEnd": point(layout.groundEnd),
                "groundLowY": Double(layout.groundLowY), "hillTop": Double(layout.hillTop),
                "figureSize": Double(layout.figureSize), "figureHeight": Double(layout.figureHeight),
                "weatherCenter": point(layout.weatherCenter), "weatherSize": Double(layout.weatherSize),
                "polyline": layout.groundPolyline.map(point), "projection": [point(projection.start), point(projection.end)],
                "road": road,
            ])
        }
    }
    return write(["layouts": layouts, "figureUnits": FigurePartArt.figureHeight], to: path, what: "export-layout, \(layouts.count) layouts")
}

// MARK: - check: the picture's composition with the poses Release plays

/// One part of a pose where a placement draws it (points); nil for a hidden part or one without a drawable strip.
private func drawnBounds(_ part: PartPose, _ placement: FigurePlacement) -> CGRect? {
    part.isHidden ? nil : FigurePlacement.bounds(of: part.strips, under: placement, reachPoints: 0)
}

/// How far `rect` lies from a disc (0 when they touch or overlap).
private func gap(_ rect: CGRect, discAt center: CGPoint, radius: CGFloat) -> CGFloat {
    let dx = max(rect.minX - center.x, 0, center.x - rect.maxX)
    let dy = max(rect.minY - center.y, 0, center.y - rect.maxY)
    return max((dx * dx + dy * dy).squareRoot() - radius, 0)
}

/// How far two rects lie apart (0 when they touch or overlap).
private func gap(_ a: CGRect, _ b: CGRect) -> CGFloat {
    let dx = max(a.minX - b.maxX, 0, b.minX - a.maxX)
    let dy = max(a.minY - b.maxY, 0, b.minY - a.maxY)
    return (dx * dx + dy * dy).squareRoot()
}

/// The smallest distance (points) between the figure's drawn parts and the paint of a sky's pieces at their places for u: the
/// sun or the moon as a disc (`WatercolorSky.lightReach`; the sun also where it has sunk at dusk, `sunDrop` weather sizes
/// lower), the cloud and the rain as the rects that hold their paint (`SkyPiece.paintRect`).
private func clearance(of parts: [CGRect], from pieces: [SkyPiece], sunDrop: CGFloat) -> CGFloat {
    var least = CGFloat.infinity
    for piece in pieces {
        for part in parts {
            switch piece.art {
            case .sun, .moon:
                let radius = piece.rect.width * WatercolorSky.lightReach
                let centers = piece.art == .sun
                    ? [CGPoint(x: piece.rect.midX, y: piece.rect.midY), CGPoint(x: piece.rect.midX, y: piece.rect.midY + sunDrop)]
                    : [CGPoint(x: piece.rect.midX, y: piece.rect.midY)]
                for center in centers { least = min(least, gap(part, discAt: center, radius: radius)) }
            case .cloud, .rain:
                least = min(least, gap(part, piece.paintRect))
            }
        }
    }
    return least
}

/// The poses Release plays on `slope`, as Home's clock asks for them at 30 fps. Everyday: a walk and a run for over two steps, 20 s of
/// standing, of resting and of reading with their picks (a look around, a look up at the sky, a nod, a deep breath, a yawn).
/// The stretch: a focus session's end, the arms out and overhead, and the step back into the walk. And every posture's still.
/// With `body` (a bundled body's table: the grown-up `middle` with her long coat, the older man `old` with his cane), the poses
/// of that body through the app's pose source (as `-DVFigureBody` draws it, its triggers for its age); nil, the reference.
private func picturePoses(
    _ slope: SlopeTier, body: FigureBody? = nil
) -> (everyday: [FigurePose], stretch: [FigurePose], stills: [FigurePose]) {
    let key = "\(slope.rawValue)/\(body?.id ?? "reference")"
    if let made = madePicturePoses[key] { return made }
    let t0 = 800_000_000.0
    func source() -> RigPoseSource {
        RigPoseSource(packs: FigurePoseSources.packs, body: body ?? .reference)
    }
    var everyday: [FigurePose] = []
    for (posture, seconds) in [(Posture.walking, 2.4), (.running, 2.4), (.standing, 20), (.resting, 20), (.reading, 20)] {
        let source = source()
        for k in 0..<Int(seconds * 30) {
            everyday.append(source.pose(for: request(sceneParameters(slope: slope, posture: posture), time: t0 + Double(k) / 30)))
        }
    }
    // A journey through every posture on one pose source, as Home plays them: the walk, the run, the stand with its picks, the ground
    // seat (the sit-down chain, resting and reading, the stand-up chain), and back to the walk. Sampled at 10 frames a second.
    do {
        let source = source()
        var clock = t0 + 100
        for (posture, seconds) in [(Posture.walking, 3.0), (.running, 4), (.walking, 2), (.standing, 12), (.resting, 30), (.reading, 12),
                                   (.standing, 6), (.walking, 3), (.running, 3), (.resting, 14), (.walking, 3)] {
            for k in 0..<Int(seconds * 10) {
                everyday.append(source.pose(for: request(sceneParameters(slope: slope, posture: posture), time: clock + Double(k) / 10)))
            }
            clock += seconds
        }
    }
    let source = source()
    let stretch: [FigurePose] = (0..<Int(6.0 * 30)).map { k in
        source.pose(for: request(sceneParameters(slope: slope), time: t0 + Double(k) / 30, focusEnd: t0))
    }
    let stills = Posture.allCases.map {
        RigPoseSource(body: body ?? .reference).pose(for: request(sceneParameters(slope: slope, posture: $0), time: nil))
    }
    madePicturePoses[key] = (everyday, stretch, stills)
    return (everyday, stretch, stills)
}

/// Every posture's still on a ground drawn at `degrees`, as a widget draws it (`PlaceholderLayout.figureSlopeDegrees`: the flat
/// Lock Screen picture draws its hill flatter than its tier's angle).
private func pictureStills(_ slope: SlopeTier, degrees: Double, body: FigureBody?) -> [FigurePose] {
    Posture.allCases.map { posture in
        let parameters: SceneParameters = sceneParameters(slope: slope, posture: posture)
        let request = FigurePoseRequest(parameters: parameters, slopeDegrees: degrees, time: nil)
        return RigPoseSource(body: body ?? .reference).pose(for: request)
    }
}

/// `picturePoses(_:body:)`, made once per slope tier and body.
nonisolated(unsafe) private var madePicturePoses: [String: (everyday: [FigurePose], stretch: [FigurePose], stills: [FigurePose])] = [:]

/// The bodies Release draws on Home: the reference (the child), then the grown-up and the older man by the day's age.
private let pictureBodies: [FigureBody?] = [nil] + ["middle", "old"].compactMap { id in
    try? FigureBody.load(contentsOf: bodyURL(id))
}

/// Every twentieth of the road, and both sides of the place where the sky's piece changes sides (`PlaceholderLayout.weatherPlace`): the
/// figure stands nearest to it there, and no twentieth falls on it.
private func stillPlaces(on layout: PlaceholderLayout) -> [Double] {
    let steps: [Double] = (0...20).map { Double($0) / 20 }
    guard layout.weatherPlace(figureAt: 0).side != layout.weatherPlace(figureAt: 1).side else { return steps }
    var before = 0.0, after = 1.0
    while after - before > 1e-6 {
        let middle: Double = (before + after) / 2
        if layout.weatherPlace(figureAt: middle).side == 1 { before = middle } else { after = middle }
    }
    return steps + [before, after]
}

/// The picture's composition, checked with the figure Release draws (the layout's own rules are `PlaceholderLayoutTests`):
/// - On Home, on every slope tier and at every twentieth of the road, every frame of the walking, standing, resting and
///   reading figure, and of the stretch after a focus session, stays `inside` points inside the frame (the wash's ragged edge
///   lies 2 to 17 pt inside it along the sides; tools/watercolor-art/check_scene_picture.py measures the mask itself). The
///   everyday frames keep `apart` points clear of the paint of every sky's pieces (the sun where it stands and where it
///   sinks, the moon, the cloud, the rain); the stretch, three seconds with the arms out and up, never touches it.
/// - In the widgets and the onboarding example, every posture's still stays inside the canvas and clear of the sky's pieces, on both
///   sides of the place where the piece changes sides too (`stillPlaces`).
func checkPicture() {
    let home = PictureFrame.home
    let inside: CGFloat = 20, apart: CGFloat = 12, stillApart: CGFloat = 3
    // WatercolorArt.Daylight.sunDrop (the Mac-only art file): how far the sun sinks as it fades, in weather sizes.
    let sunDrop: CGFloat = 0.35
    var leastInside = CGFloat.infinity, leastApart = CGFloat.infinity, leastStretch = CGFloat.infinity, leastStill = CGFloat.infinity
    var whereInside = "", whereApart = "", whereStretch = ""
    for slope in SlopeTier.allCases {
      for body in pictureBodies {
        let who: String = body?.id ?? "reference"
        let poses = picturePoses(slope, body: body)
        let layout = home.layout(slope)
        let paint = CGRect(origin: .zero, size: home.size).insetBy(dx: inside, dy: inside)
        for step in 0...20 {
            let u = Double(step) / 20
            let placement = FigurePlacement.scene(layout, at: u, bodyScale: FigureBodyFit.scale(of: body))
            let skies = weathers.map { WatercolorSky.pieces($0.weather, in: layout, figureAt: u) }
            for (stretching, frames) in [(false, poses.everyday), (true, poses.stretch)] {
                for (index, pose) in frames.enumerated() {
                    let parts: [CGRect] = pose.parts.compactMap { drawnBounds($0, placement) }
                    for part in parts {
                        let room = min(part.minX - paint.minX, paint.maxX - part.maxX, part.minY - paint.minY)
                        if room < leastInside {
                            leastInside = room
                            whereInside = "\(who), \(slope), u = \(u), \(stretching ? "the stretch's" : "everyday") frame \(index)"
                        }
                    }
                    for (sky, pieces) in zip(weathers, skies) {
                        let least = clearance(of: parts, from: pieces, sunDrop: sunDrop * layout.weatherSize)
                        if stretching, least < leastStretch {
                            leastStretch = least
                            whereStretch = "\(who), \(sky.name), \(slope), u = \(u), frame \(index)"
                        } else if !stretching, least < leastApart {
                            leastApart = least
                            whereApart = "\(who), \(sky.name), \(slope), u = \(u), frame \(index)"
                        }
                    }
                }
            }
        }
        // The widgets and the onboarding example: stills only.
        for frame in PictureFrame.all where frame.canvas != .appScreen && frame.canvas != .accessoryCircular {
            let layout = frame.layout(slope)
            let canvas = CGRect(origin: .zero, size: frame.size)
            let stills: [FigurePose] = pictureStills(slope, degrees: layout.figureSlopeDegrees, body: body)
            for u in stillPlaces(on: layout) {
                let placement = FigurePlacement.scene(layout, at: u, bodyScale: FigureBodyFit.scale(of: body))
                for pose in stills {
                    let parts: [CGRect] = pose.parts.compactMap { drawnBounds($0, placement) }
                    for part in parts {
                        expect(part.minY >= canvas.minY && part.minX >= canvas.minX && part.maxX <= canvas.maxX,
                               "picture: a still of \(who) leaves the \(frame.name) canvas on \(slope) at u = \(u): \(part)")
                    }
                    for (name, weather) in weathers {
                        let pieces = WatercolorSky.pieces(weather, in: layout, figureAt: u)
                        let least = clearance(of: parts, from: pieces, sunDrop: sunDrop * layout.weatherSize)
                        leastStill = min(leastStill, least)
                        expect(least >= stillApart, "picture: a still of \(who) meets the \(name) sky in \(frame.name) on \(slope) at u = \(u): \(least) pt")
                    }
                }
            }
        }
      }
    }
    // How tall each body stands on Home (hair to sole, points, level road, u = 0.5) and how high its hair rises in any posture
    // frame, against the reference's 162.7 pt: the composition's numbers hold for each body's own height and reach.
    var heights: [String] = []
    for body in pictureBodies {
        let layout = home.layout(.go)
        let placement = FigurePlacement.scene(layout, at: 0.5, bodyScale: FigureBodyFit.scale(of: body))
        let frames = picturePoses(.go, body: body)
        var tallest = 0.0, still = 0.0
        for pose in frames.everyday + frames.stretch {
            let top = pose.parts.compactMap { drawnBounds($0, placement) }.map { Double(placement.origin.y - $0.minY) }.max() ?? 0
            tallest = max(tallest, top)
        }
        for pose in frames.stills {
            let top = pose.parts.compactMap { drawnBounds($0, placement) }.map { Double(placement.origin.y - $0.minY) }.max() ?? 0
            still = max(still, top)
        }
        if let body {
            // The table's row against what the frames measure (this body's highest frame and stand, over the reference's).
            let standing = frames.stills[Posture.allCases.firstIndex(of: .standing) ?? 0]
            let topOfStand = standing.parts.compactMap { drawnBounds($0, placement) }.map { Double(placement.origin.y - $0.minY) }.max() ?? 0
            let referenceFrames = picturePoses(.go, body: nil)
            let referencePlacement = FigurePlacement.scene(layout, at: 0.5)
            // How far a set of frames reaches from the ground point: up (the hair, the arms overhead) and ahead (the arm
            // stretched out after a focus session), in points at the reference's scale.
            func reach(_ poses: [FigurePose], _ placement: FigurePlacement) -> (up: Double, ahead: Double) {
                let rects = poses.flatMap { $0.parts.compactMap { drawnBounds($0, placement) } }
                return (rects.map { Double(placement.origin.y - $0.minY) }.max() ?? 0, rects.map { Double($0.maxX - placement.origin.x) }.max() ?? 0)
            }
            let own = reach(frames.everyday + frames.stretch, placement)
            let theirs = reach(referenceFrames.everyday + referenceFrames.stretch, referencePlacement)
            let scale = FigureBodyFit.scale(of: body)
            let measuredReach = max(own.up / scale / theirs.up, own.ahead / scale / theirs.ahead)
            print(String(format: "picture: %@ reaches %.3f up and %.3f ahead of the reference's", body.id, own.up / scale / theirs.up, own.ahead / scale / theirs.ahead))
            let referenceStand = referenceFrames.stills[Posture.allCases.firstIndex(of: .standing) ?? 0]
            let measuredHeight = topOfStand / scale / (referenceStand.parts.compactMap { drawnBounds($0, referencePlacement) }.map { Double(referencePlacement.origin.y - $0.minY) }.max() ?? 1)
            expect(abs(measuredReach - FigureBodyFit.fit(of: body).reach) < 0.015, "picture: \(body.id)'s reach is \(measuredReach) of the reference's, FigureBodyFit.measured has \(FigureBodyFit.fit(of: body).reach)")
            expect(abs(measuredHeight - FigureBodyFit.fit(of: body).height) < 0.015, "picture: \(body.id)'s height is \(measuredHeight) of the reference's, FigureBodyFit.measured has \(FigureBodyFit.fit(of: body).height)")
        }
        func extent(_ poses: [FigurePose], skipping image: String? = nil) -> String {
            let rects = poses.flatMap { $0.parts.filter { $0.image != image || image == nil }.compactMap { drawnBounds($0, placement) } }
            let up = rects.map { Double(placement.origin.y - $0.minY) }.max() ?? 0
            let ahead = rects.map { Double($0.maxX - placement.origin.x) }.max() ?? 0
            let behind = rects.map { Double(placement.origin.x - $0.minX) }.max() ?? 0
            return String(format: "up %.0f, ahead %.0f, behind %.0f", up, ahead, behind)
        }
        print("picture: \(body?.id ?? "reference") reaches (pt from the ground point, level road, u = 0.5) in everyday frames: \(extent(frames.everyday)); in the stretch: \(extent(frames.stretch)); without the cane: \(extent(frames.everyday, skipping: "cane"))")
        // The held prop's own reach (pt from the ground point): where in the frames the cane goes furthest ahead and behind, by the
        // frames' order: five steady runs (walk 72, run 72, stand 600, rest 600, read 600 frames) then the journey at 10 a second.
        if body != nil, frames.everyday.contains(where: { $0.parts.contains { $0.image == "cane" } }) {
            var worstAhead = (value: -1000.0, frame: 0), worstBehind = (value: -1000.0, frame: 0)
            for (k, pose) in frames.everyday.enumerated() {
                let rects = pose.parts.filter { $0.image == "cane" }.compactMap { drawnBounds($0, placement) }
                guard let rect = rects.first else { continue }
                if Double(rect.maxX - placement.origin.x) > worstAhead.value { worstAhead = (Double(rect.maxX - placement.origin.x), k) }
                if Double(placement.origin.x - rect.minX) > worstBehind.value { worstBehind = (Double(placement.origin.x - rect.minX), k) }
            }
            var lines: [String] = []
            for (k, pose) in frames.everyday.enumerated() where k % 3 == 0 {
                let rects = pose.parts.filter { $0.image == "cane" }.compactMap { drawnBounds($0, placement) }
                guard let rect = rects.first else { continue }
                let ahead = Double(rect.maxX - placement.origin.x), behind = Double(placement.origin.x - rect.minX)
                if ahead > 68 || behind > 68 { lines.append("\(k):\(Int(ahead))/\(Int(behind))") }
            }
            print("picture: \(body!.id)'s cane reaches ahead \(Int(worstAhead.value)) pt (frame \(worstAhead.frame)), behind \(Int(worstBehind.value)) pt (frame \(worstBehind.frame)); frames over 68 pt (frame:ahead/behind): \(lines.prefix(60).joined(separator: " "))")
        }
        heights.append(String(format: "%@ %.1f pt (highest frame %.1f; height %.3f and reach %.3f of the reference's, placed at %.3f)", body?.id ?? "reference", still, tallest, FigureBodyFit.fit(of: body).height, FigureBodyFit.fit(of: body).reach, FigureBodyFit.scale(of: body)))
    }
    checkShadows()
    checkFullScreenPicture()
    checkFigureReach()
    print("picture: bodies' stills stand " + heights.joined(separator: ", "))
    expect(leastInside >= 0, "picture: the figure comes within \(inside + leastInside) pt of Home's frame (\(whereInside))")
    expect(leastApart >= apart, "picture: the figure comes within \(leastApart) pt of the sky's pieces on Home (\(whereApart))")
    expect(leastStretch > 0, "picture: the stretch touches the sky's pieces on Home (\(whereStretch))")
    print(String(format: "picture: on Home the figure keeps %.1f pt inside the frame (%@), %.1f pt from the sky's pieces (%@), "
                 + "the stretch %.1f pt (%@); a widget's still %.1f pt",
                 Double(inside + leastInside), whereInside, Double(leastApart), whereApart, Double(leastStretch), whereStretch,
                 Double(leastStill)))
}

// MARK: - check: the pool of ground pigment under each body

/// The contact shadow (`FigureGroundShadow`) under every body Release draws, on every slope tier, through every posture Release plays
/// (the walk, the run, the stand, the ground seat and its chains, the stretch):
/// - ground contact is the body's: the feet, and the hips and legs seated. The grown-up's coat hem rests on the ground when she sits,
///   on purpose, and the older man lays his cane on the ground beside him: neither is a foot, so `bearsOnGround` leaves both out and
///   the pool is the same with them removed (checked frame by frame). A lying cane gets no pool of its own, not even a faint one: it
///   is a thin line, and a blob under a line would read as a second shadow beside the one under him.
/// - the planted cane of the walk (upright: its extent along the ground under 0.3 of the height) has its tip inside the pool the
///   feet make, so it needs none either.
/// Reports what it measured.
private func checkShadows() {
    var report: [String] = []
    for body in pictureBodies {
        let who: String = body?.id ?? "reference"
        let bodyHeight = FigurePartArt.figureHeight * FigureBodyFit.heightRatio(of: body)
        var hemLowest = Double.infinity, tipOutside = 0.0, seatedTipOutside = 0.0, seatedTips = 0, tipFrames = 0, lyingFrames = 0, shortest = Double.infinity, longest = 0.0
        var tipOut = 0, weakest = 1.0, centerLeast = Double.infinity, centerMost = -Double.infinity, differs = 0, frames = 0
        for slope in SlopeTier.allCases {
            let tangent = tan(slope.degrees * .pi / 180)
            let made = picturePoses(slope, body: body)
            let sampled: [FigurePose] = stride(from: 0, to: made.everyday.count, by: 3).map { made.everyday[$0] } + made.stills
            for pose in sampled {
                frames += 1
                let cover = FigureGroundShadow.cover(of: pose, slopeDegrees: slope.degrees, bodyHeight: bodyHeight)
                let pool = FigureGroundShadow.pool(over: cover, bodyHeight: bodyHeight)
                // The same pool without the coat and the cane.
                var bare = pose
                bare.parts.removeAll { $0.image == "skirt" || $0.image == "cane" }
                if FigureGroundShadow.cover(of: bare, slopeDegrees: slope.degrees, bodyHeight: bodyHeight) != cover { differs += 1 }
                shortest = min(shortest, pool.length / bodyHeight)
                longest = max(longest, pool.length / bodyHeight)
                weakest = min(weakest, pool.strength)
                centerLeast = min(centerLeast, pool.center / bodyHeight)
                centerMost = max(centerMost, pool.center / bodyHeight)
                for part in pose.parts where !part.isHidden {
                    let corners: [(x: Double, h: Double)] = part.strips.flatMap { strip -> [(x: Double, h: Double)] in
                        let r = strip.source
                        return [(r.x, r.y), (r.x + r.width, r.y), (r.x + r.width, r.y + r.height), (r.x, r.y + r.height)].map {
                            let p = strip.transform.apply(x: $0.0, y: $0.1)
                            return (p.x, -p.x * tangent - p.y)
                        }
                    }
                    let lowest = corners.map(\.h).min() ?? .infinity
                    if part.image == "skirt" { hemLowest = min(hemLowest, lowest / bodyHeight) }
                    if part.image == "cane", lowest < 0.02 * bodyHeight {
                        let extent = (corners.map(\.x).max() ?? 0) - (corners.map(\.x).min() ?? 0)
                        if extent >= 0.3 * bodyHeight {
                            lyingFrames += 1
                            // (the older man's stick seated: a long shaft from his shoulder to the ground by his feet; its tip must lie in the
                            // pool, which reaches out to the feet seated)
                            if cover.high > cover.low {
                                for corner in corners where abs(corner.h - lowest) < 1e-6 {
                                    seatedTipOutside = max(seatedTipOutside, abs(corner.x - pool.center) - pool.length / 2)
                                    seatedTips += 1
                                }
                            }
                        } else {
                            tipFrames += 1
                            for corner in corners where abs(corner.h - lowest) < 1e-6 {
                                let outside = abs(corner.x - pool.center) - pool.length / 2
                                if cover.high > cover.low {
                                    // seated: the pool reaches out to the feet and what is by them (`Cover.low`, `.high`)
                                    seatedTipOutside = max(seatedTipOutside, outside)
                                    seatedTips += 1
                                } else {
                                    tipOutside = max(tipOutside, outside)
                                }
                                if outside > 0 { tipOut += 1 }
                            }
                        }
                    }
                }
            }
        }
        expect(differs == 0, "picture: \(who)'s pool changes with the coat or the cane in \(differs) of \(frames) frames")
        if hemLowest.isFinite {
            report.append(String(format: "%@'s hem comes down to %.3f of the height over the ground (it rests there seated; not a contact)", who, hemLowest))
        }
        if tipFrames + lyingFrames > 0 {
            // The cane steps ahead of his feet, so its tip can lie a little past the pool's end (the pool's edge is soft): at most 0.12 of
            // the height (19 pt on Home), and only in a few frames.
            // (15 November 2026: the older man sets his stick at its seat spot, by his outstretched foot, in the beat before the hips go
            // down, while the pool is still the standing one: up to 0.16 of the height past its end then. Seated, the pool reaches
            // out to the feet and the tip lies inside it, within the soft edge.)
            expect(tipOutside <= 0.16 * bodyHeight, "picture: the planted cane's tip lies \(tipOutside / bodyHeight) of the height outside the pool")
            // (seated for good the tip lies inside the pool, by 0.01 to 0.13 of the height; for the 0.4 s of the landing, hips down and
            // feet not yet slid out, the pool is the hips' and the near feet's, and the stick, set before, lies up to 0.15 past it)
            expect(seatedTipOutside <= 0.15 * bodyHeight, "picture: the seated cane's tip lies \(seatedTipOutside / bodyHeight) of the height outside the pool")
            report.append(String(format: "%@'s cane: planted in %d frames, its tip inside the pool in %d and at most %.3f of the height past its end in the rest (seated, in %d frames: at most %.3f); lying on the ground in %d, with no pool of its own", who, tipFrames, tipFrames - tipOut, tipOutside / bodyHeight, seatedTips, seatedTipOutside / bodyHeight, lyingFrames))
        }
        report.append(String(format: "%@'s pool %.2f to %.2f of the height long, strength at least %.2f, middle %.3f to %.3f", who, shortest, longest, weakest, centerLeast, centerMost))
    }
    print("picture: " + report.joined(separator: "; "))
}

// MARK: - check: the full-screen composition (the scene Home, product v3)

/// The picture over the whole screen (`SceneComposition.fullScreen`), on every screen from 375 x 667 to 440 x 956 pt, every slope
/// tier, every twentieth of the road, every body, every frame of every posture Release plays (the everyday frames and the stretch)
/// and every posture's still; the rules of the composition (`SceneLayoutMetrics.FullScreen`):
/// - the figure and its furthest frame keep `side` (16 pt) inside the left and right edges;
/// - nothing of the figure rises above 0.29 of the height, and nothing of the sky's piece above a quarter of it (the words' place);
/// - the ground line's lowest point, at the screen's edge, stays `bottomFree` (150 pt) above the bottom edge (the actions strip and
///   the home indicator), and no part of the figure comes lower than its ground point by more than the seat's small sink;
/// - the sky's pieces keep a clearance (`apart`, 8 pt, for the everyday frames; the framed picture's 12 pt cannot hold on the steepest
///   slope on both sides of the change of sides, 193 pt on the 402-pt screen; the stretch's drawn parts may touch the sky's disc by their bounding rects, never overlap it: the ground line starts further left than the figure's range, which lifts a figure on the steepest slope 6 pt toward the sun);
/// - the annotations' geometry (`SceneGeometry`) holds the figure: every frame's drawn parts lie inside the rect the host keeps clear,
///   widened by a margin, so no annotation placed beside it lands on the figure.
/// Reports the least of each.
private func checkFullScreenPicture() {
    let side: CGFloat = 16, bottomFree: CGFloat = 150, apart: CGFloat = 8, groundRoom: CGFloat = 99
    let sunDrop: CGFloat = 0.35
    // The road's low end over the foot's top (SceneRendering 3.27.0): at least `groundRoom`, the foot's top from the inset alone.
    var leastRoom = CGFloat.infinity, whereRoom = ""
    var leastSide = CGFloat.infinity, leastTop = CGFloat.infinity, leastBottom = CGFloat.infinity, leastApart = CGFloat.infinity
    var leastStretch = CGFloat.infinity, leastSky = CGFloat.infinity, sinkMost = -CGFloat.infinity
    var aheadMost = -CGFloat.infinity, behindMost = -CGFloat.infinity, widthMost = 0.0 as CGFloat
    var whereSide = "", whereTop = "", whereApart = "", whereStretch = ""
    for frame in PictureFrame.fullScreens {
        let screen = CGRect(origin: .zero, size: frame.size)
        let top = 0.29 * frame.size.height, skyTop = 0.25 * frame.size.height
        for slope in SlopeTier.allCases {
            let layout = frame.layout(slope)
            leastBottom = min(leastBottom, frame.size.height - layout.groundLowY)
            let footTop: CGFloat = frame.size.height - max(CGFloat(frame.bottomInset) - 6, 0) - 78
            let room: CGFloat = footTop - max(layout.groundStart.y, layout.groundEnd.y)
            if room < leastRoom {
                leastRoom = room
                whereRoom = "\(frame.name), \(slope), ground at \(String(format: "%.3f", Double(layout.groundStart.y / frame.size.height))) of the height"
            }
            for body in pictureBodies {
                let who: String = body?.id ?? "reference"
                let poses = picturePoses(slope, body: body)
                for step in 0...20 {
                    let u = Double(step) / 20
                    let placement = FigurePlacement.scene(layout, at: u, bodyScale: FigureBodyFit.scale(of: body))
                    let ground = layout.groundPoint(at: u)
                    let skies = weathers.map { WatercolorSky.pieces($0.weather, in: layout, figureAt: u) }
                    for pieces in skies {
                        for piece in pieces { leastSky = min(leastSky, piece.paintRect.minY - skyTop) }
                    }
                    for (stretching, frames) in [(false, poses.everyday), (true, poses.stretch), (false, poses.stills)] {
                        for (index, pose) in frames.enumerated() {
                            let parts: [CGRect] = pose.parts.compactMap { drawnBounds($0, placement) }
                            for part in parts {
                                let room = min(part.minX - (screen.minX + side), screen.maxX - side - part.maxX)
                                if room < leastSide {
                                    leastSide = room
                                    whereSide = "\(who), \(frame.name), \(slope), u = \(u), frame \(index)"
                                }
                                let high = part.minY - top
                                if high < leastTop {
                                    leastTop = high
                                    whereTop = "\(who), \(frame.name), \(slope), u = \(u), frame \(index)"
                                }
                                sinkMost = max(sinkMost, part.maxY - ground.y)
                                aheadMost = max(aheadMost, (part.maxX - ground.x) / layout.figureHeight)
                                behindMost = max(behindMost, (ground.x - part.minX) / layout.figureHeight)
                            }
                            if let union = parts.dropFirst().reduce(parts.first, { $0?.union($1) }) {
                                widthMost = max(widthMost, union.width / layout.figureHeight)
                            }
                            for (sky, pieces) in zip(weathers, skies) {
                                let least = clearance(of: parts, from: pieces, sunDrop: sunDrop * layout.weatherSize)
                                if stretching, least < leastStretch {
                                    leastStretch = least
                                    whereStretch = "\(who), \(sky.name), \(frame.name), \(slope), u = \(u), frame \(index)"
                                } else if !stretching, least < leastApart {
                                    leastApart = least
                                    whereApart = "\(who), \(sky.name), \(frame.name), \(slope), u = \(u), frame \(index)"
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    expect(leastSide >= 0, "picture: on the full screen the figure comes within \(side + leastSide) pt of an edge (\(whereSide))")
    expect(leastTop >= 0, "picture: on the full screen the figure rises \(-leastTop) pt into the words' place (\(whereTop))")
    expect(leastSky >= -0.01, "picture: on the full screen a sky's piece rises \(-leastSky) pt into the words' place")
    expect(leastBottom >= bottomFree - 0.01, "picture: on the full screen the ground line comes within \(leastBottom) pt of the bottom edge")
    expect(leastApart >= apart, "picture: on the full screen the figure comes within \(leastApart) pt of the sky's pieces (\(whereApart))")
    expect(leastStretch >= 0, "picture: on the full screen the stretch overlaps the sky's pieces (\(whereStretch))")
    expect(leastRoom >= groundRoom - 0.01, "picture: on the full screen the road's low end keeps \(leastRoom) pt over the foot (\(whereRoom))")
    print(String(format: "picture: on the full screen (5 screens, 375 x 667 to 440 x 956) the figure keeps %.1f pt inside the edges (%@), %.1f pt "
                 + "under 0.29 of the height (%@), %.1f pt from the sky's pieces (%@), the stretch %.1f pt (%@); the sky's piece %.1f pt "
                 + "under a quarter; the ground line %.1f pt over the bottom edge at its lowest; no part sinks more than %.1f pt under the ground "
                 + "point; a frame reaches %.3f ahead and %.3f behind it, %.3f wide, in child heights; the road's low end "
                 + "%.1f pt over the foot's top at the least (%@)",
                 Double(side + leastSide), whereSide, Double(leastTop), whereTop, Double(leastApart), whereApart, Double(leastStretch),
                 whereStretch, Double(leastSky), Double(leastBottom), Double(sinkMost), Double(aheadMost), Double(behindMost),
                 Double(widthMost), Double(leastRoom), whereRoom))
}

// MARK: - check: where the figure reaches (`FigureReach`), the space the scene Home keeps its words off

/// The reach of a set of frames round the ground point, as `FigureReach` measures it (shares of the body's own standing height,
/// the sides band by band).
struct ReachSample {
    var up = 0.0, down = 0.0
    var ahead = [Double](repeating: 0, count: FigureReach.bandCount)
    var behind = [Double](repeating: 0, count: FigureReach.bandCount)

    init() {}

    /// Every strip of `pose` under `placement`, for a body `height` points tall: each strip's slice where it is drawn, its sides
    /// counted in every band its height spans.
    init(_ pose: FigurePose, _ placement: FigurePlacement, height: Double) {
        let ground = placement.origin
        for part in pose.parts where !part.isHidden {
            for strip in part.strips {
                guard let r = FigurePlacement.bounds(of: [strip], under: placement, reachPoints: 0) else { continue }
                let top = Double(ground.y - r.minY) / height, bottom = Double(ground.y - r.maxY) / height
                let forward = Double(r.maxX - ground.x) / height, backward = Double(ground.x - r.minX) / height
                up = max(up, top)
                down = max(down, -bottom)
                for band in FigureReach.band(at: bottom)...FigureReach.band(at: top) {
                    ahead[band] = max(ahead[band], forward)
                    behind[band] = max(behind[band], backward)
                }
            }
        }
    }

    mutating func take(_ other: ReachSample) {
        up = max(up, other.up)
        down = max(down, other.down)
        for band in 0..<FigureReach.bandCount {
            ahead[band] = max(ahead[band], other.ahead[band])
            behind[band] = max(behind[band], other.behind[band])
        }
    }

    /// The bands the paint reaches into (the rest are never drawn, whatever the row says of them).
    private var bands: ClosedRange<Int> { 0...FigureReach.band(at: up) }

    /// Whether `row` holds every frame measured here.
    func isHeld(by row: FigureReach) -> Bool {
        let e = 1e-6
        return up <= row.up + e && down <= row.down + e
            && bands.allSatisfy { ahead[$0] <= row.ahead[$0] + e && behind[$0] <= row.behind[$0] + e }
    }

    /// How much wider than these frames `row` is, at its widest.
    func slack(in row: FigureReach) -> Double {
        ([row.up - up, row.down - down] + bands.flatMap { [row.ahead[$0] - ahead[$0], row.behind[$0] - behind[$0]] }).max() ?? 0
    }

    /// The row as Swift, each value rounded up to the next 0.005.
    var swift: String {
        func r(_ v: Double) -> String { String(format: "%.3f", (max(v, 0) * 200).rounded(.up) / 200) }
        let shown: [Int] = Array(bands)
        return "FigureReach(\n    up: \(r(up)), down: \(r(down)),\n    ahead: [\(shown.map { r(ahead[$0]) }.joined(separator: ", "))],\n"
            + "    behind: [\(shown.map { r(behind[$0]) }.joined(separator: ", "))]\n)"
    }
}

/// The postures in an order that changes from every posture to every other exactly once (an Euler circuit of the 20 changes),
/// from the walk Home most often opens on.
let reachTour: [Posture] = {
    let nodes: [Posture] = [.walking, .standing, .resting, .reading, .running]
    var unused: [Posture: [Posture]] = Dictionary(uniqueKeysWithValues: nodes.map { node in (node, nodes.filter { $0 != node }) })
    var stack: [Posture] = [.walking]
    var tour: [Posture] = []
    while let v = stack.last {
        if var next = unused[v], !next.isEmpty {
            let w = next.removeFirst()
            unused[v] = next
            stack.append(w)
        } else {
            tour.append(stack.removeLast())
        }
    }
    return tour.reversed()
}()

/// The cells of the packs the reach is measured in: every energy band, recovering in two of them.
private let reachCells: [(band: SpiritBand, recovering: Bool)] = [(.high, false), (.steady, true), (.low, false), (.drained, true)]

/// Every frame Release plays on Home on the day's age `level` (nil: no level, the young packs on the reference), its body as
/// `HomeCell.body(level:)` picks it, on `slope`, through `reachTour` (15 s a posture) in each of `reachCells`, at 10 frames a
/// second: the reach of each group of postures, a frame counted under the posture asked for (a change into a posture plays
/// under it). And the stretch at a focus session's end, apart.
func measuredReach(level: FigureAgeLevel?, slope: SlopeTier) -> (groups: [FigureReach.Group: ReachSample], stretch: ReachSample) {
    let layout = PictureFrame.fullScreens[0].layout(slope)
    let body: FigureBody = level.map { HomeCell.body(level: $0) } ?? .reference
    let fitted: FigureBody? = body.isReference ? nil : body
    let height = Double(layout.figureHeight) * FigureBodyFit.heightRatio(of: fitted)
    let placement = FigurePlacement.scene(layout, at: 0.5, bodyScale: FigureBodyFit.scale(of: fitted))
    var groups: [FigureReach.Group: ReachSample] = [:]
    for cell in reachCells {
        var asked = HomeCell()
        asked.level = level
        asked.band = cell.band
        asked.recovering = cell.recovering
        let source = RigPoseSource(packs: FigurePoseSources.packs, body: body)
        let t0 = 800_000_000.0
        var k = 0
        for posture in reachTour {
            for _ in 0..<150 {
                let parameters = asked.parameters(sceneParameters(slope: slope, posture: posture))
                let pose = source.pose(for: request(parameters, time: t0 + Double(k) / 10))
                k += 1
                groups[FigureReach.Group(posture), default: ReachSample()].take(ReachSample(pose, placement, height: height))
            }
        }
    }
    var stretch = ReachSample()
    var asked = HomeCell()
    asked.level = level
    let source = RigPoseSource(packs: FigurePoseSources.packs, body: body)
    let t0 = 800_000_000.0
    for k in 0..<Int(6.0 * 30) {
        let pose = source.pose(for: request(asked.parameters(sceneParameters(slope: slope)), time: t0 + Double(k) / 30, focusEnd: t0))
        stretch.take(ReachSample(pose, placement, height: height))
    }
    return (groups, stretch)
}

/// `FigureReach.measured` against the frames: for each body (the reference measured with the child's packs and with none), each
/// group and each slope tier, no frame outside its row and no band of the row more than 0.03 of the height wider than its widest
/// frame. Prints the table it measured as Swift (the body of `FigureReach+Measured.swift`), and the stretch, which it leaves out.
func checkFigureReach() {
    let rows: [(key: String, levels: [FigureAgeLevel?])] = [("reference", [.child, nil]), ("middle", [.middle]), ("old", [.old])]
    var table: [String] = []
    var stretches: [String] = []
    for (key, levels) in rows {
        var groups: [FigureReach.Group: [SlopeTier: ReachSample]] = [:]
        var stretch = ReachSample()
        for slope in SlopeTier.allCases {
            for level in levels {
                let measured = measuredReach(level: level, slope: slope)
                for (group, sample) in measured.groups { groups[group, default: [:]][slope, default: ReachSample()].take(sample) }
                stretch.take(measured.stretch)
            }
        }
        table.append("        \(key == "reference" ? "reference" : "\"\(key)\""): [")
        for group in FigureReach.Group.allCases {
            table.append("            .\(group.rawValue): [")
            for slope in SlopeTier.allCases {
                let sample = groups[group]?[slope] ?? ReachSample()
                // The case's name (`.go`), not its stored raw value ("flat"): the table is Swift source.
                table.append("                .\(slope): " + sample.swift.replacingOccurrences(of: "\n", with: "\n                ") + ",")
                guard let row = FigureReach.measured[key]?[group]?[slope] else {
                    expect(false, "reach: FigureReach.measured has no row for \(key), \(group.rawValue), \(slope.rawValue)")
                    continue
                }
                expect(sample.isHeld(by: row), "reach: \(key) \(group.rawValue) \(slope.rawValue) reaches past its row: measured \(sample.swift), the table \(row)")
                expect(sample.slack(in: row) <= 0.03, "reach: \(key) \(group.rawValue) \(slope.rawValue)'s row is \(sample.slack(in: row)) wider than its frames")
            }
            table.append("            ],")
        }
        table.append("        ],")
        stretches.append("\(key): \(stretch.swift)")
    }
    print("reach (FigureReach; the postures in the order \(reachTour.map(\.rawValue).joined(separator: " > "))), the table:\n"
          + "    static let measured: [String: [Group: [SlopeTier: FigureReach]]] = [\n" + table.joined(separator: "\n") + "\n    ]")
    print("reach: the stretch at a focus session's end, not held:\n  " + stretches.joined(separator: "\n  "))
}

