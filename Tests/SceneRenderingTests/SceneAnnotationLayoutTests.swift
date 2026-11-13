import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The scene Home's annotations (`SceneAnnotationLayout`) on the picture's real parts (`SceneGeometry`, the full-screen composition):
/// every screen from 375 x 667 to 440 x 956 pt, the four slope tiers, the three bodies' heights, every twentieth of the road and
/// the three skies, with the annotations at their sizes at the default text size and at larger ones.
@Suite("Scene annotation layout")
struct SceneAnnotationLayoutTests {

    typealias Layout = SceneAnnotationLayout

    static let screens: [CGSize] = [
        CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
        CGSize(width: 430, height: 932), CGSize(width: 440, height: 956),
    ]
    /// The children, the grown-up and the older man (`FigureBodyFit.measured`).
    static let bodies: [Double] = [1, 1.189, 0.992]

    private static func parameters(slope: SlopeTier, position: Double, weather: Weather) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    /// The scene of the picture the full-screen composition draws, with the verdict's block above 0.29 of the height and the actions
    /// strip (62 pt tall, 30 pt from the bottom, 12 pt of air) below.
    private static func scene(
        _ size: CGSize, _ slope: SlopeTier, _ weather: Weather, u: Double, body: Double
    ) -> Layout.Scene {
        let geometry = SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, weather: weather), context: .appFullScreen(),
            figureHeightRatio: body
        )
        return Layout.Scene(geometry: geometry, topLimit: 0.29 * size.height, bottomLimit: size.height - 104)
    }

    /// The annotations at the default text size, `scale` times larger: a name line, a value line, a note line.
    private static func items(scale: CGFloat = 1) -> [Layout.Item] {
        func item(_ kind: Layout.Kind, width: Double, lines: Int, narrow: Double) -> Layout.Item {
            let line: CGFloat = 21 * scale
            let name: CGFloat = 15 * scale
            let note: CGFloat = 18 * scale
            let pad: CGFloat = 8
            let w: CGFloat = CGFloat(width) * scale
            return Layout.Item(
                kind: kind,
                size: CGSize(width: w, height: name + line + (lines > 2 ? note : 0) + pad),
                compactSize: CGSize(width: w, height: name + line + pad),
                narrowSize: CGSize(width: CGFloat(narrow) * scale, height: name + 2 * line + pad)
            )
        }
        return [
            item(.energy, width: 150, lines: 3, narrow: 100), item(.you, width: 142, lines: 2, narrow: 96),
            item(.recovery, width: 128, lines: 3, narrow: 90), item(.road, width: 128, lines: 3, narrow: 90),
        ]
    }

    /// No two annotations meet, none meets the figure's head and shoulders (the figure for the others) or the sky's piece, all
    /// inside the margins.
    private static func problems(_ placed: [Layout.Placed], _ scene: Layout.Scene) -> [String] {
        var found: [String] = []
        for one in placed {
            if !one.isClear { found.append("\(one.kind) not clear at \(one.frame)") }
            let figure = one.kind == .you ? scene.figureHeadRect : scene.figureRect
            if one.frame.intersects(figure) { found.append("\(one.kind) over the figure") }
            if one.frame.intersects(scene.skyRect) { found.append("\(one.kind) over the sky's piece") }
            if one.frame.minX < Layout.margin - 0.01 || one.frame.maxX > scene.size.width - Layout.margin + 0.01 {
                found.append("\(one.kind) outside the margins")
            }
        }
        for (index, one) in placed.enumerated() {
            for other in placed[(index + 1)...] where one.frame.intersects(other.frame) { found.append("\(one.kind) over \(other.kind)") }
        }
        return found
    }

    @Test("Every annotation is clear at every twentieth of the road: every screen, tier, body and sky, at the default text size")
    func clearEverywhere() {
        var worst: [String] = []
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for weather in [Weather.clear, .cloudy, .rain] {
                        for step in 0...20 {
                            let u = Double(step) / 20
                            let scene = Self.scene(size, slope, weather, u: u, body: body)
                            let found = Self.problems(Layout.place(Self.items(), on: scene), scene)
                            if !found.isEmpty { worst.append("\(size) \(slope) body \(body) \(weather) u \(u): \(found)") }
                        }
                    }
                }
            }
        }
        // The one place with no room: the smallest screen, the steepest road, the grown-up at the top of it under a rain cloud
        // (the picture is full there); the annotation keeps its preferred place and `isClear` says so.
        let unplaceable = worst.filter { !$0.contains("375.0, height: 667.0) steep body 1.189") }
        #expect(unplaceable.isEmpty, "\(unplaceable.count) places with a problem; the first: \(unplaceable.prefix(3))")
        #expect(worst.count <= 3, "\(worst.count) places with a problem on the smallest screen")
    }

    @Test("At larger text (1.3 and 1.6 times) nothing that is placed clear meets another, and the notes go first")
    func largerText() {
        for scale in [1.3, 1.6] as [CGFloat] {
            var meets = 0, dropped = 0, clear = 0, total = 0
            for size in Self.screens {
                for slope in SlopeTier.allCases {
                    for step in 0...20 {
                        let scene = Self.scene(size, slope, .cloudy, u: Double(step) / 20, body: 1.189)
                        let placed = Layout.place(Self.items(scale: scale), on: scene)
                        for (index, one) in placed.enumerated() {
                            total += 1
                            if one.isClear { clear += 1 }
                            if !one.showsNote { dropped += 1 }
                            for other in placed[(index + 1)...] where one.isClear && other.isClear && one.frame.intersects(other.frame) {
                                meets += 1
                            }
                        }
                    }
                }
            }
            #expect(meets == 0, "scale \(scale): \(meets) annotations meet")
            #expect(dropped > 0, "scale \(scale): no note was dropped")
            #expect(Double(clear) / Double(total) > 0.75, "scale \(scale): only \(clear) of \(total) are clear")
        }
    }

    @Test("Energy sits beside the sky's piece on its inner side, level with it; You beside the figure's head on the side with room")
    func sides() {
        let size = Self.screens[0]
        let early = Self.scene(size, .gentle, .clear, u: 0.1, body: 1)
        let first = Layout.place(Self.items(), on: early)
        #expect(early.skyIsTrailing)
        #expect(first[0].alignment == .trailing && first[0].frame.maxX <= early.skyRect.minX - Layout.gap + 0.01)
        #expect(abs(first[0].frame.midY - early.skyCenter.y) < 0.01)
        #expect(first[1].alignment == .leading && first[1].frame.minX >= early.figureHeadRect.maxX)
        #expect(first[1].frame.minY >= early.figureRect.minY)

        let late = Self.scene(size, .gentle, .clear, u: 0.9, body: 1)
        let after = Layout.place(Self.items(), on: late)
        #expect(!late.skyIsTrailing)
        #expect(after[0].alignment == .leading && after[0].frame.minX >= late.skyRect.maxX + Layout.gap - 0.01)
        #expect(after[1].alignment == .trailing && after[1].frame.maxX <= late.figureHeadRect.minX)
    }

    @Test("Recovery is under the low end at the left edge, Day so far right-aligned at the right edge, on one level")
    func groundPair() {
        let size = Self.screens[0]
        let scene = Self.scene(size, .gentle, .clear, u: 0.5, body: 1)
        let placed = Layout.place(Self.items(), on: scene)
        let recovery = placed[2], road = placed[3]
        #expect(recovery.alignment == .leading && recovery.frame.minX == Layout.margin)
        #expect(road.alignment == .trailing && abs(road.frame.maxX - (size.width - Layout.margin)) < 0.01)
        #expect(recovery.frame.minY == road.frame.minY)
        let level = scene.groundStart.y + Layout.groundOffset
        #expect(abs(recovery.frame.minY - level) < 0.01 || abs(recovery.frame.minY - (level + Layout.stepDown)) < 0.01)
    }

    @Test("A figure over the ground pair's ends: the pair steps down below its feet where the screen has room, else stays level")
    func figureAtTheEnds() {
        let tall = Self.scene(Self.screens[4], .gentle, .clear, u: 1, body: 1)
        let stepped = Layout.place(Self.items(), on: tall)
        #expect(stepped[3].frame.minY >= tall.groundStart.y + Layout.stepDown - 0.01)
        let short = Self.scene(Self.screens[1], .gentle, .clear, u: 1, body: 1.189)
        let level = Layout.place(Self.items(), on: short)
        #expect(level[3].isClear && level[3].frame.minY < short.groundStart.y + Layout.stepDown)
    }

    @Test("\"You, today\" keeps clear of a cloud or rain (taller than the sun) beside the grown-up, on both sides of the picture")
    func youClearOfTallSky() {
        for size in Self.screens {
            for weather in [Weather.cloudy, .rain] {
                for u in [0.0, 0.1, 0.25, 0.4, 0.5, 0.55, 0.6, 0.75, 0.9, 1.0] {
                    for slope in SlopeTier.allCases where !(size.height < 700 && slope == .steep && weather == .rain) {
                        let scene = Self.scene(size, slope, weather, u: u, body: 1.189)
                        let you = Layout.place(Self.items(), on: scene)[1]
                        #expect(you.isClear && !you.frame.intersects(scene.skyRect), "\(size) \(weather) \(slope) u \(u)")
                    }
                }
            }
        }
    }

    @Test("The ground pair stacks when it cannot share a line")
    func stacks() {
        let scene = Self.scene(Self.screens[0], .gentle, .clear, u: 0.5, body: 1)
        let wide: [Layout.Item] = [
            Layout.Item(kind: .recovery, size: CGSize(width: 260, height: 50)), Layout.Item(kind: .road, size: CGSize(width: 260, height: 50)),
        ]
        let placed = Layout.place(wide, on: scene)
        #expect(placed.count == 2 && placed[1].frame.minY >= placed[0].frame.maxY)
        #expect(placed.allSatisfy { $0.isClear })
    }

    @Test("A note line that does not fit is dropped before an annotation moves; a value that still does not fit wraps")
    func noteAndWrap() {
        let scene = Self.scene(Self.screens[0], .gentle, .clear, u: 0.1, body: 1)
        let energy = Layout.Item(kind: .energy, size: CGSize(width: 150, height: 200), compactSize: CGSize(width: 150, height: 40))
        let placed = Layout.place([energy], on: scene)
        #expect(placed.count == 1 && placed[0].isClear && !placed[0].showsNote && !placed[0].isNarrow)
        // So wide that the inner side of the sky's piece has no room: the value wraps.
        let wide = Layout.Item(kind: .energy, size: CGSize(width: 300, height: 60), compactSize: CGSize(width: 300, height: 45), narrowSize: CGSize(width: 150, height: 66))
        let wrapped = Layout.place([wide], on: scene)
        #expect(wrapped[0].isClear && wrapped[0].isNarrow)
    }

    @Test("A subset places only what it is given, in the order given; an annotation with no room is reported, not hidden")
    func subsets() {
        let scene = Self.scene(Self.screens[0], .gentle, .clear, u: 0.3, body: 1)
        let some = Layout.place(
            [Layout.Item(kind: .road, size: CGSize(width: 100, height: 40)), Layout.Item(kind: .energy, size: CGSize(width: 100, height: 40))],
            on: scene
        )
        #expect(some.map(\.kind) == [.road, .energy])
        #expect(Layout.place([], on: scene).isEmpty)
        let nowhere = Layout.place([Layout.Item(kind: .you, size: CGSize(width: 900, height: 40))], on: scene)
        #expect(nowhere.count == 1 && !nowhere[0].isClear)
    }
}
