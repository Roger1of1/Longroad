import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The Notebook's handle on the scene Home (`SceneNotebookHandle`, 21 November 2026): the band it needs, the centring in the band, the
/// band's top from the ground line and the figure's feet, degenerate input, and the handle on the real composition of every screen,
/// over a foot card with its key row. The caption under the grabber and its life ended on 25 December 2026 (D-UI-25), and its tests
/// with it.
@Suite("Notebook handle")
struct SceneNotebookHandleTests {

    typealias Handle = SceneNotebookHandle

    @Test("The grabber where it and 12 pt above and below fit; nothing below that")
    func threshold() {
        #expect(Handle.gripBand == 29)
        #expect(Handle.place(bandTop: 700, footTop: 729, width: 402) != nil)
        #expect(Handle.place(bandTop: 700, footTop: 728.99, width: 402) == nil)
    }

    @Test("Centred in the band with equal air above and below, and on the screen's middle")
    func centring() throws {
        let placed = try #require(Handle.place(bandTop: 702.3, footTop: 768, width: 402))
        #expect(placed.grip.size == Handle.gripSize)
        #expect(abs((placed.grip.minY - 702.3) - (768 - placed.grip.maxY)) < 1e-9)
        #expect(abs(placed.grip.midX - 201) < 1e-9)
        // The tap target: 44 pt tall, 18 pt wider than the grabber on each side, centred on it.
        #expect(placed.target.height == Handle.targetHeight)
        #expect(abs(placed.target.width - (Handle.gripSize.width + 2 * Handle.targetPadding)) < 1e-9)
        #expect(abs(placed.target.midY - placed.grip.midY) < 1e-9 && abs(placed.target.midX - 201) < 1e-9)
        // In a band lower than 44 pt the target keeps to the band.
        let low = try #require(Handle.place(bandTop: 700, footTop: 740, width: 375))
        #expect(low.target.height == 40 && low.target.minY == 700)
    }

    @Test("The target never runs wider than the screen")
    func targetWidth() throws {
        let placed = try #require(Handle.place(bandTop: 0, footTop: 100, width: 60))
        #expect(placed.target.width == 60 && placed.target.minX == 0)
    }

    @Test("Degenerate input places nothing")
    func degenerate() {
        #expect(Handle.place(bandTop: 700, footTop: 600, width: 402) == nil)
        #expect(Handle.place(bandTop: .nan, footTop: 768, width: 402) == nil)
        #expect(Handle.place(bandTop: 700, footTop: .infinity, width: 402) == nil)
        #expect(Handle.place(bandTop: 700, footTop: 768, width: 0) == nil)
        #expect(Handle.place(bandTop: 700, footTop: 768, width: -.infinity) == nil)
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

    /// The screens and their bottom insets; the foot's top as the composition takes it.
    static let screens: [(CGSize, CGFloat)] = [
        (CGSize(width: 375, height: 667), 0), (CGSize(width: 390, height: 844), 34), (CGSize(width: 402, height: 874), 34),
        (CGSize(width: 430, height: 932), 34), (CGSize(width: 440, height: 956), 34),
    ]

    /// Since 1 December 2026 the scene Home has no notes (D-UI-23): the band runs from the road's low end, or the figure's lowest
    /// reach, to the foot's top, which the composition keeps 112 pt under the road's low end
    /// (`SceneLayoutMetrics.FullScreen.groundRoom`). Since 25 December 2026 the key row stands in that room (`SceneTouchMapTests.keyRow`,
    /// D-UI-25): the grabber has what is left. The line runs on past the road, lower toward one edge of the screen (the same day,
    /// D-UI-26): over the handle, in the middle, it stays above it.
    @Test("On the real composition the grabber stands between the road and the key row on every screen, tier, place, body and posture group")
    func onTheComposition() {
        var leastAir = CGFloat.infinity
        var where_ = ""
        var total = 0
        var missing: [String] = []
        for (size, inset) in Self.screens {
            let nominal = CGFloat(SceneLayoutMetrics.FullScreen.footTop(height: Double(size.height), bottomInset: Double(inset)))
            let foot: CGFloat = nominal - SceneTouchMapTests.keyRow
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    for body in Self.bodies {
                        for seated in [false, true] {
                            let u = Double(step) / 20
                            let geometry = Self.geometry(size, slope, u: u, inset: inset, body: body, seated: seated)
                            let top = Handle.bandTop(geometry: geometry)
                            let state = "\(size) \(slope) u = \(u) body \(body) seated \(seated)"
                            total += 1
                            guard let placed = Handle.place(bandTop: top, footTop: foot, width: size.width) else {
                                missing.append("\(state): band \(foot - top)")
                                continue
                            }
                            #expect(placed.target.minY >= geometry.figureBounds.maxY, "\(state): the handle over the feet")
                            let line: CGFloat = max(geometry.groundY(at: placed.target.minX), geometry.groundY(at: placed.target.maxX))
                            #expect(placed.target.minY > line, "\(state): the line at \(line) runs through the handle")
                            let air: CGFloat = placed.grip.minY - top
                            if air < leastAir {
                                leastAir = air
                                where_ = state
                            }
                        }
                    }
                }
            }
        }
        #expect(total == 5 * 4 * 21 * 3 * 2)
        #expect(missing.isEmpty, "\(missing.count) of \(total) states have no room for the grabber: \(missing.prefix(4))")
        #expect(leastAir >= Handle.gripAir, "least air \(leastAir) at \(where_)")
    }
}
