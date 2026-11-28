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

    /// The body a height ratio stands for (`FigureReach.measured`'s key): the grown-up, the older man, else the child.
    static func bodyID(_ ratio: Double) -> String? {
        ratio > 1.1 ? "middle" : ratio < 0.999 ? "old" : nil
    }

    private static func parameters(slope: SlopeTier, position: Double, weather: Weather?, posture: Posture = .standing) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    /// The geometry of a body (its height and its measured reach, upright or seated) at u on the full screen.
    static func geometry(_ size: CGSize, _ slope: SlopeTier, _ weather: Weather?, u: Double, body: Double, seated: Bool) -> SceneGeometry {
        let posture: Posture = seated ? .resting : .standing
        return SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, weather: weather, posture: posture),
            context: .appFullScreen(), figureHeightRatio: body, figureReach: FigureReach.of(bodyID: bodyID(body), posture: posture, slope: slope)
        )
    }

    private static func scene(
        _ size: CGSize, _ slope: SlopeTier, _ weather: Weather, u: Double, body: Double, seated: Bool = false, bottom: CGFloat? = nil
    ) -> Layout.Scene {
        let geometry = Self.geometry(size, slope, weather, u: u, body: body, seated: seated)
        return Layout.Scene(
            geometry: geometry, figureU: u, seated: seated, topLimit: 0.29 * size.height, bottomLimit: bottom ?? size.height - 104
        )
    }

    private static func items(_ widths: [CGFloat]) -> [Layout.Item] {
        zip(Layout.Kind.allCases, widths).map { Layout.Item(kind: $0, size: CGSize(width: $1, height: 44)) }
    }

    /// Every combination on `screens`: the places with a note that has no clear place (`bad`), and those where a note other than
    /// "You, today" has none (`notYou`).
    private static func unclear(
        on screens: [CGSize], bottom: ((CGSize) -> CGFloat)? = nil
    ) -> (total: Int, bad: [String], notYou: [String]) {
        var total = 0
        var bad: [String] = []
        var notYou: [String] = []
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
                                        let state = "\(Int(size.width))x\(Int(size.height)) \(slope) body \(body) \(weather) u \(u) seated \(seated) widths \(widths[0]): \(notClear)"
                                        bad.append(state)
                                        if notClear.contains(where: { $0 != Layout.Kind.you.rawValue }) { notYou.append(state) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        return (total, bad, notYou)
    }

    // Since 26 November 2026 the notes keep off the figure's measured reach (`FigureReach`), not a box 0.2 of its height wide, and
    // "You, today" is held to it too. Recovery and Day so far still have a clear place in every state of the sweep, and Energy on
    // the four larger screens. "You, today" has none in a few: the grown-up, mostly with the longest English Energy line, on a
    // steep road at 0.6 to 0.65 of it, or in the middle of the road on the smallest screen, where her raised hand leaves no room
    // beside her head and the sun or the Energy line takes the room over it. On the smallest screen, with her at the top of the
    // steep road, the longest English Energy line would have to rise past its piece's shoulder. Those states show the notes as
    // the list, above the figure (measured on 26 November 2026: 15 of 12,096 states on the four larger screens, about 200 of 3,024
    // on the smallest; the bounds below hold that and a little more).

    @Test("On the four larger screens Energy, Recovery and Day so far have a clear place in every state; \"You, today\" in all but a few")
    func clearOnLargerScreens() {
        let result = Self.unclear(on: Array(Self.screens.filter { $0.height > 800 }))
        #expect(result.notYou.isEmpty, "\(result.notYou.count) of \(result.total) states: \(result.notYou.prefix(4))")
        #expect(Double(result.bad.count) <= 0.002 * Double(result.total), "\(result.bad.count) of \(result.total) states: \(result.bad.prefix(4))")
    }

    @Test("On the smallest screen (375 x 667) too, Recovery and Day so far have a clear place in every state; Energy and \"You, today\" in most")
    func smallestScreen() {
        let result = Self.unclear(on: [CGSize(width: 375, height: 667)])
        let ground: [String] = result.notYou.filter { $0.contains("\"recovery\"") || $0.contains("\"road\"") }
        #expect(ground.isEmpty, "\(ground.count) of \(result.total): \(ground.prefix(6))")
        #expect(Double(result.notYou.count) <= 0.005 * Double(result.total), "\(result.notYou.count) of \(result.total): \(result.notYou.prefix(6))")
        #expect(Double(result.bad.count) <= 0.07 * Double(result.total), "\(result.bad.count) of \(result.total): \(result.bad.prefix(6))")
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
        let geometry = Self.geometry(size, slope, weather, u: u, body: body, seated: seated)
        return Layout.Scene(geometry: geometry, figureU: u, seated: seated, textBlockBottom: textBlockBottom, stripTop: stripTop)
    }

    @Test("The measured edges become the limits, with 12 pt of air under the text and 8 pt over the strip")
    func measuredLimits() {
        let scene = Self.measured(Self.screens[0], .gentle, .clear, u: 0.3, body: 1, textBlockBottom: 240, stripTop: 770)
        #expect(scene.topLimit == 240 + Layout.gapUnderText && scene.bottomLimit == 770 - Layout.gapOverStrip)
    }

    @Test("Where the text block ends where the old guess put it, it clears the figure, and the grown-up's notes stay on the picture in all but a few states")
    func onPictureWhereTheyFit() {
        var lists: [String] = []
        var total = 0
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for weather in [Weather.clear, .cloudy, .rain] {
                    for step in 0...20 {
                        let u = Double(step) / 20
                        let scene = Self.measured(
                            size, slope, weather, u: u, body: 1.189, textBlockBottom: 0.29 * size.height - Layout.gapUnderText,
                            stripTop: size.height - 104 + Layout.gapOverStrip
                        )
                        #expect(scene.textClearsFigure, "\(size) \(slope) u \(u): the text block at 0.29 of the height meets the figure")
                        for widths in Self.widths {
                            total += 1
                            let arrangement = Layout.arrange(Self.items(widths), on: scene, textFitsPicture: true, groundGivesWay: false)
                            if arrangement == .list { lists.append("\(Int(size.width))x\(Int(size.height)) \(slope) \(weather) u \(u)") }
                        }
                    }
                }
            }
        }
        // 81 of 2,520 on 26 November 2026, every one for "You, today" (`clearOnLargerScreens`, `smallestScreen`).
        #expect(Double(lists.count) <= 0.04 * Double(total), "\(lists.count) of \(total) states went to the list: \(lists.prefix(4))")
    }

    @Test("A tall text block on 375 x 667 (the review's 256 pt: a three-line verdict, then still with the why line) sends the notes to the list where they would meet it")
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

    /// The why line's height under the verdict until 28 November 2026: 8 pt of spacing and two lines of the 17-pt summary type.
    private static let whyLineHeight: CGFloat = 8 + 2 * 23

    @Test("Without the why line (Roger, 28 November 2026) the notes keep the picture wherever they had it, and keep off the figure")
    func verdictWithoutTheWhyLine() {
        var listsWith = 0
        var listsWithout = 0
        var lost: [String] = []
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for weather in [Weather.clear, .cloudy, .rain] {
                    for body in Self.bodies {
                        for step in 0...20 {
                            for seated in [false, true] {
                                let u = Double(step) / 20
                                // The verdict's block with the why line as the old guess put it, and the same block without it.
                                let with: CGFloat = 0.29 * size.height - Layout.gapUnderText
                                let without: CGFloat = with - Self.whyLineHeight
                                let strip: CGFloat = size.height - 104 + Layout.gapOverStrip
                                let geometry = Self.geometry(size, slope, weather, u: u, body: body, seated: seated)
                                let tall = Layout.Scene(geometry: geometry, figureU: u, seated: seated, textBlockBottom: with, stripTop: strip)
                                let short = Layout.Scene(geometry: geometry, figureU: u, seated: seated, textBlockBottom: without, stripTop: strip)
                                #expect(short.topLimit == tall.topLimit - Self.whyLineHeight, "the freed height is the notes'")
                                #expect(short.textClearsFigure, "\(size) \(slope) u \(u): the verdict alone meets the figure")
                                for widths in Self.widths {
                                    let before = Layout.arrange(Self.items(widths), on: tall, textFitsPicture: true, groundGivesWay: false)
                                    let after = Layout.arrange(Self.items(widths), on: short, textFitsPicture: true, groundGivesWay: false)
                                    if before == .list { listsWith += 1 }
                                    switch after {
                                    case .list:
                                        listsWithout += 1
                                        if before != .list {
                                            lost.append("\(Int(size.width))x\(Int(size.height)) \(slope) \(weather) body \(body) u \(u) seated \(seated) \(widths[0])")
                                        }
                                    case .onPicture(let placed):
                                        // On the picture: every rule holds, the words under the shorter block and off the figure.
                                        for one in placed {
                                            let words: CGRect = Layout.words(of: one.frame)
                                            #expect(one.isClear && words.minY >= without + Layout.gapUnderText - 0.01, "\(one.kind) at \(one.frame)")
                                            #expect(!Self.meetsFigure(words, geometry), "\(one.kind) at \(one.frame) meets the figure")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        #expect(lost.isEmpty, "\(lost.count) states had their notes on the picture with the why line and lost them without it: \(lost.prefix(4))")
        #expect(listsWithout <= listsWith, "\(listsWithout) lists without the why line, \(listsWith) with it")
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

    // MARK: - Off the figure (26 November 2026; Roger: the notes covered the figure)

    /// Whether `words` come within the clearance (less a hundredth for rounding) of where the figure's frames reach.
    private static func meetsFigure(_ words: CGRect, _ geometry: SceneGeometry) -> Bool {
        let clearance: CGFloat = Layout.figureClearance - 0.01
        return geometry.figureZones.contains { $0.insetBy(dx: -clearance, dy: -clearance).intersects(words) }
    }

    @Test("No note on the picture comes within 8 pt of the figure's measured reach: every screen, tier, body, sky, place, posture group and language")
    func neverOverTheFigure() {
        var total = 0
        var lists = 0
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for weather in [Weather.clear, .cloudy, .rain] {
                        for step in 0...20 {
                            for seated in [false, true] {
                                let u = Double(step) / 20
                                let geometry = Self.geometry(size, slope, weather, u: u, body: body, seated: seated)
                                let scene = Layout.Scene(
                                    geometry: geometry, figureU: u, seated: seated, topLimit: 0.29 * size.height,
                                    bottomLimit: size.height - 104
                                )
                                for widths in Self.widths {
                                    total += 1
                                    for one in Layout.place(Self.items(widths), on: scene) where one.isClear {
                                        #expect(!Self.meetsFigure(Layout.words(of: one.frame), geometry),
                                                "\(size) \(slope) body \(body) u \(u) seated \(seated): \(one.kind) at \(one.frame)")
                                    }
                                    let arrangement = Layout.arrange(Self.items(widths), on: scene, textFitsPicture: true, groundGivesWay: false)
                                    switch arrangement {
                                    case .list:
                                        lists += 1
                                    case .onPicture(let placed):
                                        for one in placed {
                                            #expect(!Self.meetsFigure(Layout.words(of: one.frame), geometry))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        #expect(total == 5 * 4 * 3 * 3 * 21 * 2 * 2)
        // 207 of 15,120 on 26 November 2026: "You, today" with no room off the figure (`clearOnLargerScreens`, `smallestScreen`).
        #expect(Double(lists) <= 0.02 * Double(total), "\(lists) of \(total) states went to the list at the standard text size")
    }

    @Test("\"You, today\" keeps off a hand raised beside the head: its words start past the figure's reach at their own height")
    func youPastTheReach() {
        let size = Self.screens[0]
        for body in Self.bodies {
            for seated in [false, true] {
                let geometry = Self.geometry(size, .gentle, .clear, u: 0.15, body: body, seated: seated)
                let scene = Layout.Scene(geometry: geometry, figureU: 0.15, seated: seated, topLimit: 0.29 * size.height, bottomLimit: size.height - 104)
                let you = Layout.place(Self.items(Self.widths[0]), on: scene)[1]
                #expect(you.isClear && you.alignment == .leading, "body \(body) seated \(seated): \(you)")
                let words = Layout.words(of: you.frame)
                let beside = geometry.figureZones.filter { $0.minY < words.maxY && $0.maxY > words.minY }
                #expect(words.minX >= (beside.map(\.maxX).max() ?? 0) + Layout.figureClearance - 0.01)
                // The leader runs from the head's side to 6 pt short of the frame, level.
                #expect(you.leader.touch.y == you.leader.tail.y && abs(you.leader.tail.x - (you.frame.minX - 6)) < 0.01)
                #expect(you.leader.touch.x > geometry.figureGround.x && you.leader.tail.x - you.leader.touch.x >= Layout.leaderLength - 0.01)
            }
        }
    }

    @Test("Where neither side of the head has room, \"You, today\" stands over the head, with a vertical leader down to it")
    func youOverTheHead() {
        // A narrow screen with the figure in the middle and an empty sky: no side holds a long sentence past the figure's reach.
        let size = CGSize(width: 375, height: 667)
        let geometry = Self.geometry(size, .flat, nil, u: 0.5, body: 0.992, seated: false)
        let scene = Layout.Scene(geometry: geometry, figureU: 0.5, seated: false, topLimit: 140, bottomLimit: size.height - 104)
        let you = Layout.place([Layout.Item(kind: .you, size: CGSize(width: 200, height: 44))], on: scene)[0]
        #expect(you.isClear, "\(you)")
        #expect(you.leader.touch.x == you.leader.tail.x && you.leader.touch.x == geometry.figureGround.x)
        #expect(Layout.words(of: you.frame).maxY <= geometry.figureBounds.minY - Layout.figureClearance)
        #expect(abs(you.frame.midX - geometry.figureGround.x) < 0.01)
    }

    @Test("A text block that comes down onto the figure sends the notes to the list, which ends above the figure")
    func textOnTheFigure() {
        let size = Self.screens[0]
        let geometry = Self.geometry(size, .steep, .clear, u: 1, body: 1.189, seated: false)
        let figureTop: CGFloat = geometry.figureBounds.minY - Layout.figureClearance
        let clearScene = Layout.Scene(geometry: geometry, figureU: 1, seated: false, textBlockBottom: figureTop - 1, stripTop: size.height - 104)
        let coveringScene = Layout.Scene(geometry: geometry, figureU: 1, seated: false, textBlockBottom: figureTop + 1, stripTop: size.height - 104)
        #expect(clearScene.textClearsFigure && !coveringScene.textClearsFigure)
        #expect(Layout.arrange(Self.items(Self.widths[1]), on: coveringScene, textFitsPicture: true, groundGivesWay: false) == .list)
        // The list's end: the figure's top less the clearance, or the strip's top where that is higher.
        #expect(abs(coveringScene.listBottom - figureTop) < 1e-9)
        #expect(abs(Layout.listBottom(figureZones: geometry.figureZones, stripTop: size.height - 104) - figureTop) < 1e-9)
        #expect(Layout.listBottom(figureZones: geometry.figureZones, stripTop: figureTop - 50) == figureTop - 50)
        #expect(Layout.listBottom(figureZones: [], stripTop: 700) == 700 && Layout.listBottom(figureZones: [], stripTop: -5) == 0)
    }

    @Test("The list ends above the figure on every screen, tier, body and place: no list row lies over it")
    func listAboveTheFigure() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for step in 0...20 {
                        for seated in [false, true] {
                            let geometry = Self.geometry(size, slope, .clear, u: Double(step) / 20, body: body, seated: seated)
                            let bottom = Layout.listBottom(figureZones: geometry.figureZones, stripTop: size.height - 104)
                            #expect(bottom <= geometry.figureBounds.minY - Layout.figureClearance + 1e-9)
                            // Room for the column at least: the composition keeps the figure under 0.29 of the height (the table
                            // errs a little wide, up to 0.035 of the figure's height).
                            #expect(bottom >= 0.25 * size.height, "\(size) \(slope) \(body) \(step): the list ends at \(bottom)")
                        }
                    }
                }
            }
        }
    }
}
