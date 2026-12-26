import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The close-ups at the top of the pages behind Home's picture (D-UI-28, `SceneLayoutMetrics.CloseUp`), on every width a sheet has.
@Suite("Close-up compositions")
struct CloseUpLayoutTests {

    private static let widths: [Double] = [375, 390, 393, 402, 430, 440]
    private static let closeUps: [SceneComposition] = SceneComposition.allCases.filter { SceneLayoutMetrics.closeUp($0, slope: .steady) != nil }

    private static func layout(
        _ composition: SceneComposition, _ slope: SlopeTier, width: Double = 402, insets: SceneLayoutInsets = .zero
    ) -> PlaceholderLayout {
        PlaceholderLayout(
            size: CGSize(width: width, height: SceneLayoutMetrics.CloseUp.height), canvas: .appScreen, slope: slope, insets: insets,
            composition: composition
        )
    }

    /// The bodies' drawn heights over the child's (`FigureBodyFit.measured`, which needs the rig and is not on Linux).
    private static let bodies: [(name: String, height: Double)] = [("child", 1), ("middle", 1.189), ("old", 0.992)]

    /// Where his hair is at the top of a step: 1.08 of any body's own height over his ground point (`SceneLayoutMetrics.figureHeadroom` is
    /// the grown-up's, in the child's heights).
    private static func top(_ layout: PlaceholderLayout, height: Double) -> Double {
        Double(layout.groundPoint(at: 0.5).y) - Double(layout.figureHeight) * height * 1.08
    }

    @Test("On the 402 pt sheet he stands where the sample has him, on every slope")
    func theSamplesNumbers() {
        let road: [(slope: SlopeTier, x: Double, y: Double)] = [(.go, 112, 138), (.steady, 112, 152), (.care, 112, 168), (.recover, 92, 176)]
        for (slope, x, y) in road {
            let layout = Self.layout(.closeRoad, slope)
            let foot: CGPoint = layout.groundPoint(at: 0.5)
            #expect(isApproximatelyEqual(Double(foot.x), x, tolerance: 1e-9) && isApproximatelyEqual(Double(foot.y), y, tolerance: 1e-9))
            #expect(isApproximatelyEqual(Double(layout.figureHeight), 104, tolerance: 1e-9))
            #expect(layout.composition == .closeRoad)
        }
    }

    @Test("He stands at one place at every hour, and the ground runs through his feet from edge to edge at the slope's own angle")
    func oneLine() {
        for composition in Self.closeUps {
            for slope in SlopeTier.allCases {
                for width in Self.widths {
                    let layout = Self.layout(composition, slope, width: width)
                    let foot: CGPoint = layout.groundPoint(at: 0)
                    #expect(layout.groundPoint(at: 1) == foot)
                    #expect(isApproximatelyEqual(Double(layout.groundY(at: foot.x)), Double(foot.y), tolerance: 1e-9))
                    let line: [CGPoint] = layout.groundPolyline
                    let climb: Double = Double(line[0].y - line[1].y) / width
                    let expected: Double = composition == .closeSky ? 0 : tan(slope.degrees * .pi / 180)
                    #expect(isApproximatelyEqual(climb, expected, tolerance: 1e-9))
                }
            }
        }
    }

    @Test("Whole on the road and in his seat, in every body, with the ground in the picture")
    func whole() {
        for slope in SlopeTier.allCases {
            for width in Self.widths {
                for composition in [SceneComposition.closeRoad, .closeSeated] {
                    let layout = Self.layout(composition, slope, width: width)
                    #expect(layout.groundPoint(at: 0.5).y < SceneLayoutMetrics.CloseUp.height)
                    #expect(layout.hillTop < layout.size.height)
                }
                for body in Self.bodies {
                    #expect(Self.top(Self.layout(.closeRoad, slope, width: width), height: body.height) >= 0, "\(slope) \(width) \(body.name)")
                }
            }
        }
    }

    @Test("On You today his head is in the picture and his feet are under it, from the knees up in each body")
    func fromTheKneesUp() {
        let compositions: [SceneComposition] = [.closeChild, .closeMiddle, .closeOld]
        for (composition, body) in zip(compositions, Self.bodies) {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(composition, slope)
                let height: Double = Double(layout.figureHeight) * body.height
                let hidden: Double = (Double(layout.groundPoint(at: 0.5).y) - SceneLayoutMetrics.CloseUp.height) / height
                #expect((0.1...0.3).contains(hidden), "\(composition) \(hidden)")
                #expect(Self.top(layout, height: body.height) >= 8, "\(composition)")
            }
        }
    }

    @Test("Which close-up he gets: his body of today on his feet, one for every body where he sits")
    func thePerson() {
        #expect(SceneComposition.closeUp(posture: .walking, bodyAge: nil) == .closeChild)
        #expect(SceneComposition.closeUp(posture: .standing, bodyAge: "middle") == .closeMiddle)
        #expect(SceneComposition.closeUp(posture: .running, bodyAge: "old") == .closeOld)
        for age in [nil, "middle", "old"] as [String?] {
            #expect(SceneComposition.closeUp(posture: .resting, bodyAge: age) == .closeSeated)
            #expect(SceneComposition.closeUp(posture: .reading, bodyAge: age) == .closeSeated)
        }
    }

    @Test("The sky's piece stands in the sky's own close-up only, in the middle of its stretch, whole beside the next one's")
    func theSkysPiece() {
        for composition in Self.closeUps {
            for slope in SlopeTier.allCases {
                #expect(Self.layout(composition, slope).showsSkyPiece == (composition == .closeSky))
            }
        }
        for width in Self.widths {
            for index in 0..<3 {
                let insets = SceneLayoutInsets(top: 0, leading: Double(index) / 3, bottom: 0, trailing: Double(2 - index) / 3)
                let layout = Self.layout(.closeSky, .recover, width: width, insets: insets)
                let stretch: ClosedRange<Double> = (width * Double(index) / 3)...(width * Double(index + 1) / 3)
                #expect(isApproximatelyEqual(Double(layout.weatherPlace(figureAt: 1).center.x), (stretch.lowerBound + stretch.upperBound) / 2, tolerance: 1e-9))
                for weather in Weather.allCases {
                    let reach: CGRect = SceneGeometry.skyReach(
                        WatercolorSky.pieces(weather, in: layout, figureAt: 0.5), weatherSize: layout.weatherSize
                    )
                    #expect(Double(reach.minX) >= stretch.lowerBound && Double(reach.maxX) <= stretch.upperBound, "\(weather) \(width)")
                    #expect(reach.minY > 44 && reach.maxY < 136, "\(weather): \(reach.minY) to \(reach.maxY)")
                }
            }
        }
    }

    /// The clouds stand out to the right of their light, so the page moves the piece of medium and of low energy a little to the left. Only
    /// the Mac builds the page: its number is read from its source.
    @Test("On the Energy page each stretch's piece hangs in the middle of its words, within two points")
    func theSkysPieceOverItsWords() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let page = try String(contentsOf: root.appendingPathComponent("App/Home/Detail/EnergySky.swift"), encoding: .utf8)
        let line = try #require(page.firstMatch(of: /let nudge: Double = weather == \.clear \? 0 : (0\.\d+)\n/), "the clouds' nudge")
        let nudge: Double = try #require(Double(line.output.1))
        for width in Self.widths {
            for weather in Weather.allCases {
                let trailing: Double = weather == .clear ? 0 : nudge
                let insets = SceneLayoutInsets(top: 0, leading: 2.0 / 3, bottom: 0, trailing: trailing)
                let layout = Self.layout(.closeSky, .steady, width: width, insets: insets)
                let pieces: [SkyPiece] = WatercolorSky.pieces(weather, in: layout, figureAt: 0.5)
                let paint: CGRect = pieces.reduce(CGRect.null) { whole, piece in whole.union(piece.paintRect) }
                #expect(abs(Double(paint.midX) - width * 5 / 6) < 2, "\(weather) \(width): \(paint.midX)")
            }
        }
    }

    @Test("Home's two pictures and the widgets keep their piece and their hill")
    func theOthers() {
        #expect(SceneLayoutMetrics.closeUp(.framed, slope: .go) == nil && SceneLayoutMetrics.closeUp(.fullScreen, slope: .go) == nil)
        for canvas in SceneCanvas.allCases where canvas != .appScreen {
            // A widget family is composed as it always was, whatever the context says.
            let layout = PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: .care, composition: .closeRoad)
            #expect(layout.showsSkyPiece && layout.composition == .framed)
        }
        #expect(PlaceholderLayout(size: CGSize(width: 402, height: 874), canvas: .appScreen, slope: .go, composition: .fullScreen).showsSkyPiece)
    }

    @Test("A host reads no sky from a close-up without its piece")
    func geometry() {
        let parameters = SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let road = SceneGeometry(size: CGSize(width: 402, height: 196), parameters: parameters, context: .closeUp(.closeRoad))
        #expect(road.skyRect == .zero)
        #expect(road.figureGround.x == 112)
    }
}
