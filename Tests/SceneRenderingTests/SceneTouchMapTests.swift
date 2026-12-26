import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// What a touch on the scene Home's picture lands on (`SceneTouchMap`, 25 December 2026, D-UI-25): the order of the targets and
/// their size, on the four slopes, on every phone from 320 x 568 (Display Zoom) to 440 x 956 pt, for the three bodies, along the
/// whole road, walking and seated, on an ordinary day, whose foot has no card (D-UI-30, a day later), over the sample day's card and over a
/// focus session's; and the sky's piece standing clear of the figure.
@Suite("Scene touch map")
struct SceneTouchMapTests {

    /// The screens and their bottom insets.
    static let screens: [(size: CGSize, inset: CGFloat)] = [
        (CGSize(width: 320, height: 568), 0), (CGSize(width: 375, height: 667), 0), (CGSize(width: 402, height: 874), 34),
        (CGSize(width: 440, height: 956), 34),
    ]
    /// The child, the grown-up and the older man (`FigureBodyFit.measured`), and their name in `FigureReach`.
    static let bodies: [(ratio: Double, id: String?)] = [(1, nil), (1.189, "middle"), (0.992, "old")]
    /// What a focus session's row adds to a card with one line of buttons: its 52 pt and the rule under it.
    static let sessionRow: CGFloat = 53

    /// What stands at the foot: nothing (Home's ordinary day), the sample day's card, or a card that much higher.
    enum Foot: Equatable {
        case open
        case card(row: CGFloat)

        static let all: [Foot] = [.open, .card(row: 0), .card(row: sessionRow)]
    }

    struct Case {
        let name: String
        let size: CGSize
        let foot: Foot
        /// Where the hill ends: the card's top, or the screen's lower edge.
        let footTop: CGFloat
        let placed: SceneNotebookHandle.Placed?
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
        posture: Posture = .walking, weather: Weather? = .clear, foot: Foot = .open
    ) -> Case {
        let geometry = SceneGeometry(
            size: screen.size, parameters: parameters(slope, u: u, posture, weather),
            context: .appFullScreen(screenBottomInset: screen.inset), figureHeightRatio: body.ratio,
            figureReach: FigureReach.of(bodyID: body.id, posture: posture, slope: slope)
        )
        let nominal: Double = SceneLayoutMetrics.FullScreen.footTop(height: Double(screen.size.height), bottomInset: Double(screen.inset))
        // The line stands until the picture has been touched once, but never while a session runs.
        let placed: SceneNotebookHandle.Placed?
        let footTop: CGFloat
        switch foot {
        case .open:
            footTop = screen.size.height
            placed = SceneNotebookHandle.place(
                geometry: geometry, foot: .open(bottomInset: screen.inset), hasNote: true, caption: SceneNotebookHandleTests.caption
            )
        case .card(let row):
            footTop = CGFloat(nominal) - row
            placed = SceneNotebookHandle.place(
                geometry: geometry, foot: .card(top: footTop), caption: row == 0 ? SceneNotebookHandleTests.captionAlone : nil
            )
        }
        return Case(
            name: "\(screen.size) \(slope) u = \(u) body \(body.id ?? "child") \(posture) \(foot)", size: screen.size, foot: foot,
            footTop: footTop, placed: placed, geometry: geometry,
            map: SceneTouchMap(
                geometry: geometry, grabber: placed?.grabber?.target ?? .zero, note: placed?.note ?? .zero, footTop: footTop
            )
        )
    }

    /// Every screen, slope, body, place on the road (tenths) and posture group, with each foot.
    private static func everyCase() -> [Case] {
        var cases: [Case] = []
        for foot in Foot.all {
            for screen in screens {
                for slope in SlopeTier.allCases {
                    for body in bodies {
                        for step in 0...10 {
                            for posture in [Posture.walking, .resting] {
                                cases.append(make(screen, slope, u: Double(step) / 10, body: body, posture: posture, foot: foot))
                            }
                        }
                    }
                }
            }
        }
        return cases
    }

    @Test("The person comes first: every place his frames reach is his, also over the line, the hill and the marks")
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

    @Test("The grabber and the note's mark come before the hill, whole, on every ordinary day")
    func theMarksBeforeTheHill() {
        for each in Self.everyCase() where each.foot == .open {
            for (mark, target) in [(each.map.grabber, SceneTouchMap.Target.grabber), (each.map.note, .note)] {
                #expect(!mark.isEmpty, "\(each.name): no \(target)")
                for x in [mark.minX + 1, mark.midX, mark.maxX - 1] {
                    for y in [mark.minY + 1, mark.midY, mark.maxY - 1] {
                        #expect(each.map.target(at: CGPoint(x: x, y: y)) == target, "\(each.name) at \(x), \(y)")
                    }
                }
                #expect(each.map.target(at: CGPoint(x: mark.minX - 1, y: mark.maxY - 1)) == .part(.hill), "\(each.name)")
            }
        }
    }

    /// Under the grabber until 26 December 2026, over it since; over a card the words stand alone.
    @Test("A finger on the line means the road it speaks of, on every one of its words, and never the Notebook")
    func theWordsAreTheRoads() throws {
        for each in Self.everyCase() where each.foot != .card(row: Self.sessionRow) {
            let line: CGRect = try #require(each.placed?.caption, "\(each.name): no line")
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
            if each.foot == .open {
                for mark in [each.map.grabber, each.map.note] {
                    #expect(mark.width >= SceneTouchMap.least && mark.height >= SceneTouchMap.least, "\(each.name): \(mark)")
                }
            }
            guard let sky = each.map.sky else {
                Issue.record("\(each.name): no sky")
                continue
            }
            #expect(sky.width >= SceneTouchMap.least && sky.height >= SceneTouchMap.least, "\(each.name): \(sky)")
            #expect(Self.freeHill(in: each) != nil, "\(each.name): no 44 pt of the hill beside him and the marks")
        }
    }

    /// A 44 x 44 pt box, all of it the hill's, beside the person and the marks.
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
                    #expect(target == .part(.hill) || target == .part(.you), "\(each.name) at \(point): \(String(describing: target))")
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
            #expect(map.target(at: CGPoint(x: feet.x, y: feet.y - 4)) == .part(.hill), "\(each.name)")
            #expect(map.target(at: each.geometry.figureHead) != .part(.you), "\(each.name)")
        }
    }

    @Test("Under the card's top nothing answers, the card has its own buttons there; without a card the grass is the road's down to the screen's edge")
    func theFoot() {
        let card = Self.make(Self.screens[2], .steady, u: 0.2, body: Self.bodies[0], foot: .card(row: 0))
        #expect(card.map.target(at: CGPoint(x: 380, y: card.footTop - 1)) == .part(.hill))
        #expect(card.map.target(at: CGPoint(x: 380, y: card.footTop)) == nil)
        let open = Self.make(Self.screens[2], .steady, u: 0.2, body: Self.bodies[0])
        #expect(open.map.target(at: CGPoint(x: 100, y: open.size.height - 1)) == .part(.hill))
    }

    @Test("Where a tall card comes up over the ground, the road still answers for 44 points above it")
    func aTallCard() {
        // The strip at the largest text sizes, about 330 pt more than at the usual size.
        for screen in Self.screens {
            let each = Self.make(screen, .steady, u: 0.2, body: Self.bodies[2], foot: .card(row: 330))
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
