import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The Notebook's handle on the scene Home (`SceneNotebookHandle`, 21 November 2026) and the line under it that says what can be tapped
/// (it went with D-UI-25 and came back with other words later on 25 December 2026, D-UI-29): the band each needs, the centring in the
/// band, the band's top from the ground line and the figure's feet, degenerate input, and both on the real composition of every screen,
/// at every text size, the line on the grass beside the road.
@Suite("Notebook handle")
struct SceneNotebookHandleTests {

    typealias Handle = SceneNotebookHandle

    /// "Tap the road, the sky or the person" at the default text size: 14 pt under the grabber, and the lead's 16.5 pt where it stands
    /// alone (`SceneHomeOverlay`; measured with the app's own font file, `SceneTouchTests.captionWidth`).
    static let caption = CGSize(width: 185.9, height: 16.8)
    static let captionAlone = CGSize(width: 219.1, height: 19.8)

    @Test("The grabber where it and 12 pt above and below fit; nothing below that")
    func threshold() {
        #expect(Handle.gripBand == 29)
        #expect(Handle.place(bandTop: 700, footTop: 729, width: 402) != nil)
        #expect(Handle.place(bandTop: 700, footTop: 728.99, width: 402) == nil)
    }

    @Test("Centred in the band with equal air above and below, and on the screen's middle")
    func centring() throws {
        let placed = try #require(Handle.place(bandTop: 702.3, footTop: 768, width: 402)?.grabber)
        #expect(placed.grip.size == Handle.gripSize)
        #expect(abs((placed.grip.minY - 702.3) - (768 - placed.grip.maxY)) < 1e-9)
        #expect(abs(placed.grip.midX - 201) < 1e-9)
        // The tap target: 44 pt tall, 18 pt wider than the grabber on each side, centred on it.
        #expect(placed.target.height == Handle.targetHeight)
        #expect(abs(placed.target.width - (Handle.gripSize.width + 2 * Handle.targetPadding)) < 1e-9)
        #expect(abs(placed.target.midY - placed.grip.midY) < 1e-9 && abs(placed.target.midX - 201) < 1e-9)
        // In a band lower than 44 pt the target keeps to the band.
        let low = try #require(Handle.place(bandTop: 700, footTop: 740, width: 375)?.grabber)
        #expect(low.target.height == 40 && low.target.minY == 700)
    }

    @Test("The grabber and its line are centred together, 7 pt apart, and the grabber's target ends where the words begin")
    func withTheLine() throws {
        let placed = try #require(Handle.place(bandTop: 700, footTop: 812, width: 402, caption: Self.caption))
        let line = try #require(placed.caption)
        let grabber = try #require(placed.grabber)
        #expect(line.size == Self.caption && abs(line.midX - 201) < 1e-9)
        #expect(abs(line.minY - grabber.grip.maxY - Handle.gripToCaption) < 1e-9)
        #expect(abs((grabber.grip.minY - 700) - (812 - line.maxY)) < 1e-9)
        #expect(grabber.target.height == Handle.targetHeight && abs(grabber.target.maxY - line.minY) < 1e-9)
        #expect(grabber.target.contains(grabber.grip))
    }

    @Test("The line goes first: where the band has no room for both, or the screen for its width, the grabber stands alone in the middle")
    func theLineGoesFirst() throws {
        let band: CGFloat = Handle.gripSize.height + Handle.gripToCaption + Self.caption.height + 2 * Handle.air
        #expect(Handle.place(bandTop: 700, footTop: 700.01 + band, width: 402, caption: Self.caption)?.caption != nil)
        let low = try #require(Handle.place(bandTop: 700, footTop: 699.99 + band, width: 402, caption: Self.caption))
        #expect(low == Handle.place(bandTop: 700, footTop: 699.99 + band, width: 402) && low.caption == nil && low.grabber != nil)
        let screen: CGFloat = Self.caption.width + 2 * Handle.sideMargin
        #expect(Handle.place(bandTop: 700, footTop: 812, width: screen, caption: Self.caption)?.caption != nil)
        let narrow = try #require(Handle.place(bandTop: 700, footTop: 812, width: screen - 0.01, caption: Self.caption))
        #expect(narrow.caption == nil && narrow.grabber != nil)
    }

    @Test("On a page that pulls nothing up the line stands alone, in the middle of the band, or nothing does")
    func theLineAlone() throws {
        let placed = try #require(Handle.place(bandTop: 700, footTop: 812, width: 402, hasGrabber: false, caption: Self.captionAlone))
        let line = try #require(placed.caption)
        #expect(placed.grabber == nil)
        #expect(line.size == Self.captionAlone && abs(line.midX - 201) < 1e-9 && abs(line.midY - 756) < 1e-9)
        let band: CGFloat = Self.captionAlone.height + 2 * Handle.air
        #expect(Handle.place(bandTop: 700, footTop: 700.01 + band, width: 402, hasGrabber: false, caption: Self.captionAlone) != nil)
        #expect(Handle.place(bandTop: 700, footTop: 699.99 + band, width: 402, hasGrabber: false, caption: Self.captionAlone) == nil)
        #expect(Handle.place(bandTop: 700, footTop: 812, width: 402, hasGrabber: false) == nil)
    }

    @Test("The target never runs wider than the screen")
    func targetWidth() throws {
        let placed = try #require(Handle.place(bandTop: 0, footTop: 100, width: 60)?.grabber)
        #expect(placed.target.width == 60 && placed.target.minX == 0)
    }

    @Test("Degenerate input places nothing")
    func degenerate() {
        for caption in [nil, Self.caption] {
            #expect(Handle.place(bandTop: 700, footTop: 600, width: 402, caption: caption) == nil)
            #expect(Handle.place(bandTop: .nan, footTop: 768, width: 402, caption: caption) == nil)
            #expect(Handle.place(bandTop: 700, footTop: .infinity, width: 402, caption: caption) == nil)
            #expect(Handle.place(bandTop: 700, footTop: 768, width: 0, caption: caption) == nil)
            #expect(Handle.place(bandTop: 700, footTop: 768, width: -.infinity, caption: caption) == nil)
        }
        // A line without a size leaves the grabber as it stands without one.
        let blank = CGSize(width: CGFloat.nan, height: .nan)
        #expect(Handle.place(bandTop: 700, footTop: 812, width: 402, caption: blank) == Handle.place(bandTop: 700, footTop: 812, width: 402))
    }

    /// The child, the grown-up and the older man (`FigureBodyFit.measured`).
    static let bodies: [Double] = [1, 1.189, 0.992]

    /// The body a height ratio stands for (`FigureReach.measured`'s key): the grown-up, the older man, else the child.
    static func bodyID(_ ratio: Double) -> String? {
        ratio > 1.1 ? "middle" : ratio < 0.999 ? "old" : nil
    }

    private static func parameters(slope: SlopeTier, position: Double, posture: Posture) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    /// The full-screen geometry of a body (its height and its measured reach, upright or seated) at u.
    private static func geometry(
        _ size: CGSize, _ slope: SlopeTier, u: Double, inset: CGFloat, body: Double = 1, seated: Bool = false
    ) -> SceneGeometry {
        let posture: Posture = seated ? .resting : .standing
        return SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, posture: posture),
            context: .appFullScreen(screenBottomInset: inset), figureHeightRatio: body,
            figureReach: FigureReach.of(bodyID: bodyID(body), posture: posture, slope: slope)
        )
    }

    @Test("The band's top: the road's low end, or the figure's lowest reach where that is lower on the screen")
    func bandTop() {
        let size = CGSize(width: 402, height: 874)
        // Up the road the feet stand over its low end: the band starts at that end's height.
        let high = Self.geometry(size, .care, u: 1, inset: 34)
        let low: CGFloat = max(high.groundStart.y, high.groundEnd.y)
        #expect(high.figureBounds.maxY < low)
        #expect(abs(Handle.bandTop(geometry: high) - low) < 1e-9)
        // Everywhere the lower of the two, so the handle never stands over the figure; and somewhere the feet reach under the
        // road's low end (the back foot near the road's start on a slope), where the band starts under them.
        var feetLower = 0
        for slope in SlopeTier.allCases {
            for step in 0...20 {
                for body in Self.bodies {
                    let geometry = Self.geometry(size, slope, u: Double(step) / 20, inset: 34, body: body)
                    let road: CGFloat = max(geometry.groundStart.y, geometry.groundEnd.y)
                    let feet: CGFloat = geometry.figureBounds.maxY
                    #expect(Handle.bandTop(geometry: geometry) == max(road, feet), "\(slope) u \(step) body \(body)")
                    if feet > road { feetLower += 1 }
                }
            }
        }
        #expect(feetLower > 0)
    }

    /// The screens and their bottom insets, from the smallest (375 x 667 with Display Zoom) to the largest; the foot's top as the
    /// composition takes it.
    static let screens: [(CGSize, CGFloat)] = [
        (CGSize(width: 320, height: 568), 0), (CGSize(width: 375, height: 667), 0), (CGSize(width: 390, height: 844), 34),
        (CGSize(width: 402, height: 874), 34), (CGSize(width: 430, height: 932), 34), (CGSize(width: 440, height: 956), 34),
    ]

    private struct Standing {
        let name: String
        let size: CGSize
        /// The foot card's top with its two buttons alone.
        let foot: CGFloat
        let geometry: SceneGeometry
    }

    /// Every screen, slope, place on the road, body and posture group.
    private static func everyStanding() -> [Standing] {
        var all: [Standing] = []
        for (size, inset) in screens {
            let foot = CGFloat(SceneLayoutMetrics.FullScreen.footTop(height: Double(size.height), bottomInset: Double(inset)))
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    for body in bodies {
                        for seated in [false, true] {
                            let u = Double(step) / 20
                            all.append(Standing(
                                name: "\(size) \(slope) u = \(u) body \(body) seated \(seated)", size: size, foot: foot,
                                geometry: geometry(size, slope, u: u, inset: inset, body: body, seated: seated)
                            ))
                        }
                    }
                }
            }
        }
        return all
    }

    /// Since 1 December 2026 the scene Home has no notes (D-UI-23): the band runs from the road's low end, or the figure's lowest
    /// reach, to the foot's top, which the composition keeps 112 pt under the road's low end
    /// (`SceneLayoutMetrics.FullScreen.groundRoom`). A focus session's row stands in that room while it runs
    /// (`SceneTouchMapTests.sessionRow`), as Home's row of cells did for one day in December 2026. The ground line runs on past the road,
    /// lower toward one edge of the screen (D-UI-26): over the handle, in the middle, it stays above it.
    @Test("On the real composition the grabber stands between the road and the foot card on every screen, tier, place, body and posture group, over a session's row too")
    func onTheComposition() {
        var leastAir = CGFloat.infinity
        var where_ = ""
        var missing: [String] = []
        for each in Self.everyStanding() {
            let top = Handle.bandTop(geometry: each.geometry)
            for row in [0, SceneTouchMapTests.sessionRow] {
                guard let placed = Handle.place(bandTop: top, footTop: each.foot - row, width: each.size.width)?.grabber else {
                    missing.append("\(each.name), row \(row): band \(each.foot - row - top)")
                    continue
                }
                #expect(placed.target.minY >= each.geometry.figureBounds.maxY, "\(each.name): the handle over the feet")
                let line: CGFloat = max(each.geometry.groundY(at: placed.target.minX), each.geometry.groundY(at: placed.target.maxX))
                #expect(placed.target.minY > line, "\(each.name): the line at \(line) runs through the handle")
                let air: CGFloat = placed.grip.minY - top
                if air < leastAir {
                    leastAir = air
                    where_ = each.name
                }
            }
        }
        #expect(missing.isEmpty, "\(missing.count) states have no room for the grabber: \(missing.prefix(4))")
        #expect(leastAir >= Handle.gripAir, "least air \(leastAir) at \(where_)")
    }

    /// How large the words are beside the default text size, from the smallest setting to the largest (the platform's sizes of
    /// footnote, 12 to 44 pt from 13; callout grows by less).
    static let textScales: [CGFloat] = [12.0 / 13, 1, 15.0 / 13, 17.0 / 13, 19.0 / 13, 23.0 / 13, 27.0 / 13, 33.0 / 13, 38.0 / 13, 44.0 / 13]

    @Test("At the default text size the line stands on every screen, tier, place, body and posture group, under the grabber and alone")
    func theLineStandsAtTheDefaultSize() {
        for each in Self.everyStanding() {
            #expect(Handle.place(geometry: each.geometry, footTop: each.foot, caption: Self.caption)?.caption != nil, "\(each.name)")
            let alone = Handle.place(geometry: each.geometry, footTop: each.foot, hasGrabber: false, caption: Self.captionAlone)
            #expect(alone?.caption != nil, "\(each.name): alone")
        }
    }

    @Test("Where the road would run into the words, the grabber stands as if they had not been asked for")
    func theRoadComesFirst() throws {
        // The steepest hill's line comes down to one end of a line of words twice as large; the band itself has the room.
        let size = CGSize(width: 402, height: 874)
        let steep = Self.geometry(size, .recover, u: 0.5, inset: 34)
        let foot = CGFloat(SceneLayoutMetrics.FullScreen.footTop(height: 874, bottomInset: 34))
        let words = CGSize(width: Self.caption.width * 1.9, height: Self.caption.height * 1.9)
        #expect(Handle.place(bandTop: Handle.bandTop(geometry: steep), footTop: foot, width: 402, caption: words)?.caption != nil)
        let placed = try #require(Handle.place(geometry: steep, footTop: foot, caption: words))
        #expect(placed.caption == nil && placed == Handle.place(geometry: steep, footTop: foot))
        #expect(Handle.place(geometry: steep, footTop: foot, hasGrabber: false, caption: words) == nil)
    }

    @Test("The line never lies on the person, on the road or nearer the foot card than its air, at any text size and however far the card has grown with it")
    func theLineOnTheComposition() {
        for each in Self.everyStanding() {
            let road: CGFloat = Handle.roadDepth * Self.childHeight(each.size)
            // The buttons grow with the text, on one line and then one under the other: up to 330 pt more at the largest size.
            for grown in stride(from: CGFloat(0), through: 330, by: 22) {
                for scale in Self.textScales {
                    for (hasGrabber, size) in [(true, Self.caption), (false, Self.captionAlone)] {
                        let words = CGSize(width: size.width * scale, height: size.height * scale)
                        let foot: CGFloat = each.foot - grown
                        let placed = Handle.place(geometry: each.geometry, footTop: foot, hasGrabber: hasGrabber, caption: words)
                        guard let line = placed?.caption else { continue }
                        let state = "\(each.name), \(scale) times the size, the card \(grown) higher, grabber \(hasGrabber)"
                        #expect(!each.geometry.figureZones.contains { $0.intersects(line) }, "\(state): over him")
                        #expect(!line.intersects(each.geometry.figureRect), "\(state): over him")
                        let ground: CGFloat = max(each.geometry.groundY(at: line.minX), each.geometry.groundY(at: line.maxX))
                        #expect(line.minY >= ground + road, "\(state): the words at \(line.minY) on the road from \(ground)")
                        #expect(foot - line.maxY >= Handle.air - 1e-9, "\(state): \(foot - line.maxY) over the card")
                        #expect(line.minX >= Handle.sideMargin - 1e-9 && line.maxX <= each.size.width - Handle.sideMargin + 1e-9, "\(state)")
                        if let grabber = placed?.grabber {
                            #expect(grabber.grip.maxY <= line.minY && grabber.target.minY >= each.geometry.figureBounds.maxY, "\(state)")
                        }
                    }
                }
            }
        }
    }

    /// The child as the full-screen picture draws him.
    private static func childHeight(_ size: CGSize) -> CGFloat {
        geometry(size, .steady, u: 0.5, inset: size.height > 700 ? 34 : 0).figureRect.height
    }
}
