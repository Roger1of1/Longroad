import FigureRig
import Foundation
import SceneEngine

// The Home Screen widgets' picture off the Mac (25 December 2026): SceneRendering's layout, the rooms of the words (`SceneLinePlaces`)
// and, in the widget in which he lives (`SceneComposition.living`), the coast behind him with its lighthouse (`SceneCoastLayout+Widget`)
// are pure, so the probe links them and writes their numbers. In `run.sh check` tools/watercolor-art/render_widget_words.py holds its
// copies of the rooms against them and render_living_widget.py its copies of the coast (`layout`); it lays the pool of shadow under him by
// them too.
//
//   run.sh export-widgets OUT.json    every size, slope, sky and twentieth of the road, he on his feet and in a run

/// The widgets' sizes on every iPhone Longroad runs on, as `SceneLineBandTests.sizes` lists them.
private let widgetSizes: [(canvas: SceneCanvas, width: CGFloat, height: CGFloat)] = {
    let small: [CGFloat] = [170, 169, 159, 158, 155, 148, 141]
    let medium: [(CGFloat, CGFloat)] = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]
    return small.map { (SceneCanvas.systemSmall, $0, $0) } + medium.map { (SceneCanvas.systemMedium, $0.0, $0.1) }
}()

private let widgetSkies: [(name: String, weather: Weather)] = [("clear", .clear), ("cloudy", .cloudy), ("rain", .rain)]

private func widgetParameters(slope: SlopeTier, position: Double, weather: Weather, runs: Bool) -> SceneParameters {
    SceneParameters(
        slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady, posture: runs ? .running : .walking, keyframePhase: 0, sketch: [],
        figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
}

/// A room as its four sides.
private func sides(_ room: CGRect) -> [Double] { [room.minX, room.minY, room.maxX, room.maxY].map(Double.init) }

private func word(_ word: SceneLinePlaces.Word) -> [Any] {
    let edge: String = switch word.edge {
    case .left: "left"
    case .middle: "middle"
    case .right: "right"
    }
    return [sides(word.room), edge]
}

/// Where a layer's copy begins (others stand a length further on either way), its size, what runs on under it, and its top edge.
private func numbers(_ row: SceneCoastLayout.Row) -> [Double] {
    [row.start, row.length, row.depth, row.deep, row.top, row.fall].map(Double.init)
}

func exportWidgets(_ path: String) -> Int32 {
    do {
        let table: SceneCoastTable = try SceneCoastTable.read(Data(contentsOf: URL(fileURLWithPath: "Widget/Coast/coast-widget.json")))
        var pictures: [[String: Any]] = []
        for (canvas, width, height) in widgetSizes {
            let size = CGSize(width: width, height: height)
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
                for step in 0...20 {
                    for (name, weather) in widgetSkies {
                        for runs in [false, true] {
                            let parameters: SceneParameters = widgetParameters(
                                slope: slope, position: Double(step) / 20, weather: weather, runs: runs
                            )
                            guard let places = SceneLinePlaces(parameters: parameters, canvas: canvas, size: size),
                                  let energy = places.energy
                            else { continue }
                            let coast = SceneCoastLayout(table: table, behind: parameters, in: layout)
                            let piece: WeatherPlace = layout.weatherPlaceOverGrass(figureAt: parameters.position)
                            var rows: [String: [Double]] = [:]
                            rows["bay"] = numbers(coast.bay)
                            rows["dunes"] = numbers(coast.dunes)
                            rows["path"] = numbers(coast.path)
                            rows["bank"] = numbers(coast.bank)
                            pictures.append([
                                "canvas": canvas.rawValue, "size": [Double(width), Double(height)], "slope": slope.rawValue,
                                "u": Double(step) / 20, "sky": name, "runs": runs, "line": sides(places.words),
                                "answer": sides(places.answer), "hintUnder": places.hint == .under, "energy": word(energy),
                                "recovery": word(places.recovery), "rows": rows,
                                "piece": [Double(piece.center.x), Double(piece.center.y), Double(piece.side)],
                                "lighthouse": SceneCoastLighthouse.place(in: layout, of: parameters, table: table),
                            ])
                        }
                    }
                }
            }
        }
        return write(
            ["pictures": pictures, "pools": try widgetPools()], to: path, what: "export-widgets, \(pictures.count) pictures"
        )
    } catch {
        print("export-widgets: \(error)")
        return 1
    }
}

/// The pool of shadow the light picture lays under each age, walking and running, on every slope and in every light, as
/// `WatercolorPathShadow` lays it on the path: how far its middle lies from the point he stands on, its length and its depth, as shares of
/// the child's height, and its strength.
private func widgetPools() throws -> [[String: Any]] {
    var pools: [[String: Any]] = []
    for age in ["child", "middle", "old"] {
        let body: FigureBody? = age == "child" ? nil : try FigureBody.load(contentsOf: bodyURL(age))
        let source = RigPoseSource(packs: FigurePoseSources.packs, body: body ?? .reference)
        let bodyHeight: Double = FigurePartArt.figureHeight * FigureBodyFit.heightRatio(of: body)
        let share: Double = FigureBodyFit.scale(of: body) / FigurePartArt.figureHeight
        for slope in SlopeTier.allCases {
            let layout = PlaceholderLayout(size: CGSize(width: 170, height: 170), canvas: .systemSmall, slope: slope)
            for runs in [false, true] {
                for (name, weather) in widgetSkies {
                    let parameters: SceneParameters = widgetParameters(slope: slope, position: 0.5, weather: weather, runs: runs)
                    let pose: FigurePose = source.pose(
                        for: FigurePoseRequest(parameters: parameters, slopeDegrees: layout.figureSlopeDegrees, time: nil)
                    )
                    let under = FigureGroundShadow.pool(under: pose, slopeDegrees: layout.figureSlopeDegrees, bodyHeight: bodyHeight)
                    for (night, minute) in [(false, 720.0), (true, 60.0)] {
                        let daylight = SceneDaylight(minuteOfDay: minute)
                        for side in [-1.0, 1.0] {
                            let light = FigureGroundShadow.Light(side: side, glow: daylight.glow, night: daylight.night, weather: weather)
                            let pool: FigureGroundShadow = under.lit(by: light).onPath
                            pools.append([
                                "age": age, "slope": slope.rawValue, "runs": runs, "sky": name, "night": night, "side": side,
                                "middle": pool.center * share, "length": pool.length * share, "depth": pool.depth * share,
                                "strength": pool.strength,
                            ])
                        }
                    }
                }
            }
        }
    }
    return pools
}
