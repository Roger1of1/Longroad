import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The Notebook's handle on the scene Home (`SceneNotebookHandle`, 21 November 2026): its three modes and their thresholds, the
/// centring in the band, the caption's one-line rule, the band's top from the notes and from the bare ground, degenerate input,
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

    @Test("Without a caption (its life is over, it would wrap, the notes are a list) only the grabber shows, however tall the band")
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

    private static func parameters(slope: SlopeTier, position: Double, weather: Weather) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static func geometry(_ size: CGSize, _ slope: SlopeTier, u: Double, inset: CGFloat) -> SceneGeometry {
        SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, weather: .clear),
            context: .appFullScreen(screenBottomInset: inset)
        )
    }

    @Test("The band's top: the lowest note's words, or the ground's lowest point where no note is lower")
    func bandTop() {
        let geometry = Self.geometry(CGSize(width: 402, height: 874), .uphill, u: 0.5, inset: 34)
        let low: CGFloat = max(geometry.groundStart.y, geometry.groundEnd.y)
        #expect(abs(Handle.bandTop(notes: [], geometry: geometry) - low) < 1e-9)
        let leader = SceneAnnotationLayout.Leader(touch: .zero, tail: .zero)
        // A note in the sky leaves the ground as the top; a note under the line moves it to its words' bottom (padding excluded).
        let sky = SceneAnnotationLayout.Placed(
            kind: .energy, frame: CGRect(x: 200, y: 300, width: 150, height: 44), alignment: .leading, leader: leader, isClear: true
        )
        let ground = SceneAnnotationLayout.Placed(
            kind: .road, frame: CGRect(x: 200, y: low + 20, width: 150, height: 44), alignment: .leading, leader: leader, isClear: true
        )
        #expect(abs(Handle.bandTop(notes: [sky], geometry: geometry) - low) < 1e-9)
        let words: CGRect = SceneAnnotationLayout.words(of: ground.frame)
        #expect(abs(Handle.bandTop(notes: [sky, ground], geometry: geometry) - words.maxY) < 1e-9)
        #expect(abs(words.maxY - (low + 20 + 44 - SceneAnnotationLayout.paddingY)) < 1e-9)
    }

    /// The screens and their bottom insets; the foot's top as the composition takes it.
    static let screens: [(CGSize, CGFloat)] = [
        (CGSize(width: 375, height: 667), 0), (CGSize(width: 390, height: 844), 34), (CGSize(width: 402, height: 874), 34),
        (CGSize(width: 430, height: 932), 34), (CGSize(width: 440, height: 956), 34),
    ]

    /// Since 26 November 2026 the notes keep off the figure's measured reach (`FigureReach`): on a steep road with the figure at
    /// 0.4 of it, Recovery's long English line finds no clear place at the road's high end (the screen's edge pushes it back
    /// towards the figure's stride) and stands at its low end, lower down; the band then holds the grabber alone (2 of 420 states
    /// on 26 November 2026). The caption teaches the swipe for the first three openings only, and the grabber is always there.
    @Test("On the real composition the grabber stands under the ground notes everywhere, and the whole handle in all but a few states")
    func onTheComposition() {
        var leastAir = CGFloat.infinity
        var where_ = ""
        var total = 0
        var gripOnly: [String] = []
        for (size, inset) in Self.screens {
            let foot = CGFloat(SceneLayoutMetrics.FullScreen.footTop(height: Double(size.height), bottomInset: Double(inset)))
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    let u = Double(step) / 20
                    let geometry = Self.geometry(size, slope, u: u, inset: inset)
                    let scene = SceneAnnotationLayout.Scene(
                        geometry: geometry, figureU: u, seated: false, topLimit: 0.29 * size.height, bottomLimit: foot
                    )
                    // The English notes, the longest first (a 15-pt line in a 44-pt button).
                    let widths: [CGFloat] = [236, 142, 150, 100]
                    let items = zip(SceneAnnotationLayout.Kind.allCases, widths).map {
                        SceneAnnotationLayout.Item(kind: $0, size: CGSize(width: $1, height: 44))
                    }
                    let notes = SceneAnnotationLayout.place(items, on: scene)
                    let top = Handle.bandTop(notes: notes, geometry: geometry)
                    let placed = Handle.place(bandTop: top, footTop: foot, width: size.width, caption: Self.caption)
                    total += 1
                    #expect(placed.mode != .none, "\(size) \(slope) u = \(u): band \(foot - top)")
                    guard placed.mode == .full else {
                        gripOnly.append("\(size) \(slope) u = \(u): band \(foot - top)")
                        continue
                    }
                    let air: CGFloat = placed.grip.minY - top
                    if air < leastAir {
                        leastAir = air
                        where_ = "\(size) \(slope) u = \(u)"
                    }
                }
            }
        }
        #expect(leastAir >= Handle.air, "least air \(leastAir) at \(where_)")
        #expect(Double(gripOnly.count) <= 0.01 * Double(total), "\(gripOnly.count) of \(total) states hold the grabber alone: \(gripOnly)")
    }
}
