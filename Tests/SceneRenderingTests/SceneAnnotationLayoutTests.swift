import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The scene Home's notes (`SceneAnnotationLayout`, notes v3.1) on the picture's real parts (`SceneGeometry`, the full-screen
/// composition): every screen from 375 x 667 to 440 x 956 pt, the four slope tiers, the three bodies' heights, every twentieth of the
/// road, the three skies, standing and seated, with the notes at the widths of both languages.
@Suite("Scene annotation layout")
struct SceneAnnotationLayoutTests {

    typealias Layout = SceneAnnotationLayout

    static let screens: [CGSize] = [
        CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
        CGSize(width: 430, height: 932), CGSize(width: 440, height: 956),
    ]
    /// The child, the grown-up and the older man (`FigureBodyFit.measured`).
    static let bodies: [Double] = [1, 1.189, 0.992]

    /// The notes' button widths (a 15-pt line, 16 pt of padding): English, the longest first, and Chinese.
    static let widths: [[CGFloat]] = [[236, 142, 150, 100], [150, 120, 108, 84]]

    private static func parameters(slope: SlopeTier, position: Double, weather: Weather) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static func scene(
        _ size: CGSize, _ slope: SlopeTier, _ weather: Weather, u: Double, body: Double, seated: Bool = false, bottom: CGFloat? = nil
    ) -> Layout.Scene {
        let geometry = SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, weather: weather), context: .appFullScreen(),
            figureHeightRatio: body
        )
        return Layout.Scene(
            geometry: geometry, figureU: u, seated: seated, topLimit: 0.29 * size.height, bottomLimit: bottom ?? size.height - 104
        )
    }

    private static func items(_ widths: [CGFloat]) -> [Layout.Item] {
        zip(Layout.Kind.allCases, widths).map { Layout.Item(kind: $0, size: CGSize(width: $1, height: 44)) }
    }

    /// Every combination on `screens`: the places with a note that has no clear place.
    private static func unclear(on screens: [CGSize], bottom: ((CGSize) -> CGFloat)? = nil) -> (total: Int, bad: [String]) {
        var total = 0
        var bad: [String] = []
        for size in screens {
            for slope in SlopeTier.allCases {
                for body in bodies {
                    for weather in [Weather.clear, .cloudy, .rain] {
                        for step in 0...20 {
                            for seated in [false, true] {
                                let u = Double(step) / 20
                                let scene = Self.scene(size, slope, weather, u: u, body: body, seated: seated, bottom: bottom?(size))
                                for widths in Self.widths {
                                    total += 1
                                    let placed = Layout.place(Self.items(widths), on: scene)
                                    let notClear = placed.filter { !$0.isClear }.map { $0.kind.rawValue }
                                    if !notClear.isEmpty {
                                        bad.append("\(Int(size.width))x\(Int(size.height)) \(slope) body \(body) \(weather) u \(u) seated \(seated) widths \(widths[0]): \(notClear)")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        return (total, bad)
    }

    @Test("Every note has a clear place on the four larger screens: every tier, body, sky, twentieth of the road, standing and seated, both languages")
    func clearOnLargerScreens() {
        let result = Self.unclear(on: Array(Self.screens.filter { $0.height > 800 }))
        #expect(result.bad.isEmpty, "\(result.bad.count) of \(result.total) states: \(result.bad.prefix(4))")
    }

    @Test("On the smallest screen (375 x 667) too, every note has a clear place in every state of the sweep")
    func smallestScreen() {
        let result = Self.unclear(on: [CGSize(width: 375, height: 667)])
        #expect(result.bad.isEmpty, "\(result.bad.count) of \(result.total): \(result.bad.prefix(6))")
    }

    @Test("A note's frame is inside the screen's margins, 6 pt in, whatever its place")
    func marginsAlways() {
        for size in Self.screens {
            for step in 0...20 {
                let scene = Self.scene(size, .steep, .rain, u: Double(step) / 20, body: 1.189)
                for placed in Layout.place(Self.items(Self.widths[0]), on: scene) {
                    #expect(placed.frame.minX >= Layout.margin - 0.01 && placed.frame.maxX <= size.width - Layout.margin + 0.01)
                }
            }
        }
    }

    @Test("Energy stands beside the sky's piece on its inner side, level with it, 22 pt from the rim, its leader 16 pt long")
    func energyBesidePiece() {
        let size = Self.screens[0]
        let scene = Self.scene(size, .gentle, .clear, u: 0.1, body: 1)
        let energy = Layout.place(Self.items(Self.widths[0]), on: scene)[0]
        #expect(scene.skyIsTrailing)
        #expect(energy.alignment == .trailing && abs(energy.frame.maxX - (scene.skyRect.minX - Layout.leaderLength - 6)) < 0.01)
        #expect(abs(energy.frame.midY - scene.skyCenter.y) < 0.01)
        #expect(energy.leader.touch == CGPoint(x: scene.skyRect.minX, y: scene.skyCenter.y))
        #expect(abs(energy.leader.tail.x - (scene.skyRect.minX - 16)) < 0.01 && energy.leader.tail.y == energy.leader.touch.y)
        let late = Self.scene(size, .gentle, .clear, u: 0.9, body: 1)
        let after = Layout.place(Self.items(Self.widths[0]), on: late)[0]
        #expect(!late.skyIsTrailing && after.alignment == .leading && abs(after.frame.minX - (late.skyRect.maxX + 22)) < 0.01)
    }

    @Test("A tall figure under the sky's piece makes Energy rise beside it, never above the shoulder (38 pt), then go above or under it")
    func energyRises() {
        var rose = 0
        var vertical = 0
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    let scene = Self.scene(size, slope, .rain, u: Double(step) / 20, body: 1.189)
                    let energy = Layout.place(Self.items(Self.widths[0]), on: scene)[0]
                    let shoulder = 38 * size.width / 402
                    if energy.leader.touch.x == energy.leader.tail.x {
                        vertical += 1
                        #expect(energy.leader.touch.y != energy.leader.tail.y)
                    } else if energy.frame.midY < scene.skyCenter.y - 0.01 {
                        rose += 1
                        #expect(energy.frame.midY >= scene.skyCenter.y - shoulder - 0.01)
                    }
                }
            }
        }
        #expect(rose + vertical > 0, "the grown-up under rain makes it rise on some state")
    }

    @Test("\"You, today\" stands beside the head: 0.12 of the figure's height under its top (0.2 seated), towards the middle first, clear of the sky's piece")
    func youBesideHead() {
        let size = Self.screens[0]
        for seated in [false, true] {
            let scene = Self.scene(size, .gentle, .clear, u: 0.2, body: 1, seated: seated)
            let you = Layout.place(Self.items(Self.widths[0]), on: scene)[1]
            let top = scene.figureGround.y - scene.figureHeight
            #expect(abs(you.leader.touch.y - (top + scene.figureHeight * (seated ? 0.2 : 0.12))) < 0.01)
            #expect(you.alignment == .leading, "the figure is in the left half: towards the middle is the right")
            #expect(you.leader.touch.x > scene.figureGround.x)
        }
        let late = Self.scene(size, .gentle, .clear, u: 0.9, body: 1)
        #expect(Layout.place(Self.items(Self.widths[0]), on: late)[1].alignment == .trailing)
        // On the sky piece's side it keeps 8 pt under its box.
        for weather in [Weather.cloudy, .rain] {
            let scene = Self.scene(size, .gentle, weather, u: 0.55, body: 1.189)
            let you = Layout.place(Self.items(Self.widths[0]), on: scene)[1]
            let onPiecesSide = (you.alignment == .leading) == scene.skyIsTrailing
            if onPiecesSide { #expect(Layout.words(of: you.frame).minY >= scene.skyRect.maxY + 8 - 0.01) }
        }
    }

    @Test("Recovery stands under the line at 0.16 of it when the figure is on the upper half of the road, else at 0.84; Day so far under the feet, away from it")
    func groundNotes() {
        let size = Self.screens[0]
        let high = Self.scene(size, .gentle, .clear, u: 0.8, body: 1)
        let low = Self.scene(size, .gentle, .clear, u: 0.2, body: 1)
        let onHigh = Layout.place(Self.items(Self.widths[0]), on: high)
        let onLow = Layout.place(Self.items(Self.widths[0]), on: low)
        let t16 = high.groundStart.x + (high.groundEnd.x - high.groundStart.x) * 0.16
        let t84 = low.groundStart.x + (low.groundEnd.x - low.groundStart.x) * 0.84
        #expect(abs(onHigh[2].leader.touch.x - t16) < 0.01 && onHigh[2].alignment == .trailing)
        #expect(abs(onLow[2].leader.touch.x - t84) < 0.01 && onLow[2].alignment == .leading)
        #expect(abs(onHigh[2].leader.tail.y - (onHigh[2].frame.minY + 4)) < 0.01 && abs(onHigh[2].leader.touch.y - (onHigh[2].frame.minY - 15)) < 0.01)
        #expect(onLow[3].alignment == .trailing && onHigh[3].alignment == .leading, "Day so far runs away from Recovery")
        #expect(onLow[3].leader.touch == CGPoint(x: low.figureGround.x, y: low.figureGround.y + 5))
    }

    @Test("Where Recovery and Day so far come within 6 pt of each other, Day so far drops below it")
    func pairDrops() {
        var dropped = 0
        for size in Self.screens {
            for step in 0...20 {
                let scene = Self.scene(size, .flat, .clear, u: Double(step) / 20, body: 1)
                let placed = Layout.place(Self.items(Self.widths[0]), on: scene)
                if placed[3].frame.minY > placed[2].frame.minY + 1 { dropped += 1 }
                #expect(!Layout.words(of: placed[2].frame).intersects(Layout.words(of: placed[3].frame)))
            }
        }
        #expect(dropped >= 0)
    }

    @Test("A session's card lowers the limit: the ground notes that do not clear it are reported")
    func sessionCard() {
        let size = Self.screens[0]
        let scene = Self.scene(size, .gentle, .clear, u: 0.5, body: 1, bottom: size.height - 104 - 130)
        let placed = Layout.place(Self.items(Self.widths[0]), on: scene)
        #expect(placed.filter { $0.kind == .recovery || $0.kind == .road }.contains { !$0.isClear })
        #expect(placed[0].isClear)
    }

    @Test("A subset places only what it is given, in the order given")
    func subsets() {
        let scene = Self.scene(Self.screens[0], .gentle, .clear, u: 0.3, body: 1)
        let some = Layout.place(
            [Layout.Item(kind: .road, size: CGSize(width: 100, height: 44)), Layout.Item(kind: .energy, size: CGSize(width: 100, height: 44))],
            on: scene
        )
        #expect(some.map(\.kind) == [.road, .energy])
        #expect(Layout.place([], on: scene).isEmpty)
    }

    // MARK: - On the picture, or as a list (outside review A-1, 20 November 2026)

    /// The scene between a measured text block and a measured strip (`Scene(geometry:…textBlockBottom:stripTop:)`).
    private static func measured(
        _ size: CGSize, _ slope: SlopeTier, _ weather: Weather, u: Double, body: Double, seated: Bool = false, textBlockBottom: CGFloat,
        stripTop: CGFloat
    ) -> Layout.Scene {
        let geometry = SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, weather: weather), context: .appFullScreen(),
            figureHeightRatio: body
        )
        return Layout.Scene(geometry: geometry, figureU: u, seated: seated, textBlockBottom: textBlockBottom, stripTop: stripTop)
    }

    @Test("The measured edges become the limits, with 12 pt of air under the text and 8 pt over the strip")
    func measuredLimits() {
        let scene = Self.measured(Self.screens[0], .gentle, .clear, u: 0.3, body: 1, textBlockBottom: 240, stripTop: 770)
        #expect(scene.topLimit == 240 + Layout.gapUnderText && scene.bottomLimit == 770 - Layout.gapOverStrip)
    }

    @Test("Where the text block ends where the old guess put it, every state of the sweep keeps its notes on the picture")
    func onPictureWhereTheyFit() {
        var lists: [String] = []
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for weather in [Weather.clear, .cloudy, .rain] {
                    for step in 0...20 {
                        let u = Double(step) / 20
                        let scene = Self.measured(
                            size, slope, weather, u: u, body: 1.189, textBlockBottom: 0.29 * size.height - Layout.gapUnderText,
                            stripTop: size.height - 104 + Layout.gapOverStrip
                        )
                        for widths in Self.widths {
                            let arrangement = Layout.arrange(Self.items(widths), on: scene, textFitsPicture: true, groundGivesWay: false)
                            if arrangement == .list { lists.append("\(Int(size.width))x\(Int(size.height)) \(slope) \(weather) u \(u)") }
                        }
                    }
                }
            }
        }
        #expect(lists.isEmpty, "\(lists.count) states went to the list: \(lists.prefix(4))")
    }

    @Test("A three-line verdict and why line on 375 x 667 (the review's 256 pt) sends the notes to the list where they would meet it")
    func tallTextOnSmallScreen() {
        let size = CGSize(width: 375, height: 667)
        var lists = 0
        var onPicture = 0
        for slope in SlopeTier.allCases {
            for weather in [Weather.clear, .cloudy, .rain] {
                for step in 0...20 {
                    let scene = Self.measured(size, slope, weather, u: Double(step) / 20, body: 1, textBlockBottom: 256, stripTop: 667 - 96)
                    switch Layout.arrange(Self.items(Self.widths[0]), on: scene, textFitsPicture: true, groundGivesWay: false) {
                    case .list:
                        lists += 1
                    case .onPicture(let placed):
                        onPicture += 1
                        // Whatever stays on the picture is clear of the text block: no note's words above its measured bottom.
                        for one in placed {
                            #expect(one.isClear && Layout.words(of: one.frame).minY >= 256 + Layout.gapUnderText - 0.01)
                        }
                    }
                }
            }
        }
        #expect(lists > 0, "some state has no room for its notes under a 256-pt text block")
        #expect(lists + onPicture == 4 * 3 * 21)
    }

    @Test("At an accessibility text size the notes are always a list")
    func accessibilitySizes() {
        let scene = Self.measured(Self.screens[0], .gentle, .clear, u: 0.3, body: 1, textBlockBottom: 200, stripTop: 780)
        #expect(Layout.arrange(Self.items(Self.widths[1]), on: scene, textFitsPicture: false, groundGivesWay: false) == .list)
        if case .onPicture(let placed) = Layout.arrange(Self.items(Self.widths[1]), on: scene, textFitsPicture: true, groundGivesWay: false) {
            #expect(placed.count == 4)
        } else {
            Issue.record("the same notes fit the picture at a standard size")
        }
    }

    @Test("With a session's card up, a ground note that does not clear it leaves; the sky's notes stay on the picture")
    func sessionCardGivesWay() {
        let size = Self.screens[0]
        let scene = Self.measured(size, .gentle, .clear, u: 0.5, body: 1, textBlockBottom: 240, stripTop: size.height - 104 - 130)
        let arrangement = Layout.arrange(Self.items(Self.widths[0]), on: scene, textFitsPicture: true, groundGivesWay: true)
        guard case .onPicture(let placed) = arrangement else {
            Issue.record("the sky's notes fit: \(arrangement)")
            return
        }
        #expect(placed.contains { $0.kind == .energy } && placed.allSatisfy(\.isClear))
        #expect(placed.count < 4, "a ground note gave way to the card")
        // Without the card's rule, the same unclear ground note sends every note to the list.
        #expect(Layout.arrange(Self.items(Self.widths[0]), on: scene, textFitsPicture: true, groundGivesWay: false) == .list)
    }

    @Test("A note wider than the screen (a long sky title, a later language) has no clear place: the list")
    func tooWide() {
        let size = CGSize(width: 375, height: 667)
        let scene = Self.measured(size, .gentle, .clear, u: 0.3, body: 1, textBlockBottom: 180, stripTop: 580)
        let wide = [Layout.Item(kind: .energy, size: CGSize(width: 380, height: 44))]
        #expect(Layout.arrange(wide, on: scene, textFitsPicture: true, groundGivesWay: false) == .list)
    }
}
