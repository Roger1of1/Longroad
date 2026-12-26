import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// What a touch on the scene Home's picture lands on (`SceneTouchMap`, 25 December 2026, D-UI-25): the order of the targets and
/// their size, on the four slopes, on every phone from 320 x 568 (Display Zoom) to 440 x 956 pt, for the three bodies, along the
/// whole road, walking and seated, over a foot card with its two buttons and one with a focus session's row over them; and the
/// sky's piece standing clear of the figure.
@Suite("Scene touch map")
struct SceneTouchMapTests {

    /// The screens and their bottom insets.
    static let screens: [(size: CGSize, inset: CGFloat)] = [
        (CGSize(width: 320, height: 568), 0), (CGSize(width: 375, height: 667), 0), (CGSize(width: 402, height: 874), 34),
        (CGSize(width: 440, height: 956), 34),
    ]
    /// The child, the grown-up and the older man (`FigureBodyFit.measured`), and their name in `FigureReach`.
    static let bodies: [(ratio: Double, id: String?)] = [(1, nil), (1.189, "middle"), (0.992, "old")]
    /// What a focus session's row adds to the foot's card: its 52 pt and the rule under it.
    static let sessionRow: CGFloat = 53

    struct Case {
        let name: String
        let size: CGSize
        let footTop: CGFloat
        /// The line under the grabber, where it stands.
        let caption: CGRect?
        let geometry: SceneGeometry
        let map: SceneTouchMap
    }

    private static func parameters(_ slope: SlopeTier, u: Double, _ posture: Posture, _ weather: Weather?) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: u, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static func make(
        _ screen: (size: CGSize, inset: CGFloat), _ slope: SlopeTier, u: Double, body: (ratio: Double, id: String?),
        posture: Posture = .walking, weather: Weather? = .clear, row: CGFloat = 0
    ) -> Case {
        let geometry = SceneGeometry(
            size: screen.size, parameters: parameters(slope, u: u, posture, weather),
            context: .appFullScreen(screenBottomInset: screen.inset), figureHeightRatio: body.ratio,
            figureReach: FigureReach.of(bodyID: body.id, posture: posture, slope: slope)
        )
        let nominal: Double = SceneLayoutMetrics.FullScreen.footTop(height: Double(screen.size.height), bottomInset: Double(screen.inset))
        let footTop = CGFloat(nominal) - row
        // The line under the grabber stands until the picture has been touched once, but never while a session runs.
        let placed = SceneNotebookHandle.place(
            geometry: geometry, footTop: footTop, caption: row == 0 ? SceneNotebookHandleTests.caption : nil
        )
        return Case(
            name: "\(screen.size) \(slope) u = \(u) body \(body.id ?? "child") \(posture) row \(row)", size: screen.size,
            footTop: footTop, caption: placed?.caption, geometry: geometry,
            map: SceneTouchMap(geometry: geometry, grabber: placed?.grabber?.target ?? .zero, footTop: footTop)
        )
    }

    /// Every screen, slope, body, place on the road (tenths) and posture group, without a session and with one.
    private static func everyCase() -> [Case] {
        var cases: [Case] = []
        for row in [0, sessionRow] {
            for screen in screens {
                for slope in SlopeTier.allCases {
                    for body in bodies {
                        for step in 0...10 {
                            for posture in [Posture.walking, .resting] {
                                cases.append(make(screen, slope, u: Double(step) / 10, body: body, posture: posture, row: row))
                            }
                        }
                    }
                }
            }
        }
        return cases
    }

    @Test("The person comes first: every place his frames reach is his, also over the line, the hill and the grabber")
    func personFirst() {
        for each in Self.everyCase() {
            let rect: CGRect = each.geometry.figureRect
            #expect(each.map.target(at: CGPoint(x: rect.midX, y: rect.midY)) == .part(.you), "\(each.name)")
            for zone in each.geometry.figureZones {
                for point in [
                    CGPoint(x: zone.midX, y: zone.midY), CGPoint(x: zone.minX + 1, y: zone.maxY - 1),
                    CGPoint(x: zone.maxX - 1, y: zone.maxY - 1), CGPoint(x: zone.minX + 1, y: zone.minY + 1),
                ] {
                    #expect(each.map.target(at: point) == .part(.you), "\(each.name) at \(point)")
                }
            }
        }
    }

    @Test("The grabber comes before the hill, whole, wherever it stands")
    func grabberBeforeTheHill() {
        for each in Self.everyCase() {
            let grabber: CGRect = each.map.grabber
            #expect(!grabber.isEmpty, "\(each.name): no grabber")
            for x in [grabber.minX + 1, grabber.midX, grabber.maxX - 1] {
                for y in [grabber.minY + 1, grabber.midY, grabber.maxY - 1] {
                    #expect(each.map.target(at: CGPoint(x: x, y: y)) == .grabber, "\(each.name) at \(x), \(y)")
                }
            }
            #expect(each.map.target(at: CGPoint(x: grabber.minX - 1, y: grabber.maxY - 1)) == .part(.hill), "\(each.name)")
        }
    }

    @Test("A finger on the line under the grabber means the road it lies on, on every one of its words, and never the Notebook")
    func theWordsAreTheRoads() throws {
        for each in Self.everyCase() where each.footTop > 0 {
            guard let line = each.caption else {
                #expect(each.name.hasSuffix("row \(Self.sessionRow)"), "\(each.name): no line")
                continue
            }
            for x in stride(from: line.minX, through: line.maxX, by: 6) {
                for y in [line.minY, line.midY, line.maxY] {
                    #expect(each.map.target(at: CGPoint(x: x, y: y)) == .part(.hill), "\(each.name) at \(x), \(y)")
                }
            }
        }
    }

    @Test("Every target is at least 44 points wide and high")
    func sizes() {
        for each in Self.everyCase() {
            let person: CGRect = each.map.person.reduce(CGRect.null) { $0.union($1) }
            #expect(person.width >= SceneTouchMap.least && person.height >= SceneTouchMap.least, "\(each.name): \(person)")
            #expect(each.map.grabber.width >= SceneTouchMap.least && each.map.grabber.height >= SceneTouchMap.least, "\(each.name): \(each.map.grabber)")
            guard let sky = each.map.sky else {
                Issue.record("\(each.name): no sky")
                continue
            }
            #expect(sky.width >= SceneTouchMap.least && sky.height >= SceneTouchMap.least, "\(each.name): \(sky)")
            #expect(Self.freeHill(in: each) != nil, "\(each.name): no 44 pt of the hill beside him and the grabber")
        }
    }

    /// A 44 x 44 pt box, all of it the hill's, beside the person and the grabber.
    private static func freeHill(in each: Case) -> CGRect? {
        let side: CGFloat = SceneTouchMap.least
        for x in stride(from: CGFloat(0), through: each.size.width - side, by: 4) {
            let box = CGRect(x: x, y: each.footTop - side, width: side, height: side)
            let points: [CGPoint] = [0, 0.25, 0.5, 0.75, 1].flatMap { (dx: CGFloat) in
                [0, 0.25, 0.5, 0.75, 1].map { (dy: CGFloat) in
                    CGPoint(x: box.minX + dx * (side - 0.5), y: box.minY + dy * (side - 0.5))
                }
            }
            if points.allSatisfy({ each.map.target(at: $0) == .part(.hill) }) { return box }
        }
        return nil
    }

    @Test("The road answers along the whole line, from edge to edge, on both sides of it")
    func alongTheLine() {
        for each in Self.everyCase() {
            for x in stride(from: CGFloat(1), to: each.size.width, by: 9) {
                let line: CGFloat = each.geometry.groundY(at: x)
                for dy in [-SceneTouchMap.overTheLine + 1, 0, 8] {
                    let point = CGPoint(x: x, y: line + dy)
                    let target = each.map.target(at: point)
                    #expect(target == .part(.hill) || target == .part(.you) || target == .grabber, "\(each.name) at \(point): \(String(describing: target))")
                }
                #expect(each.footTop - each.map.hillTop(at: x) >= SceneTouchMap.least)
            }
        }
    }

    @Test("The sky's piece answers, and the open sky beside it does not")
    func sky() {
        for each in Self.everyCase() {
            let piece: CGRect = each.geometry.skyRect
            #expect(each.map.target(at: CGPoint(x: piece.midX, y: piece.midY)) == .part(.sky), "\(each.name)")
            // The far side of the sky, over his head.
            let side: CGFloat = each.geometry.skyIsTrailing ? 12 : each.size.width - 12
            #expect(each.map.target(at: CGPoint(x: side, y: piece.minY - 30)) == nil, "\(each.name)")
        }
    }

    @Test("On a morning without an energy reading the place of the sky's piece still answers, clear of him, and nothing else of the sky")
    func blankSky() {
        for screen in Self.screens {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for step in 0...10 {
                        let each = Self.make(screen, slope, u: Double(step) / 10, body: body, weather: nil)
                        #expect(each.geometry.skyRect == .zero, "\(each.name): nothing is painted there")
                        let place: CGRect = each.geometry.skyPlace
                        #expect(place == Self.make(screen, slope, u: Double(step) / 10, body: body, weather: .cloudy).geometry.skyRect, "\(each.name)")
                        for point in [
                            CGPoint(x: place.midX, y: place.midY), CGPoint(x: place.minX + 1, y: place.minY + 1),
                            CGPoint(x: place.maxX - 1, y: place.midY),
                        ] {
                            #expect(each.map.target(at: point) == .part(.sky), "\(each.name) at \(point)")
                        }
                        let side: CGFloat = each.geometry.skyIsTrailing ? 12 : each.size.width - 12
                        #expect(each.map.target(at: CGPoint(x: side, y: place.minY - 30)) == nil, "\(each.name)")
                    }
                }
            }
        }
    }

    @Test("With body age off he has no page, and the road under him answers instead of nothing")
    func withoutHisPage() {
        for each in Self.everyCase() {
            let map = SceneTouchMap(geometry: each.geometry, grabber: each.map.grabber, footTop: each.footTop, hasPerson: false)
            #expect(map.person.isEmpty)
            let feet: CGPoint = each.geometry.figureGround
            #expect(map.target(at: CGPoint(x: feet.x, y: feet.y - 4)) == .part(.hill) || map.grabber.contains(CGPoint(x: feet.x, y: feet.y - 4)), "\(each.name)")
            #expect(map.target(at: each.geometry.figureHead) != .part(.you), "\(each.name)")
        }
    }

    @Test("Under the card's top nothing answers; the card has its own buttons there")
    func underTheCard() {
        let each = Self.make(Self.screens[2], .steady, u: 0.2, body: Self.bodies[0])
        #expect(each.map.target(at: CGPoint(x: 380, y: each.footTop - 1)) == .part(.hill))
        #expect(each.map.target(at: CGPoint(x: 380, y: each.footTop)) == nil)
    }

    @Test("Where a tall card comes up over the ground, the road still answers for 44 points above it")
    func aTallCard() {
        // The strip at the largest text sizes, about 330 pt more than at the usual size.
        for screen in Self.screens {
            let each = Self.make(screen, .steady, u: 0.2, body: Self.bodies[2], row: 330)
            let x: CGFloat = screen.size.width - 30
            #expect(each.geometry.groundY(at: x) > each.footTop, "\(each.name): the card does not reach the ground here")
            #expect(each.map.target(at: CGPoint(x: x, y: each.footTop - 43)) == .part(.hill), "\(each.name)")
        }
    }

    /// Until later on 25 December 2026 it stood a little larger while its answer did, and was held clear of him at that size.
    @Test("The sky's piece stands whole on the screen and clear of him, so that a touch on the one never means the other")
    func theSkysPieceIsClearOfHim() {
        for screen in Self.screens {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for step in 0...10 {
                        for weather in [Weather.clear, .cloudy, .rain] {
                            for posture in [Posture.walking, .resting] {
                                let each = Self.make(screen, slope, u: Double(step) / 10, body: body, posture: posture, weather: weather)
                                let rect: CGRect = each.geometry.skyRect
                                for zone in each.geometry.figureZones {
                                    #expect(!rect.intersects(zone), "\(each.name) \(weather): \(rect) over \(zone)")
                                }
                                #expect(rect.minX >= 0 && rect.maxX <= screen.size.width, "\(each.name) \(weather): \(rect)")
                            }
                        }
                    }
                }
            }
        }
    }
}
