import FigureRig
import Foundation
import SceneEngine

// The picture of the Home Screen widget in which he lives off the Mac (25 December 2026): SceneRendering's layout
// (`SceneComposition.living`) and the coast behind him with its lighthouse (`SceneCoastLayout+Widget`) are pure, so the probe links them and
// writes their numbers. In `run.sh check` tools/watercolor-art/render_living_widget.py holds its copies against them (`layout`); it lays the
// pool of shadow under him by them too.
//
//   run.sh export-widgets OUT.json    every size, slope, sky and twentieth of the road, he on his feet and in a run

/// The widgets' sizes on every iPhone Longroad runs on, as the tests' `HomeScreenWidgets.sizes` lists them.
private let widgetSizes: [(canvas: SceneCanvas, width: CGFloat, height: CGFloat)] = {
    let small: [CGFloat] = [170, 169, 159, 158, 155, 148, 141]
    let medium: [(CGFloat, CGFloat)] = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]
    return small.map { (SceneCanvas.systemSmall, $0, $0) } + medium.map { (SceneCanvas.systemMedium, $0.0, $0.1) }
}()

private let widgetSkies: [(name: String, weather: Weather)] = [("clear", .clear), ("cloudy", .cloudy), ("rain", .rain)]

private func widgetParameters(slope: SlopeTier, position: Double, weather: Weather, runs: Bool) -> SceneParameters {
    widgetParameters(slope: slope, position: position, weather: weather, posture: runs ? .running : .walking)
}

private func widgetParameters(slope: SlopeTier, position: Double, weather: Weather, posture: Posture) -> SceneParameters {
    SceneParameters(
        slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
        spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [],
        figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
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
                            let coast = SceneCoastLayout(table: table, behind: parameters, in: layout)
                            let piece: WeatherPlace = layout.weatherPlaceOverGrass(figureAt: parameters.position)
                            var rows: [String: [Double]] = [:]
                            rows["bay"] = numbers(coast.bay)
                            rows["dunes"] = numbers(coast.dunes)
                            rows["path"] = numbers(coast.path)
                            rows["bank"] = numbers(coast.bank)
                            pictures.append([
                                "canvas": canvas.rawValue, "size": [Double(width), Double(height)], "slope": slope.rawValue,
                                "u": Double(step) / 20, "sky": name, "runs": runs, "rows": rows,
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

/// Each age, the body the widget's pools are made for, and its poses.
private func widgetPeople() throws -> [(age: String, body: FigureBody?, source: RigPoseSource)] {
    try ["child", "middle", "old"].map { age -> (age: String, body: FigureBody?, source: RigPoseSource) in
        let body: FigureBody? = age == "child" ? nil : try FigureBody.load(contentsOf: bodyURL(age))
        return (age, body, RigPoseSource(packs: FigurePoseSources.packs, body: body ?? .reference))
    }
}

/// The widget's pool is one under everything a person does there (`SceneLivingShadow`, 1 January 2027): the same whatever posture the picture
/// names, and between the walk's and the seat's, so that no entry that begins on a seat lays another one than the entry before.
func checkLivingShadow() {
    do {
        var report: [String] = []
        for (age, body, source) in try widgetPeople() {
            let height: Double = FigurePartArt.figureHeight * FigureBodyFit.heightRatio(of: body)
            var shares: [Double] = []
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: CGSize(width: 170, height: 170), canvas: .systemSmall, slope: slope, composition: .living)
                let degrees: Double = layout.figureSlopeDegrees
                func parameters(_ posture: Posture) -> SceneParameters { widgetParameters(slope: slope, position: 0.5, weather: .clear, posture: posture) }
                func alone(_ posture: Posture) -> FigureGroundShadow {
                    let pose: FigurePose = source.pose(for: FigurePoseRequest(parameters: parameters(posture), slopeDegrees: degrees, time: nil))
                    return .pool(under: pose, slopeDegrees: degrees, bodyHeight: height)
                }
                let pools: [FigureGroundShadow] = [Posture.walking, .standing, .resting, .running].map { posture in
                    SceneLivingShadow.pool(of: body, in: parameters(posture), slopeDegrees: degrees, source: source)
                }
                expect(pools.allSatisfy { $0 == pools[0] }, "the widget's pool under \(age) on \(slope) changes with what they do")
                let walk: Double = alone(.walking).length, seat: Double = alone(.resting).length
                expect(pools[0].length > walk && pools[0].length < seat, "\(age) on \(slope): a pool of \(pools[0].length), not between \(walk) and \(seat)")
                shares.append(pools[0].onPath.length / FigurePartArt.figureHeight)
            }
            report.append(String(format: "%@'s %.2f to %.2f of the child's height", age, shares.min() ?? 0, shares.max() ?? 0))
        }
        print("the widget's pool, one under everything they do: " + report.joined(separator: ", "))
    } catch {
        expect(false, "the widget's pool: \(error)")
    }
}

/// The pool of shadow the light picture lays under each age, the same whatever they do (`SceneLivingShadow`), on every slope and in every light,
/// as `WatercolorPathShadow` lays it on the path: how far its middle lies from the point he stands on, its length and its depth, as shares of
/// the child's height, and its strength.
private func widgetPools() throws -> [[String: Any]] {
    var pools: [[String: Any]] = []
    for (age, body, source) in try widgetPeople() {
        let share: Double = FigureBodyFit.scale(of: body) / FigurePartArt.figureHeight
        for slope in SlopeTier.allCases {
            let layout = PlaceholderLayout(size: CGSize(width: 170, height: 170), canvas: .systemSmall, slope: slope)
            for runs in [false, true] {
                for (name, weather) in widgetSkies {
                    let parameters: SceneParameters = widgetParameters(slope: slope, position: 0.5, weather: weather, runs: runs)
                    let under = SceneLivingShadow.pool(of: body, in: parameters, slopeDegrees: layout.figureSlopeDegrees, source: source)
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
