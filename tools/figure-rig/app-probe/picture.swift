import FigureRig
import Foundation
import SceneEngine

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

    var layoutInsets: SceneLayoutInsets {
        SceneLayoutInsets(
            top: insets[0] / Double(size.height), leading: insets[1] / Double(size.width),
            bottom: insets[2] / Double(size.height), trailing: insets[3] / Double(size.width)
        )
    }

    func layout(_ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: size, canvas: canvas, slope: slope, insets: layoutInsets)
    }

    static let home = PictureFrame(name: "home", canvas: .appScreen, size: CGSize(width: 386, height: 428), insets: [22, 16, 16, 16])
    static let tour = PictureFrame(name: "tour", canvas: .systemMedium, size: CGSize(width: 386, height: 204), insets: [22, 16, 16, 16])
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
    for frame in PictureFrame.all {
        for slope in SlopeTier.allCases {
            let layout = frame.layout(slope)
            let washed: Bool = frame.name == PictureFrame.home.name || frame.name == PictureFrame.tour.name
            let poses: [FigurePose] = !washed ? [] : frame.canvas == .appScreen
                ? picturePoses(slope).everyday + picturePoses(slope).stretch : picturePoses(slope).stills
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
                let parts: [CGRect] = poses.flatMap { $0.parts.compactMap { drawnBounds($0, placement) } }
                if let first = parts.first {
                    entry["reach"] = rect(parts.dropFirst().reduce(first) { $0.union($1) })
                }
                road.append(entry)
            }
            let projection = layout.projectionSegment(from: 0.3, to: 0.72)
            layouts.append([
                "frame": frame.name, "canvas": frame.canvas.rawValue, "size": [Double(frame.size.width), Double(frame.size.height)],
                "insets": frame.insets, "slope": slope.rawValue, "slopeDegrees": slope.degrees,
                "groundStart": point(layout.groundStart), "groundEnd": point(layout.groundEnd),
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

/// The poses Release plays on `slope`, as Home's clock asks for them at 30 fps. Everyday: a walk for over two steps, 20 s of
/// standing, of resting and of reading with their picks (a look around, a look up at the sky, a nod, a deep breath, a yawn).
/// The stretch: a focus session's end, the arms out and overhead, and the step back into the walk. And every posture's still.
private func picturePoses(_ slope: SlopeTier) -> (everyday: [FigurePose], stretch: [FigurePose], stills: [FigurePose]) {
    if let made = madePicturePoses[slope] { return made }
    let t0 = 800_000_000.0
    var everyday: [FigurePose] = []
    for (posture, seconds) in [(Posture.walking, 2.4), (.standing, 20), (.resting, 20), (.reading, 20)] {
        let source = RigPoseSource(triggers: FigurePoseSources.triggers)
        for k in 0..<Int(seconds * 30) {
            everyday.append(source.pose(for: request(sceneParameters(slope: slope, posture: posture), time: t0 + Double(k) / 30)))
        }
    }
    let source = RigPoseSource(triggers: FigurePoseSources.triggers)
    let stretch: [FigurePose] = (0..<Int(6.0 * 30)).map { k in
        source.pose(for: request(sceneParameters(slope: slope), time: t0 + Double(k) / 30, focusEnd: t0))
    }
    let stills = Posture.allCases.map { RigPoseSource().pose(for: request(sceneParameters(slope: slope, posture: $0), time: nil)) }
    madePicturePoses[slope] = (everyday, stretch, stills)
    return (everyday, stretch, stills)
}

/// `picturePoses(_:)`, made once per slope tier.
nonisolated(unsafe) private var madePicturePoses: [SlopeTier: (everyday: [FigurePose], stretch: [FigurePose], stills: [FigurePose])] = [:]

/// The picture's composition, checked with the figure Release draws (the layout's own rules are `PlaceholderLayoutTests`):
/// - On Home, on every slope tier and at every twentieth of the road, every frame of the walking, standing, resting and
///   reading figure, and of the stretch after a focus session, stays `inside` points inside the frame (the wash's ragged edge
///   lies 2 to 17 pt inside it along the sides; tools/watercolor-art/check_scene_picture.py measures the mask itself). The
///   everyday frames keep `apart` points clear of the paint of every sky's pieces (the sun where it stands and where it
///   sinks, the moon, the cloud, the rain); the stretch, three seconds with the arms out and up, never touches it.
/// - In the widgets and the onboarding example, every posture's still stays inside the canvas and clear of the sky's pieces.
func checkPicture() {
    let home = PictureFrame.home
    let inside: CGFloat = 20, apart: CGFloat = 12, stillApart: CGFloat = 3
    // WatercolorArt.Daylight.sunDrop (the Mac-only art file): how far the sun sinks as it fades, in weather sizes.
    let sunDrop: CGFloat = 0.35
    var leastInside = CGFloat.infinity, leastApart = CGFloat.infinity, leastStretch = CGFloat.infinity, leastStill = CGFloat.infinity
    var whereInside = "", whereApart = "", whereStretch = ""
    for slope in SlopeTier.allCases {
        let poses = picturePoses(slope)
        let layout = home.layout(slope)
        let paint = CGRect(origin: .zero, size: home.size).insetBy(dx: inside, dy: inside)
        for step in 0...20 {
            let u = Double(step) / 20
            let placement = FigurePlacement.scene(layout, at: u)
            let skies = weathers.map { WatercolorSky.pieces($0.weather, in: layout, figureAt: u) }
            for (stretching, frames) in [(false, poses.everyday), (true, poses.stretch)] {
                for (index, pose) in frames.enumerated() {
                    let parts: [CGRect] = pose.parts.compactMap { drawnBounds($0, placement) }
                    for part in parts {
                        let room = min(part.minX - paint.minX, paint.maxX - part.maxX, part.minY - paint.minY)
                        if room < leastInside {
                            leastInside = room
                            whereInside = "\(slope), u = \(u), \(stretching ? "the stretch's" : "everyday") frame \(index)"
                        }
                    }
                    for (sky, pieces) in zip(weathers, skies) {
                        let least = clearance(of: parts, from: pieces, sunDrop: sunDrop * layout.weatherSize)
                        if stretching, least < leastStretch {
                            leastStretch = least
                            whereStretch = "\(sky.name), \(slope), u = \(u), frame \(index)"
                        } else if !stretching, least < leastApart {
                            leastApart = least
                            whereApart = "\(sky.name), \(slope), u = \(u), frame \(index)"
                        }
                    }
                }
            }
        }
        // The widgets and the onboarding example: stills only.
        for frame in PictureFrame.all where frame.canvas != .appScreen && frame.canvas != .accessoryCircular {
            let layout = frame.layout(slope)
            let canvas = CGRect(origin: .zero, size: frame.size)
            for step in 0...20 {
                let u = Double(step) / 20
                let placement = FigurePlacement.scene(layout, at: u)
                for pose in poses.stills {
                    let parts: [CGRect] = pose.parts.compactMap { drawnBounds($0, placement) }
                    for part in parts {
                        expect(part.minY >= canvas.minY && part.minX >= canvas.minX && part.maxX <= canvas.maxX,
                               "picture: a still leaves the \(frame.name) canvas on \(slope) at u = \(u): \(part)")
                    }
                    for (name, weather) in weathers {
                        let pieces = WatercolorSky.pieces(weather, in: layout, figureAt: u)
                        let least = clearance(of: parts, from: pieces, sunDrop: sunDrop * layout.weatherSize)
                        leastStill = min(leastStill, least)
                        expect(least >= stillApart, "picture: a still meets the \(name) sky in \(frame.name) on \(slope) at u = \(u): \(least) pt")
                    }
                }
            }
        }
    }
    expect(leastInside >= 0, "picture: the figure comes within \(inside + leastInside) pt of Home's frame (\(whereInside))")
    expect(leastApart >= apart, "picture: the figure comes within \(leastApart) pt of the sky's pieces on Home (\(whereApart))")
    expect(leastStretch > 0, "picture: the stretch touches the sky's pieces on Home (\(whereStretch))")
    print(String(format: "picture: on Home the figure keeps %.1f pt inside the frame (%@), %.1f pt from the sky's pieces (%@), "
                 + "the stretch %.1f pt (%@); a widget's still %.1f pt",
                 Double(inside + leastInside), whereInside, Double(leastApart), whereApart, Double(leastStretch), whereStretch,
                 Double(leastStill)))
}
