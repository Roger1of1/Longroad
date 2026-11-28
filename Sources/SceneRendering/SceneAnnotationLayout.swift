import Foundation

/// Where the scene Home's four notes stand (product v3, notes v3.1, 13 November 2026; docs/specs/ui-mocks/product-v3, `drawScene()`,
/// "notes (v3.1)"): each is one line, set beside what it names and tied to it by a short leader, so the notes belong to the picture.
/// Pure geometry in points (Foundation only, checked on Linux): the host reads the picture's parts from `SceneGeometry` and gives each
/// note's size (its button, padding included).
///
/// - **The figure is kept clear** (26 November 2026; Roger, on his phone: the notes stood over the figure and spoiled the reading).
///   No note's words come within `figureClearance` of where the figure's frames reach in its posture (`Scene.figureZones`, from
///   `FigureReach`, measured over every frame Release draws: the head's zone and the body's). Before, the words kept off a box
///   only 0.2 of the figure's height either side of its feet, narrower than its arms' swing, and "You, today" kept off nothing.
/// - **Energy** beside the sky's piece on its inner side, level with the piece's centre, the leader running 16 pt from the piece's
///   inner rim; if its words would meet the figure it rises beside the piece, at most to the piece's shoulder (38 pt on a
///   402-pt screen); if still not clear, above the piece with a vertical leader when 18 pt stay free under the verdict's block, else
///   under it.
/// - **You, today** (the sentence alone) beside the figure's head (0.12 of its height under its top standing, 0.2 seated), on the side
///   towards the middle of the screen first, the other if it does not fit, never higher than 8 pt under the sky piece's box when on
///   that piece's side; its words start beyond the figure's reach at their height, the leader running from the head to them.
///   Where neither side has room, over the head, with a vertical leader down to it.
/// - **Recovery** under the slope's line at 0.16 of the line when the figure is on the upper half of the road, else at 0.84, its words
///   running away from the figure (at the other end where that one has no clear place); **Day so far** under the figure's feet,
///   running away from Recovery, dropping below it when the two come within 6 pt.
/// - Every note stays 6 pt inside the screen. `isClear` says every rule holds (inside the margins, between the verdict's block and
///   `bottomLimit`, its words clear of the figure, the sky's piece and every other note's words); a note with no clear place
///   keeps its preferred one.
/// - **On the picture or as a list** (`arrange`, 20 November 2026, outside review A-1): the host measures the text block over the
///   picture (the date, a notification's card, the verdict; no why line under it since 28 November 2026) and the strip at the
///   foot, and passes their real edges
///   as `topLimit` and `bottomLimit`. When any note has no clear place between them (a small screen, a three-line verdict, a
///   notification's card, a large text size), when the text block itself comes down onto the figure, or when the text size is one
///   of the accessibility sizes, no note stands on the picture: they are a list under the verdict that scrolls, and the list ends
///   above the figure (`Scene.listBottom`), so no word is ever laid over it.
public enum SceneAnnotationLayout {

    /// The four notes, in the order they are placed (and arrive on Home's opening).
    public enum Kind: String, Sendable, CaseIterable {
        case energy
        case you
        case recovery
        case road

        /// Recovery and Day so far stand on the ground, where a focus session's card goes.
        public var isOnGround: Bool { self == .recovery || self == .road }
    }

    /// How Home shows its notes (`arrange`).
    public enum Arrangement: Sendable, Equatable {
        /// On the picture, each where `place` puts it. A note on the ground that gives way to a focus session's card is left out.
        case onPicture([Placed])
        /// Under the verdict, as a list that scrolls: some note has no clear place on the picture, or the text is too large for it.
        case list
    }

    /// The air between the measured text block and the highest a note's words may stand.
    public static let gapUnderText: CGFloat = 12
    /// The air between a note's words and the measured top of the strip (or a focus session's card) at the foot.
    public static let gapOverStrip: CGFloat = 8

    /// Whether `items` stand on the picture of `scene` or go into a list. `textFitsPicture`: false at the accessibility text sizes
    /// (the notes then always make a list, at the full text size). `groundGivesWay`: a focus session's card stands above the strip;
    /// a note on the ground with no clear place then leaves (the card replaces the pair) instead of sending all of them to the list.
    public static func arrange(_ items: [Item], on scene: Scene, textFitsPicture: Bool, groundGivesWay: Bool) -> Arrangement {
        guard textFitsPicture, scene.textClearsFigure else { return .list }
        let placed: [Placed] = place(items, on: scene)
        let shown: [Placed] = placed.filter { one in !(groundGivesWay && one.kind.isOnGround && !one.isClear) }
        return shown.allSatisfy(\.isClear) ? .onPicture(shown) : .list
    }

    /// Where the notes' list, with the text over it, ends (in the screen's points): `figureClearance` above the figure's highest
    /// reach (`SceneGeometry.figureZones`), and never under the top of the strip at the foot (`stripTop`). Before 26 November
    /// 2026 it ran down to the strip, over the figure, on a veil.
    public static func listBottom(figureZones: [CGRect], stripTop: CGFloat) -> CGFloat {
        let figureTop: CGFloat = figureZones.map(\.minY).min().map { $0 - figureClearance } ?? stripTop
        return max(min(figureTop, stripTop), 0)
    }

    /// One note to place: the size of its button, its padding included (`paddingX`, `paddingY` are not ink).
    public struct Item: Sendable, Equatable {
        public let kind: Kind
        public let size: CGSize

        public init(kind: Kind, size: CGSize) {
            self.kind = kind
            self.size = size
        }
    }

    /// The picture's parts, in the screen's points (`SceneGeometry`).
    public struct Scene: Sendable, Equatable {
        public let size: CGSize
        /// The slope's line: its low end (u = 0) and its high end.
        public let groundStart: CGPoint
        public let groundEnd: CGPoint
        /// The figure's feet, its standing height, where it stands on its range (0 to 1) and whether it sits.
        public let figureGround: CGPoint
        public let figureHeight: CGFloat
        public let figureU: Double
        public let seated: Bool
        /// The sky's piece: the rect that holds it, its centre, and whether it is in the right half.
        public let skyRect: CGRect
        public let skyCenter: CGPoint
        public let skyIsTrailing: Bool
        /// Notes' words stay under `topLimit` (the verdict's block, measured, with `gapUnderText`) and above `bottomLimit` (the
        /// actions strip or a session's card, measured, with `gapOverStrip`).
        public let topLimit: CGFloat
        public let bottomLimit: CGFloat
        /// Where the figure's frames reach (`SceneGeometry.figureZones`): no word comes within `figureClearance` of them.
        public let figureZones: [CGRect]

        public init(
            size: CGSize, groundStart: CGPoint, groundEnd: CGPoint, figureGround: CGPoint, figureHeight: CGFloat, figureU: Double,
            seated: Bool, skyRect: CGRect, skyCenter: CGPoint, skyIsTrailing: Bool, topLimit: CGFloat, bottomLimit: CGFloat,
            figureZones: [CGRect]
        ) {
            self.size = size
            self.groundStart = groundStart
            self.groundEnd = groundEnd
            self.figureGround = figureGround
            self.figureHeight = figureHeight
            self.figureU = figureU
            self.seated = seated
            self.skyRect = skyRect
            self.skyCenter = skyCenter
            self.skyIsTrailing = skyIsTrailing
            self.topLimit = topLimit
            self.bottomLimit = bottomLimit
            self.figureZones = figureZones
        }

        /// The scene of `geometry`; `figureU` is `SceneParameters.position`, `seated` whether the posture is resting or reading.
        public init(geometry: SceneGeometry, figureU: Double, seated: Bool, topLimit: CGFloat, bottomLimit: CGFloat) {
            self.init(
                size: geometry.size, groundStart: geometry.groundStart, groundEnd: geometry.groundEnd,
                figureGround: geometry.figureGround, figureHeight: geometry.figureHeight, figureU: figureU, seated: seated,
                skyRect: geometry.skyRect, skyCenter: geometry.skyCenter, skyIsTrailing: geometry.skyIsTrailing,
                topLimit: topLimit, bottomLimit: bottomLimit, figureZones: geometry.figureZones
            )
        }

        /// The figure's zones grown by `figureClearance`: what a note's words must not meet.
        var keptClear: [CGRect] {
            figureZones.map { $0.insetBy(dx: -SceneAnnotationLayout.figureClearance, dy: -SceneAnnotationLayout.figureClearance) }
        }

        /// The highest a word may come down to over the figure: its highest reach, less `figureClearance`.
        public var figureTop: CGFloat {
            (figureZones.map(\.minY).min() ?? size.height) - SceneAnnotationLayout.figureClearance
        }

        /// Whether the measured text block (the date and the verdict, `topLimit` less `gapUnderText`) ends above the figure.
        /// When it does not, the notes and the text are a list that ends above it (`listBottom`).
        public var textClearsFigure: Bool {
            topLimit - SceneAnnotationLayout.gapUnderText <= figureTop + 0.01
        }

        /// Where the list of notes (and the text over it) ends, in the screen's points: above the figure, and above the strip.
        public var listBottom: CGFloat {
            SceneAnnotationLayout.listBottom(figureZones: figureZones, stripTop: bottomLimit + SceneAnnotationLayout.gapOverStrip)
        }

        /// The scene of `geometry` between the measured bottom of the text block (`textBlockBottom`, in the screen's points) and the
        /// measured top of the strip at the foot, or of a focus session's card over it (`stripTop`).
        public init(geometry: SceneGeometry, figureU: Double, seated: Bool, textBlockBottom: CGFloat, stripTop: CGFloat) {
            self.init(
                geometry: geometry, figureU: figureU, seated: seated, topLimit: textBlockBottom + SceneAnnotationLayout.gapUnderText,
                bottomLimit: stripTop - SceneAnnotationLayout.gapOverStrip
            )
        }
    }

    /// Which way a note's words run from its leader.
    public enum Alignment: String, Sendable, Equatable {
        case leading
        case trailing
    }

    /// A leader: a short line from the thing it touches (`touch`, where the dot is) to the note (`tail`).
    public struct Leader: Sendable, Equatable {
        public let touch: CGPoint
        public let tail: CGPoint
    }

    public struct Placed: Sendable, Equatable {
        public let kind: Kind
        public let frame: CGRect
        public let alignment: Alignment
        public let leader: Leader
        /// Every rule holds for this note.
        public let isClear: Bool
    }

    /// A note's button is padded this much round its words; the padding is not ink.
    public static let paddingX: CGFloat = 8
    public static let paddingY: CGFloat = 12
    /// A leader is 16 pt long, the note's frame starts 22 pt from the thing (6 pt after the leader's end, in the button's padding).
    public static let leaderLength: CGFloat = 16
    static let reach: CGFloat = 22
    /// The notes keep this far inside the screen.
    public static let margin: CGFloat = 6
    /// The least air between a note's words (or the text over the picture) and where the figure's frames reach.
    public static let figureClearance: CGFloat = 8

    /// The words' own box (the button's padding is not ink).
    public static func words(of frame: CGRect) -> CGRect {
        let dy: CGFloat = min(paddingY, max((frame.height - 20) / 2, 0))
        return frame.insetBy(dx: min(paddingX, frame.width / 4), dy: dy)
    }

    /// Places `items` (any subset of the four, each at most once) on `scene`. The result is in the order of `items`.
    public static func place(_ items: [Item], on scene: Scene) -> [Placed] {
        let find: (Kind) -> Item? = { kind in items.first { $0.kind == kind } }
        var placed: [Placed] = []
        let figure: [CGRect] = scene.keptClear
        if let item = find(.energy) { placed.append(placeEnergy(item, scene, figure, placed)) }
        if let item = find(.you) { placed.append(placeYou(item, scene, figure, placed)) }
        var recovery: Placed?
        if let item = find(.recovery) {
            let one = placeRecovery(item, scene, figure, placed)
            recovery = one
            placed.append(one)
        }
        if let item = find(.road) { placed.append(placeRoad(item, scene, figure, placed, recovery: recovery)) }
        return items.compactMap { item in placed.first { $0.kind == item.kind } }
    }

    // MARK: - The notes

    /// Whether `words` meet the figure (its zones grown by `figureClearance`): they overlap by more than a hundredth of a point.
    /// Words set exactly at a zone's edge (as `youBeside` sets them) touch it and are clear, on every platform's rect arithmetic.
    private static func meets(_ words: CGRect, _ figure: [CGRect]) -> Bool {
        let e: CGFloat = 0.01
        return figure.contains { zone in
            words.minX < zone.maxX - e && zone.minX < words.maxX - e && words.minY < zone.maxY - e && zone.minY < words.maxY - e
        }
    }

    /// How far right (`right`) or left the figure reaches, with its clearance, beside the band from `top` to `bottom`; nil where
    /// none of it does.
    private static func figureEdge(_ figure: [CGRect], right: Bool, from top: CGFloat, to bottom: CGFloat) -> CGFloat? {
        let beside: [CGRect] = figure.filter { $0.minY < bottom && $0.maxY > top }
        return right ? beside.map(\.maxX).max() : beside.map(\.minX).min()
    }

    /// `frame` with its left edge at `x`, clamped inside the margins.
    private static func put(_ x: CGFloat, _ y: CGFloat, _ size: CGSize, _ scene: Scene) -> CGRect {
        let clamped: CGFloat = min(max(x, margin), max(scene.size.width - size.width - margin, margin))
        return CGRect(x: clamped, y: y, width: size.width, height: size.height)
    }

    private static func placeEnergy(_ item: Item, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed]) -> Placed {
        let scale: CGFloat = scene.size.width / 402
        let pieceOnLeft: Bool = !scene.skyIsTrailing
        let rim: CGFloat = scene.skyRect.isEmpty ? scene.skyCenter.x : (pieceOnLeft ? scene.skyRect.maxX : scene.skyRect.minX)
        let w: CGFloat = item.size.width, h: CGFloat = item.size.height
        let side: CGFloat = pieceOnLeft ? 1 : -1
        let x: CGFloat = pieceOnLeft ? rim + reach : rim - reach - w
        let centre: CGFloat = scene.skyCenter.y
        var y: CGFloat = centre
        var frame: CGRect = put(x, y - h / 2, item.size, scene)
        if meets(words(of: frame), figure) {
            // A tall figure near the middle: the note rises beside its piece, as far as the piece's shoulder.
            let wordsHeight: CGFloat = words(of: frame).height
            y = max(centre - 38 * scale, scene.figureTop - 6 - wordsHeight / 2)
            frame = put(x, y - h / 2, item.size, scene)
        }
        if !meets(words(of: frame), figure) {
            let leader = Leader(touch: CGPoint(x: rim, y: y), tail: CGPoint(x: rim + side * leaderLength, y: y))
            return finish(.energy, frame, pieceOnLeft ? .leading : .trailing, leader, scene, figure, placed)
        }
        // Still no room: above the piece when the verdict leaves 18 pt, else under it, the leader vertical.
        let top: CGFloat = scene.skyRect.isEmpty ? centre - 44 * scale : scene.skyRect.minY
        let bottom: CGFloat = scene.skyRect.isEmpty ? centre + 44 * scale : scene.skyRect.maxY
        let wordsHeight: CGFloat = words(of: CGRect(origin: .zero, size: item.size)).height
        let px: CGFloat = scene.skyCenter.x
        if top - 14 - wordsHeight >= scene.topLimit + 18 {
            let above: CGRect = put(px - w / 2, top - 14 - h + paddingY, item.size, scene)
            let leader = Leader(touch: CGPoint(x: px, y: top), tail: CGPoint(x: px, y: top - leaderLength))
            return finish(.energy, above, .leading, leader, scene, figure, placed)
        }
        let below: CGRect = put(px - w / 2, bottom + 14 - paddingY, item.size, scene)
        let leader = Leader(touch: CGPoint(x: px, y: bottom), tail: CGPoint(x: px, y: bottom + leaderLength))
        return finish(.energy, below, .leading, leader, scene, figure, placed)
    }

    /// Beside the head, on the side towards the middle, else on the other side, else above the head: the first of the three
    /// where every rule holds (the preferred side where none does). Beside it, the leader starts at the head's side and the words
    /// 22 pt from there, or further out where the figure's frames reach further at the words' height (a hand raised beside the
    /// head); above it, the words stand over the figure's highest reach and a vertical leader comes down to the head.
    private static func placeYou(_ item: Item, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed]) -> Placed {
        let towardsMiddleIsRight: Bool = scene.figureGround.x < scene.size.width / 2 + 1
        // Over the head: centred on the leader, else running away from the sky's piece, else towards it.
        let awayFromPiece: Alignment = scene.skyIsTrailing ? .trailing : .leading
        let candidates: [Placed] = [
            youBeside(item, scene, figure, placed, right: towardsMiddleIsRight),
            youBeside(item, scene, figure, placed, right: !towardsMiddleIsRight),
            youAbove(item, scene, figure, placed, running: nil),
            youAbove(item, scene, figure, placed, running: awayFromPiece),
            youAbove(item, scene, figure, placed, running: awayFromPiece == .leading ? .trailing : .leading),
        ]
        return candidates.first(where: \.isClear) ?? candidates[0]
    }

    private static func youBeside(_ item: Item, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed], right: Bool) -> Placed {
        let w: CGFloat = item.size.width, h: CGFloat = item.size.height
        let foot: CGPoint = scene.figureGround
        let reachOut: CGFloat = scene.figureHeight * (scene.seated ? 0.3 : 0.17)
        let top: CGFloat = foot.y - scene.figureHeight
        var level: CGFloat = top + scene.figureHeight * (scene.seated ? 0.2 : 0.12)
        // Never higher than 8 pt under the sky piece's box when on that piece's side.
        if right == scene.skyIsTrailing, !scene.skyRect.isEmpty {
            level = max(level, scene.skyRect.maxY + 8 + (h - 2 * paddingY) / 2)
        }
        let sx: CGFloat = foot.x + (right ? 1 : -1) * reachOut
        // The words beyond the figure at their own height.
        let band: CGRect = words(of: CGRect(x: 0, y: level - h / 2, width: w, height: h))
        let beyond: CGFloat? = figureEdge(figure, right: right, from: band.minY, to: band.maxY)
        let x: CGFloat = right
            ? max(sx + reach, (beyond ?? -.infinity) - paddingX)
            : min(sx - reach - w, (beyond ?? .infinity) + paddingX - w)
        let frame: CGRect = put(x, level - h / 2, item.size, scene)
        // The leader from the head's side to 6 pt short of the frame (16 pt long where the words stand at their nearest).
        let tail: CGFloat = right
            ? max(frame.minX - (reach - leaderLength), sx + leaderLength)
            : min(frame.maxX + (reach - leaderLength), sx - leaderLength)
        let leader = Leader(touch: CGPoint(x: sx, y: level), tail: CGPoint(x: tail, y: level))
        return finish(.you, frame, right ? .leading : .trailing, leader, scene, figure, placed)
    }

    /// Over the head: the words' foot 14 pt over the figure's highest reach, as Energy stands over its piece, and a leader from
    /// the head's top (seated, 0.8 of the standing height) up to them on the feet's line. `running` nil: the words centred on the
    /// leader; `.leading`: starting 12 pt left of it and running right; `.trailing`: ending 12 pt right of it.
    private static func youAbove(_ item: Item, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed], running: Alignment?) -> Placed {
        let w: CGFloat = item.size.width, h: CGFloat = item.size.height
        let foot: CGPoint = scene.figureGround
        let paintTop: CGFloat = scene.figureTop + figureClearance
        let x: CGFloat
        switch running {
        case nil: x = foot.x - w / 2
        case .leading?: x = foot.x - 12 - paddingX
        case .trailing?: x = foot.x + 12 + paddingX - w
        }
        let frame: CGRect = put(x, paintTop - 14 - h + paddingY, item.size, scene)
        let head: CGFloat = foot.y - scene.figureHeight * (scene.seated ? 0.8 : 1)
        let leader = Leader(touch: CGPoint(x: foot.x, y: max(head, paintTop)), tail: CGPoint(x: foot.x, y: paintTop - 14))
        return finish(.you, frame, running ?? .leading, leader, scene, figure, placed)
    }

    /// The point of the slope's line at `t` (0 at its low end, 1 at its high end).
    private static func line(_ scene: Scene, _ t: CGFloat) -> CGPoint {
        CGPoint(
            x: scene.groundStart.x + (scene.groundEnd.x - scene.groundStart.x) * t,
            y: scene.groundStart.y + (scene.groundEnd.y - scene.groundStart.y) * t
        )
    }

    /// Whether Recovery's note stands on the line's high half (the figure is on the lower half of its road).
    private static func recoveryOnHighHalf(_ scene: Scene) -> Bool { scene.figureU <= 0.5 }

    /// Under the slope's line on the half the figure is not on, its words running away from the figure; where that end has no
    /// clear place (the older man's cane, planted 0.6 of his height ahead of him), the other end.
    private static func placeRecovery(_ item: Item, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed]) -> Placed {
        let ends: [CGFloat] = recoveryOnHighHalf(scene) ? [0.84, 0.16] : [0.16, 0.84]
        let candidates: [Placed] = ends.map { t in
            let point: CGPoint = line(scene, t)
            let right: Bool = t > 0.5
            let frame: CGRect = put(right ? point.x - 10 : point.x + 10 - item.size.width, point.y + 20, item.size, scene)
            let leader = Leader(touch: CGPoint(x: point.x, y: point.y + 5), tail: CGPoint(x: point.x, y: point.y + 24))
            return finish(.recovery, frame, right ? .leading : .trailing, leader, scene, figure, placed)
        }
        return candidates.first(where: \.isClear) ?? candidates[0]
    }

    /// Under the feet, running away from Recovery (from the end it took), dropping below it where the two come within 6 pt.
    private static func placeRoad(_ item: Item, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed], recovery: Placed?) -> Placed {
        let foot: CGPoint = scene.figureGround
        let recoveryRight: Bool = recovery.map { $0.alignment == .leading } ?? recoveryOnHighHalf(scene)
        let x: CGFloat = recoveryRight ? foot.x + 10 - item.size.width : foot.x - 10
        var y: CGFloat = foot.y + 20
        var frame: CGRect = put(x, y, item.size, scene)
        if let recovery = recovery?.frame, frame.minX < recovery.maxX + 6, recovery.minX < frame.maxX + 6,
            abs(frame.minY - recovery.minY) < recovery.height - 6 {
            // Its words at least 6 pt under Recovery's, wherever Recovery stands (at the road's low end it is lower than the feet).
            let wordsTop: CGFloat = words(of: CGRect(origin: .zero, size: item.size)).minY
            y = max(y + recovery.height - 8, words(of: recovery).maxY + 6 - wordsTop)
            frame = put(x, y, item.size, scene)
        }
        let leader = Leader(touch: CGPoint(x: foot.x, y: foot.y + 5), tail: CGPoint(x: foot.x, y: frame.minY + paddingY))
        return finish(.road, frame, recoveryRight ? .trailing : .leading, leader, scene, figure, placed)
    }

    /// Wraps a place with whether every rule holds for it.
    private static func finish(
        _ kind: Kind, _ frame: CGRect, _ alignment: Alignment, _ leader: Leader, _ scene: Scene, _ figure: [CGRect], _ placed: [Placed]
    ) -> Placed {
        let ink: CGRect = words(of: frame)
        var clear: Bool = frame.minX >= margin - 0.01 && frame.maxX <= scene.size.width - margin + 0.01
        clear = clear && ink.minY >= scene.topLimit - 0.01 && ink.maxY <= scene.bottomLimit + 0.01
        if meets(ink, figure) { clear = false }
        if kind != .energy, !scene.skyRect.isEmpty, ink.intersects(scene.skyRect.insetBy(dx: 4, dy: 4)) { clear = false }
        for other in placed where ink.intersects(words(of: other.frame).insetBy(dx: -4, dy: -4)) { clear = false }
        return Placed(kind: kind, frame: frame, alignment: alignment, leader: leader, isClear: clear)
    }
}
