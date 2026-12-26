import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The scene Home's text column (`SceneTextColumn`) on the picture's real parts (`SceneGeometry`, the full-screen composition):
/// every screen from 375 x 667 to 440 x 956 pt, the four slope tiers, the three bodies' heights, every twentieth of the road,
/// standing and seated. Until 1 December 2026 these were the text block's cases of the notes' layout (`SceneAnnotationLayoutTests`);
/// the notes left the scene Home that day (D-UI-23).
@Suite("Scene text column")
struct SceneTextColumnTests {

    typealias Column = SceneTextColumn

    static let screens: [CGSize] = [
        CGSize(width: 402, height: 874), CGSize(width: 375, height: 667), CGSize(width: 390, height: 844),
        CGSize(width: 430, height: 932), CGSize(width: 440, height: 956),
    ]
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

    /// The geometry of a body (its height and its measured reach, upright or seated) at u on the full screen.
    static func geometry(_ size: CGSize, _ slope: SlopeTier, u: Double, body: Double, seated: Bool) -> SceneGeometry {
        let posture: Posture = seated ? .resting : .standing
        return SceneGeometry(
            size: size, parameters: parameters(slope: slope, position: u, posture: posture), context: .appFullScreen(),
            figureHeightRatio: body, figureReach: FigureReach.of(bodyID: bodyID(body), posture: posture, slope: slope)
        )
    }

    @Test("The measured edges are the column's: its bottom against the figure's top less 8 pt, its scroll view down to there or to the strip")
    func measuredEdges() {
        let geometry = Self.geometry(Self.screens[0], .steady, u: 0.3, body: 1, seated: false)
        let column = Column(geometry: geometry, textBottom: 240, stripTop: 770)
        #expect(column.textBottom == 240 && column.stripTop == 770 && column.figureZones == geometry.figureZones)
        #expect(column.figureTop == geometry.figureBounds.minY - Column.figureClearance)
        #expect(column.clearsFigure && column.placement == .onPicture)
        #expect(column.scrollBottom == geometry.figureBounds.minY - Column.figureClearance)
    }

    @Test("A column that comes down onto the figure scrolls, in a view that ends above the figure")
    func textOnTheFigure() {
        let size = Self.screens[0]
        let geometry = Self.geometry(size, .recover, u: 1, body: 1.189, seated: false)
        let figureTop: CGFloat = geometry.figureBounds.minY - Column.figureClearance
        let clear = Column(geometry: geometry, textBottom: figureTop - 1, stripTop: size.height - 104)
        let covering = Column(geometry: geometry, textBottom: figureTop + 1, stripTop: size.height - 104)
        #expect(clear.clearsFigure && clear.placement == .onPicture)
        #expect(!covering.clearsFigure && covering.placement == .scrolls)
        // The scroll view's end: the figure's top less the clearance, or the strip's top where that is higher.
        #expect(abs(covering.scrollBottom - figureTop) < 1e-9)
        #expect(abs(Column.scrollBottom(figureZones: geometry.figureZones, stripTop: size.height - 104) - figureTop) < 1e-9)
        #expect(Column.scrollBottom(figureZones: geometry.figureZones, stripTop: figureTop - 50) == figureTop - 50)
        // Without a figure the column stands on the picture, and its scroll view would end at the strip, never above the screen.
        #expect(Column(textBottom: 900, stripTop: 700, figureZones: []).clearsFigure)
        #expect(Column.scrollBottom(figureZones: [], stripTop: 700) == 700 && Column.scrollBottom(figureZones: [], stripTop: -5) == 0)
    }

    /// The status bar's inset on each of `screens`.
    private static let statusBars: [CGFloat] = [62, 20, 47, 59, 62]

    /// The column's height with a headline and one quieter line under it at the default text size, as `SceneHomeOverlay` sets it for a
    /// focus session or the sample day: the header (44), 8 pt, the headline's lines (`NotebookFont.homeVerdict`, 30 pt, 36 a line), 4 pt
    /// and the line (14 pt, 17).
    private static func headlineHeight(lines: Int) -> CGFloat {
        44 + 8 + CGFloat(lines) * 36 + 4 + 17
    }

    @Test("A two-line headline with a line under it stands on the picture on every screen but the smallest, where it scrolls above a figure high on a hill")
    func twoLineHeadline() {
        var scrolled: Set<CGFloat> = []
        for (index, size) in Self.screens.enumerated() {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for step in 0...20 {
                        for seated in [false, true] {
                            let geometry = Self.geometry(size, slope, u: Double(step) / 20, body: body, seated: seated)
                            // The foot card with a session's row: 62 pt of buttons, 52 of the row, the home indicator's inset less 6.
                            let stripTop: CGFloat = size.height - 114 - (size.height > 700 ? 28 : 0)
                            for lines in 1...2 {
                                let bottom: CGFloat = Self.statusBars[index] + 2 + Self.headlineHeight(lines: lines)
                                let column = Column(geometry: geometry, textBottom: bottom, stripTop: stripTop)
                                if column.placement == .scrolls {
                                    scrolled.insert(size.height)
                                    #expect(lines == 2, "\(size) \(slope) \(body) \(step): one line and the one under it fit everywhere")
                                }
                                // Wherever it stands, its words end above him.
                                let shown: CGFloat = column.placement == .scrolls ? column.scrollBottom : bottom
                                #expect(shown <= geometry.figureBounds.minY - Column.figureClearance + 1e-9, "\(size) \(slope) \(step)")
                            }
                        }
                    }
                }
            }
        }
        #expect(scrolled.isSubset(of: [667]), "\(scrolled)")
    }

    /// The lowest a word can stand on each screen (its size and bottom inset), wherever on the road whoever stands or sits: tools/coast/ink.py
    /// holds the ink of words set large or low down to there (`LOWEST`; its tests read this table).
    private static let lowest: [(size: CGSize, bottomInset: CGFloat, word: CGFloat)] = [
        (CGSize(width: 320, height: 568), 0, 234), (CGSize(width: 375, height: 667), 0, 309), (CGSize(width: 390, height: 844), 34, 415),
        (CGSize(width: 402, height: 874), 34, 437), (CGSize(width: 430, height: 932), 34, 467), (CGSize(width: 440, height: 956), 34, 479),
    ]

    @Test("No word comes lower than its ink is checked for, whoever stands or sits wherever on the road")
    func lowestWord() {
        for (size, bottomInset, word) in Self.lowest {
            var lowest: CGFloat = 0
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for posture in Posture.allCases {
                        for step in 0...20 {
                            let geometry = SceneGeometry(
                                size: size, parameters: Self.parameters(slope: slope, position: Double(step) / 20, posture: posture),
                                context: .appFullScreen(screenBottomInset: bottomInset), figureHeightRatio: body,
                                figureReach: FigureReach.of(bodyID: Self.bodyID(body), posture: posture, slope: slope)
                            )
                            lowest = max(lowest, Column.scrollBottom(figureZones: geometry.figureZones, stripTop: size.height))
                        }
                    }
                }
            }
            #expect(lowest <= word && lowest > word - 1, "\(size): \(lowest)")
        }
    }

    @Test("The scroll view ends above the figure on every screen, tier, body and place, and a column that ends at a quarter of the height stands on the picture")
    func scrollAboveTheFigure() {
        for size in Self.screens {
            for slope in SlopeTier.allCases {
                for body in Self.bodies {
                    for step in 0...20 {
                        for seated in [false, true] {
                            let geometry = Self.geometry(size, slope, u: Double(step) / 20, body: body, seated: seated)
                            let bottom = Column.scrollBottom(figureZones: geometry.figureZones, stripTop: size.height - 104)
                            #expect(bottom <= geometry.figureBounds.minY - Column.figureClearance + 1e-9)
                            // Room for the column at least: the composition keeps the figure under 0.29 of the height (the table
                            // errs a little wide, up to 0.035 of the figure's height).
                            #expect(bottom >= 0.25 * size.height, "\(size) \(slope) \(body) \(step): the scroll view ends at \(bottom)")
                            let column = Column(geometry: geometry, textBottom: 0.25 * size.height, stripTop: size.height - 104)
                            #expect(column.placement == .onPicture, "\(size) \(slope) \(body) \(step) seated \(seated)")
                        }
                    }
                }
            }
        }
    }
}
