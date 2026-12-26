import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The marks on the grass at the foot of the scene Home (`SceneNotebookHandle`; D-UI-30, 26 December 2026): the grabber, the quick note's and
/// the line that says what can be tapped, on Home's ordinary day, where no card stands, and over a card; degenerate input; and all of it on the
/// real composition of every screen, at every text size, clear of the road and of the person. Until that day the grabber and the line under it
/// stood over a card with two buttons on every day, centred in the band from the road's low end.
@Suite("Notebook handle")
struct SceneNotebookHandleTests {

    typealias Handle = SceneNotebookHandle

    /// "Tap the road, the sky or the person" at the default text size: 14 pt over the grabber, and the lead's 16.5 pt over a card, where it
    /// stands alone (`SceneHomeOverlay`; measured with the app's own font file, `SceneTouchTests.captionWidth`).
    static let caption = CGSize(width: 185.9, height: 16.8)
    static let captionAlone = CGSize(width: 219.1, height: 19.8)

    static let phone = CGSize(width: 402, height: 874)

    // MARK: - An ordinary day: no card

    @Test("On a 402 x 874 pt phone: the grabber and the note's mark on one line 62 pt over the screen's edge, the line's top 42 pt over it")
    func theOrdinaryDay() throws {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        let placed = try #require(Handle.place(geometry: geometry, foot: .open(bottomInset: 34), hasNote: true, caption: Self.caption))
        let grabber = try #require(placed.grabber)
        let note = try #require(placed.note)
        let line = try #require(placed.caption)
        #expect(grabber.grip.size == Handle.gripSize && grabber.grip.midX == 201 && grabber.grip.midY == 874 - 62)
        #expect(grabber.target == CGRect(x: 201 - 36, y: 812 - 22, width: 72, height: 44))
        // 14 pt from the screen's edge, under the header's mark, whose middle lies there too.
        #expect(note == CGRect(x: 402 - 14 - 44, y: 812 - 22, width: 44, height: 44))
        #expect(line.size == Self.caption && abs(line.midX - 201) < 1e-9)
        #expect(abs((812 - line.minY) - 42) < 0.5)
        #expect(line.maxY < grabber.target.minY, "a finger on the words means the road")
    }

    @Test("Each stands only where it is asked for, and none waits for another")
    func onlyWhatIsAskedFor() throws {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        let foot = Handle.Foot.open(bottomInset: 34)
        let all = try #require(Handle.place(geometry: geometry, foot: foot, hasNote: true, caption: Self.caption))
        #expect(Handle.place(geometry: geometry, foot: foot) == Handle.Placed(grabber: all.grabber))
        #expect(Handle.place(geometry: geometry, foot: foot, hasGrabber: false, hasNote: true) == Handle.Placed(note: all.note))
        #expect(Handle.place(geometry: geometry, foot: foot, hasGrabber: false, caption: Self.caption) == Handle.Placed(caption: all.caption))
        #expect(Handle.place(geometry: geometry, foot: foot, hasGrabber: false) == nil)
    }

    @Test("On a phone without a home indicator the marks keep off its edge as on one with a low one")
    func withoutAnInset() throws {
        #expect(Handle.markLine(height: 667, bottomInset: 0) == 625 && Handle.markLine(height: 667, bottomInset: 14) == 625)
        #expect(Handle.markLine(height: 667, bottomInset: 34) == 605)
        let size = CGSize(width: 375, height: 667)
        let placed = try #require(Handle.place(geometry: Self.geometry(size, .steady, u: 0.3, inset: 0), foot: .open(bottomInset: 0), hasNote: true))
        let note = try #require(placed.note)
        #expect(size.height - note.maxY >= 20 && placed.grabber?.target.maxY == note.maxY)
    }

    @Test("The words grow upwards with the text size, their foot where it was, and go where they do not fit the screen's width")
    func theWordsGrow() throws {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        func line(_ scale: CGFloat) -> CGRect? {
            let words = CGSize(width: Self.caption.width * scale, height: Self.caption.height * scale)
            return Handle.place(geometry: geometry, foot: .open(bottomInset: 34), caption: words)?.caption
        }
        let usual = try #require(line(1))
        let large = try #require(line(1.9))
        #expect(abs(large.maxY - usual.maxY) < 1e-9 && large.minY < usual.minY)
        #expect(Self.caption.width * 2 > 402 - 2 * Handle.sideMargin && line(2) == nil)
        // The grabber stays where it is.
        let words = CGSize(width: Self.caption.width * 2, height: 40)
        #expect(Handle.place(geometry: geometry, foot: .open(bottomInset: 34), caption: words)?.grabber != nil)
    }

    // MARK: - Over a card

    /// `top` such that `room` points of grass lie over the card.
    private static func card(_ geometry: SceneGeometry, room: CGFloat) -> Handle.Foot {
        .card(top: Handle.grassTop(geometry: geometry, from: geometry.size.width / 2 - 36, to: geometry.size.width / 2 + 36) + room)
    }

    @Test("Over a card there is room for one thing: the line, and the grabber once it has gone; never the note")
    func overACard() throws {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        let foot = Handle.Foot.card(top: 768)
        let line = try #require(Handle.place(geometry: geometry, foot: foot, hasNote: true, caption: Self.captionAlone))
        #expect(line.grabber == nil && line.note == nil)
        let words = try #require(line.caption)
        let grass: CGFloat = Handle.grassTop(geometry: geometry, from: words.minX, to: words.maxX)
        #expect(words.size == Self.captionAlone && abs(words.midX - 201) < 1e-9)
        #expect(abs((words.minY - grass) - (768 - words.maxY)) < 1e-9, "as much air over the words as under them")
        let grabber = try #require(Handle.place(geometry: geometry, foot: foot, hasNote: true))
        #expect(grabber.caption == nil && grabber.note == nil)
        let grip: CGRect = try #require(grabber.grabber?.grip)
        #expect(abs((grip.minY - grass) - (768 - grip.maxY)) < 1e-9)
        #expect(Handle.place(geometry: geometry, foot: foot, hasGrabber: false) == nil)
    }

    @Test("The line needs 15 pt of air on both sides, and the grabber 12; without it nothing stands on the road")
    func thresholds() {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        let words: CGFloat = Self.captionAlone.height + 2 * Handle.air
        #expect(Handle.place(geometry: geometry, foot: Self.card(geometry, room: words + 0.01), caption: Self.captionAlone)?.caption != nil)
        let less = Handle.place(geometry: geometry, foot: Self.card(geometry, room: words - 0.01), caption: Self.captionAlone)
        #expect(less?.caption == nil && less?.grabber != nil)
        #expect(Handle.gripBand == 29)
        #expect(Handle.place(geometry: geometry, foot: Self.card(geometry, room: 29.01)) != nil)
        #expect(Handle.place(geometry: geometry, foot: Self.card(geometry, room: 28.99)) == nil)
    }

    @Test("The grabber's target keeps to the grass where the card leaves less than 44 pt")
    func lowBand() throws {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        let low = try #require(Handle.place(geometry: geometry, foot: Self.card(geometry, room: 36))?.grabber)
        #expect(abs(low.target.height - 36) < 1e-9 && abs(low.target.midY - low.grip.midY) < 1e-9)
        let high = try #require(Handle.place(geometry: geometry, foot: Self.card(geometry, room: 80))?.grabber)
        #expect(abs(high.target.height - 44) < 1e-9 && abs(high.target.midY - high.grip.midY) < 1e-9)
    }

    @Test("The target never runs wider than the screen")
    func targetWidth() throws {
        let geometry = Self.geometry(CGSize(width: 60, height: 100), .steady, u: 0.3, inset: 0)
        let placed = try #require(Handle.place(geometry: geometry, foot: .open(bottomInset: 0))?.grabber)
        #expect(placed.target.width == 60 && placed.target.minX == 0)
    }

    @Test("Degenerate input places nothing")
    func degenerate() {
        let geometry = Self.geometry(Self.phone, .steady, u: 0.3, inset: 34)
        for caption in [nil, Self.caption] {
            #expect(Handle.place(geometry: geometry, foot: .card(top: 600), caption: caption) == nil)
            #expect(Handle.place(geometry: geometry, foot: .card(top: .nan), caption: caption) == nil)
            #expect(Handle.place(geometry: geometry, foot: .card(top: .infinity), caption: caption) == nil)
            #expect(Handle.place(geometry: geometry, foot: .open(bottomInset: .nan), caption: caption) == nil)
            #expect(Handle.place(geometry: Self.geometry(.zero, .steady, u: 0.3, inset: 0), foot: .open(bottomInset: 0), caption: caption) == nil)
        }
        // A line without a size leaves the grabber as it stands without one.
        for blank in [CGSize(width: CGFloat.nan, height: .nan), .zero] {
            for foot in [Handle.Foot.open(bottomInset: 34), .card(top: 768)] {
                #expect(Handle.place(geometry: geometry, foot: foot, caption: blank) == Handle.place(geometry: geometry, foot: foot))
            }
        }
    }

    // MARK: - On the composition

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

    /// The screens and their bottom insets, from the smallest (375 x 667 with Display Zoom) to the largest.
    static let screens: [(CGSize, CGFloat)] = [
        (CGSize(width: 320, height: 568), 0), (CGSize(width: 375, height: 667), 0), (CGSize(width: 390, height: 844), 34),
        (CGSize(width: 402, height: 874), 34), (CGSize(width: 430, height: 932), 34), (CGSize(width: 440, height: 956), 34),
    ]

    private struct Standing {
        let name: String
        let size: CGSize
        let inset: CGFloat
        /// The top of the card a sample day has, with its buttons alone.
        let card: CGFloat
        let geometry: SceneGeometry
    }

    /// Every screen, slope, place on the road, body and posture group.
    private static func everyStanding() -> [Standing] {
        var all: [Standing] = []
        for (size, inset) in screens {
            let card = CGFloat(SceneLayoutMetrics.FullScreen.footTop(height: Double(size.height), bottomInset: Double(inset)))
            for slope in SlopeTier.allCases {
                for step in 0...20 {
                    for body in bodies {
                        for seated in [false, true] {
                            let u = Double(step) / 20
                            all.append(Standing(
                                name: "\(size) \(slope) u = \(u) body \(body) seated \(seated)", size: size, inset: inset, card: card,
                                geometry: geometry(size, slope, u: u, inset: inset, body: body, seated: seated)
                            ))
                        }
                    }
                }
            }
        }
        return all
    }

    @Test("The grass begins under the road, or under the figure's lowest reach where that is lower on the screen")
    func grassTop() {
        // Everywhere the lower of the two; and somewhere the feet reach under the road's own line, whose depth covers them.
        var feetUnderTheLine = 0
        for each in Self.everyStanding() where each.size == Self.phone {
            let geometry = each.geometry
            let line: CGFloat = max(geometry.groundY(at: 100), geometry.groundY(at: 300))
            let feet: CGFloat = geometry.figureBounds.maxY
            let top: CGFloat = Handle.grassTop(geometry: geometry, from: 100, to: 300)
            #expect(top == max(line + Handle.roadDepth * Self.childHeight(each.size), feet), "\(each.name)")
            if feet > line { feetUnderTheLine += 1 }
        }
        #expect(feetUnderTheLine > 0)
    }

    /// Until 26 December 2026 a card stood there every day, and a focus session's row left the grabber a place on the road; now the road is
    /// lower on the screen, a session leaves it none, and the header's mark and the pull are there.
    @Test("On the real composition the marks stand on the grass on every screen, tier, place, body and posture group, whole and clear of him")
    func onTheComposition() throws {
        for each in Self.everyStanding() {
            let placed = try #require(
                Handle.place(geometry: each.geometry, foot: .open(bottomInset: each.inset), hasNote: true, caption: Self.caption), "\(each.name)"
            )
            let grabber: CGRect = try #require(placed.grabber?.target, "\(each.name)")
            let note: CGRect = try #require(placed.note, "\(each.name)")
            let line: CGRect = try #require(placed.caption, "\(each.name)")
            for (what, rect) in [("the grabber", grabber), ("the note", note), ("the line", line)] {
                let grass: CGFloat = Handle.grassTop(geometry: each.geometry, from: rect.minX, to: rect.maxX)
                #expect(rect.minY >= grass, "\(each.name): \(what) at \(rect.minY), the grass from \(grass)")
                #expect(!each.geometry.figureZones.contains { $0.intersects(rect) }, "\(each.name): \(what) over him")
                #expect(rect.minX >= Handle.noteMargin && rect.maxX <= each.size.width - Handle.noteMargin, "\(each.name): \(what)")
                #expect(rect.maxY <= each.size.height - max(each.inset, Handle.leastInset), "\(each.name): \(what) in the home indicator's place")
            }
            #expect(!grabber.intersects(note) && !line.intersects(note) && !line.intersects(grabber), "\(each.name)")
        }
    }

    /// How large the words are beside the default text size, from the smallest setting to the largest (the platform's sizes of
    /// footnote, 12 to 44 pt from 13; callout grows by less).
    static let textScales: [CGFloat] = [12.0 / 13, 1, 15.0 / 13, 17.0 / 13, 19.0 / 13, 23.0 / 13, 27.0 / 13, 33.0 / 13, 38.0 / 13, 44.0 / 13]

    @Test("At the default text size the line stands on every screen, tier, place, body and posture group over the sample day's card too, and the grabber in its place once it has gone")
    func overTheCardAtTheDefaultSize() {
        for each in Self.everyStanding() {
            let foot = Handle.Foot.card(top: each.card)
            #expect(Handle.place(geometry: each.geometry, foot: foot, caption: Self.captionAlone)?.caption != nil, "\(each.name)")
            let grabber = Handle.place(geometry: each.geometry, foot: foot)?.grabber
            #expect((grabber?.target.height ?? 0) >= Handle.targetHeight - 1e-9, "\(each.name): \(String(describing: grabber))")
        }
    }

    @Test("Nothing at the foot ever lies on the person, on the road or nearer the card than its air, at any text size and however far the card has grown with it")
    func atEveryTextSize() {
        for each in Self.everyStanding() {
            // The buttons grow with the text, on one line and then one under the other: up to 330 pt more at the largest size.
            let cards: [Handle.Foot] = stride(from: CGFloat(0), through: 330, by: 22).map { Handle.Foot.card(top: each.card - $0) }
            for foot in cards + [.open(bottomInset: each.inset)] {
                for scale in Self.textScales {
                    let base: CGSize = foot == .open(bottomInset: each.inset) ? Self.caption : Self.captionAlone
                    let words = CGSize(width: base.width * scale, height: base.height * scale)
                    let placed = Handle.place(geometry: each.geometry, foot: foot, hasNote: true, caption: words)
                    let state = "\(each.name), \(scale) times the size, \(foot)"
                    for rect in [placed?.caption, placed?.grabber?.target, placed?.note].compactMap(\.self) {
                        #expect(!each.geometry.figureZones.contains { $0.intersects(rect) }, "\(state): over him")
                        #expect(!rect.intersects(each.geometry.figureRect), "\(state): over him")
                        let grass: CGFloat = Handle.grassTop(geometry: each.geometry, from: rect.minX, to: rect.maxX)
                        #expect(rect.minY >= grass - 1e-9, "\(state): at \(rect.minY), the grass from \(grass)")
                        #expect(rect.minX >= 0 && rect.maxX <= each.size.width, "\(state)")
                    }
                    if case .card(let top) = foot {
                        if let line = placed?.caption { #expect(top - line.maxY >= Handle.air - 1e-9, "\(state)") }
                        if let grip = placed?.grabber?.grip { #expect(top - grip.maxY >= Handle.gripAir - 1e-9, "\(state)") }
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
