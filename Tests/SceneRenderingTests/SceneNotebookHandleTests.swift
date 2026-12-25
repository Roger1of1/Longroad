import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The Notebook's handle on the scene Home (`SceneNotebookHandle`, 21 November 2026): its three modes and their thresholds, the
/// centring in the band, the caption's one-line rule, the band's top from the ground line and the figure's feet, degenerate input,
/// the caption's life, and the handle on the real composition of every screen.
@Suite("Notebook handle")
struct SceneNotebookHandleTests {

    typealias Handle = SceneNotebookHandle

    /// "Swipe up for the Notebook" in the 14 pt quiet face, about (the prototype measures 144 x 17).
    static let caption = CGSize(width: 144, height: 17)
    /// The band the whole handle needs: 5 + 7 + 17 + 2 x 15.
    static let fullBand: CGFloat = 59

    @Test("Full where the grabber, the caption and their air fit, and the caption fits one line")
    func fullThreshold() {
        let full = Handle.place(bandTop: 700, footTop: 700 + Self.fullBand, width: 402, caption: Self.caption)
        #expect(full.mode == .full)
        let short = Handle.place(bandTop: 700, footTop: 700 + Self.fullBand - 0.01, width: 402, caption: Self.caption)
        #expect(short.mode == .grip)
    }

    @Test("Grip where only the grabber and 12 pt above and below fit; none below that")
    func gripThreshold() {
        #expect(Handle.gripBand == 29)
        #expect(Handle.place(bandTop: 700, footTop: 729, width: 402, caption: Self.caption).mode == .grip)
        #expect(Handle.place(bandTop: 700, footTop: 728.99, width: 402, caption: Self.caption).mode == .none)
        #expect(Handle.place(bandTop: 700, footTop: 729, width: 402, caption: nil).mode == .grip)
    }

    @Test("Without a caption (its life is over, an accessibility text size) only the grabber shows, however tall the band")
    func noCaption() {
        let placed = Handle.place(bandTop: 600, footTop: 768, width: 402, caption: nil)
        #expect(placed.mode == .grip)
        #expect(placed.caption == nil)
    }

    @Test("The caption shows only on one line inside 16 pt of each edge")
    func captionWidth() {
        let fits = CGSize(width: 402 - 32, height: 17)
        let wide = CGSize(width: 402 - 32 + 0.5, height: 17)
        #expect(Handle.place(bandTop: 700, footTop: 768, width: 402, caption: fits).mode == .full)
        #expect(Handle.place(bandTop: 700, footTop: 768, width: 402, caption: wide).mode == .grip)
        // A taller caption (a larger text size) needs a taller band.
        let tall = CGSize(width: 144, height: 30)
        #expect(Handle.place(bandTop: 700, footTop: 700 + Self.fullBand, width: 402, caption: tall).mode == .grip)
        #expect(Handle.place(bandTop: 700, footTop: 700 + Self.fullBand + 13, width: 402, caption: tall).mode == .full)
    }

    @Test("Centred in the band with equal air above and below, and on the screen's middle")
    func centring() {
        let placed = Handle.place(bandTop: 702.3, footTop: 768, width: 402, caption: Self.caption)
        #expect(placed.mode == .full)
        guard let caption = placed.caption else {
            Issue.record("no caption")
            return
        }
        let above: CGFloat = placed.grip.minY - 702.3
        let below: CGFloat = 768 - caption.maxY
        #expect(abs(above - below) < 1e-9)
        #expect(placed.grip.size == Handle.gripSize)
        #expect(abs(caption.minY - placed.grip.maxY - Handle.gripToCaption) < 1e-9)
        #expect(abs(placed.grip.midX - 201) < 1e-9 && abs(caption.midX - 201) < 1e-9)
        // The tap target: 44 pt tall, 18 pt wider than the content on each side, centred on the band's middle.
        #expect(placed.target.height == Handle.targetHeight)
        #expect(abs(placed.target.width - (Self.caption.width + 2 * Handle.targetPadding)) < 1e-9)
        #expect(abs(placed.target.midY - (702.3 + 768) / 2) < 1e-9 && abs(placed.target.midX - 201) < 1e-9)
        // The grabber alone: centred too.
        let grip = Handle.place(bandTop: 700, footTop: 740, width: 375, caption: nil)
        #expect(abs((grip.grip.minY - 700) - (740 - grip.grip.maxY)) < 1e-9)
        #expect(abs(grip.target.width - (Handle.gripSize.width + 2 * Handle.targetPadding)) < 1e-9)
        // In a band lower than 44 pt the target keeps to the band.
        #expect(grip.target.height == 40 && grip.target.minY == 700)
    }

    @Test("The target never runs wider than the screen")
    func targetWidth() {
        let placed = Handle.place(bandTop: 0, footTop: 100, width: 60, caption: CGSize(width: 28, height: 17))
        #expect(placed.mode == .full)
        #expect(placed.target.width == 60 && placed.target.minX == 0)
    }

    @Test("Degenerate input places nothing")
    func degenerate() {
        let nothing = Handle.place(bandTop: 700, footTop: 600, width: 402, caption: Self.caption)
        #expect(nothing.mode == .none && nothing.grip == .zero && nothing.caption == nil && nothing.target == .zero)
        #expect(Handle.place(bandTop: .nan, footTop: 768, width: 402, caption: Self.caption).mode == .none)
        #expect(Handle.place(bandTop: 700, footTop: .infinity, width: 402, caption: Self.caption).mode == .none)
        #expect(Handle.place(bandTop: 700, footTop: 768, width: 0, caption: Self.caption).mode == .none)
        #expect(Handle.place(bandTop: 700, footTop: 768, width: -.infinity, caption: Self.caption).mode == .none)
    }

    @Test("The caption shows until the Notebook has been opened three times")
    func captionLife() {
        #expect(Handle.showsCaption(afterOpens: 0))
        #expect(Handle.showsCaption(afterOpens: 2))
        #expect(!Handle.showsCaption(afterOpens: 3))
        #expect(!Handle.showsCaption(afterOpens: 40))
        #expect(Handle.opensBeforeQuiet == 3)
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
    /// (`SceneLayoutMetrics.FullScreen.groundRoom`). Until then the ground notes stood in that room, and the band under them held
    /// the grabber alone in a few states. The caption teaches the swipe for the first three openings only, and the grabber is
    /// always there. The line runs on past the road, lower toward one edge of the screen (25 December 2026, D-UI-26): over the
    /// handle, in the middle, it stays above it.
    @Test("On the real composition the whole handle stands under the ground line and the figure on every screen, tier, place, body and posture group")
    func onTheComposition() {
        var leastAir = CGFloat.infinity
        var where_ = ""
        var total = 0
        var notFull: [String] = []
        for (size, inset) in Self.screens {
            let foot = CGFloat(SceneLayoutMetrics.FullScreen.footTop(height: Double(size.height), bottomInset: Double(inset)))
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    for body in Self.bodies {
                        for seated in [false, true] {
                            let u = Double(step) / 20
                            let geometry = Self.geometry(size, slope, u: u, inset: inset, body: body, seated: seated)
                            let top = Handle.bandTop(geometry: geometry)
                            let placed = Handle.place(bandTop: top, footTop: foot, width: size.width, caption: Self.caption)
                            let state = "\(size) \(slope) u = \(u) body \(body) seated \(seated)"
                            total += 1
                            guard placed.mode == .full else {
                                notFull.append("\(state): band \(foot - top)")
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
        #expect(notFull.isEmpty, "\(notFull.count) of \(total) states hold less than the whole handle: \(notFull.prefix(4))")
        #expect(leastAir >= Handle.air, "least air \(leastAir) at \(where_)")
    }
}
