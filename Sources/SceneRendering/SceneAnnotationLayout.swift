import Foundation

/// Where the scene Home's four annotations go (product v3, 13 November 2026): each names a part of the full-screen picture in
/// plain words and opens its page, so each sits against the part it names, on the side with room, inside the screen, clear of
/// the others, of the figure and of the sky's piece. Pure geometry in points (Foundation only, checked on Linux): the host reads
/// the picture's parts from `SceneGeometry` and gives the annotations' sizes.
///
/// - **Energy** beside the sky's piece, on its inner side (the side the figure is on), its middle level with the piece's.
/// - **You, today** beside the figure's head, on the side with more room.
/// - **Recovery** on the ground under the low end of the slope, at the left edge; **Day so far** under its high end, right-aligned
///   at the right edge, both a little under the ground line. A figure standing at either end of the road has its feet and the
///   seat's lowest frames there, so then the pair steps down below them where there is room.
/// - Where one meets another, the figure or the sky's piece, the annotation first drops its note line (`Item.compactSize`), then
///   wraps its value onto two lines (`Item.narrowSize`), then moves along its own axis in steps of its height and tries the other
///   side of its part; at the largest text sizes the ground pair stacks, "Day so far" under "Recovery". The result says `isClear`
///   when every rule holds; when nothing does, it is the first candidate (the preferred place), never nothing.
public enum SceneAnnotationLayout {

    /// The four annotations, in the order they are placed (and arrive on Home's opening).
    public enum Kind: String, Sendable, CaseIterable {
        case energy
        case you
        case recovery
        case road
    }

    /// One annotation to place: its size with the note line and without, and wrapped narrow.
    public struct Item: Sendable, Equatable {
        public let kind: Kind
        public let size: CGSize
        /// The size without its note line; the same as `size` when it has none.
        public let compactSize: CGSize
        /// The size with the value wrapped onto two lines and no note: narrower and taller; the same as `compactSize` when it cannot
        /// be wrapped.
        public let narrowSize: CGSize

        public init(kind: Kind, size: CGSize, compactSize: CGSize? = nil, narrowSize: CGSize? = nil) {
            self.kind = kind
            self.size = size
            self.compactSize = compactSize ?? size
            self.narrowSize = narrowSize ?? compactSize ?? size
        }
    }

    /// The picture's parts, in the screen's points (`SceneGeometry`).
    public struct Scene: Sendable, Equatable {
        public let size: CGSize
        public let groundStart: CGPoint
        public let groundEnd: CGPoint
        /// The figure's feet, the rect that holds it standing, and the narrower rect that holds its head and shoulders (where
        /// "You, today" sits beside it).
        public let figureGround: CGPoint
        public let figureRect: CGRect
        public let figureHeadRect: CGRect
        /// The sky's piece: the rect that holds it, its centre, and whether it is in the right half.
        public let skyRect: CGRect
        public let skyCenter: CGPoint
        public let skyIsTrailing: Bool
        /// The annotations stay below `topLimit` (the verdict's block above) and above `bottomLimit` (the actions strip).
        public let topLimit: CGFloat
        public let bottomLimit: CGFloat

        public init(
            size: CGSize, groundStart: CGPoint, groundEnd: CGPoint, figureGround: CGPoint, figureRect: CGRect, figureHeadRect: CGRect,
            skyRect: CGRect, skyCenter: CGPoint, skyIsTrailing: Bool, topLimit: CGFloat, bottomLimit: CGFloat
        ) {
            self.size = size
            self.groundStart = groundStart
            self.groundEnd = groundEnd
            self.figureGround = figureGround
            self.figureRect = figureRect
            self.figureHeadRect = figureHeadRect
            self.skyRect = skyRect
            self.skyCenter = skyCenter
            self.skyIsTrailing = skyIsTrailing
            self.topLimit = topLimit
            self.bottomLimit = bottomLimit
        }

        /// The scene of `geometry`; `topLimit` and `bottomLimit` as above (the host knows its verdict's block and its strip).
        public init(geometry: SceneGeometry, topLimit: CGFloat, bottomLimit: CGFloat) {
            let figure: CGRect = geometry.figureRect
            let headWidth: CGFloat = geometry.figureHeight * SceneAnnotationLayout.headWidthShare
            self.init(
                size: geometry.size, groundStart: geometry.groundStart, groundEnd: geometry.groundEnd, figureGround: geometry.figureGround,
                figureRect: figure,
                figureHeadRect: CGRect(x: figure.midX - headWidth / 2, y: figure.minY, width: headWidth, height: figure.height),
                skyRect: geometry.skyRect, skyCenter: geometry.skyCenter, skyIsTrailing: geometry.skyIsTrailing,
                topLimit: topLimit, bottomLimit: bottomLimit
            )
        }
    }

    /// Which way an annotation's text is aligned (toward the part it names).
    public enum Alignment: String, Sendable, Equatable {
        case leading
        case trailing
    }

    public struct Placed: Sendable, Equatable {
        public let kind: Kind
        public let frame: CGRect
        public let alignment: Alignment
        /// False: the note line is dropped to make room.
        public let showsNote: Bool
        /// True: the value is wrapped onto two lines (`Item.narrowSize`).
        public let isNarrow: Bool
        /// Every rule holds for this annotation (inside the screen, clear of the others, the figure and the sky's piece).
        public let isClear: Bool
    }

    /// The gap kept between an annotation and the part it names, and the margin to the screen's edges.
    public static let gap: CGFloat = 8
    public static let margin: CGFloat = 16
    /// What an annotation keeps clear of the others, the figure and the sky's piece.
    static let clearance: CGFloat = 4
    /// How far under the ground line the ground pair sits, and how far further when a figure stands at an end of the road (the ground
    /// seat's lowest frames reach 39 pt under it, `tools/figure-rig/app-probe` `check`).
    static let groundOffset: CGFloat = 14
    static let stepDown: CGFloat = 40
    /// How far the seat's lowest frames reach behind and ahead of the feet, as a multiple of the figure's height (app probe `check`).
    static let sinkBehind: CGFloat = 0.34
    static let sinkAhead: CGFloat = 0.52
    /// The width of the figure's head and shoulders as a share of its height: the grown-up's and the older man's, with the cane's hand.
    static let headWidthShare: CGFloat = 0.34

    /// Places `items` (any subset of the four, each at most once) on `scene`. The result is in the order of `items`.
    public static func place(_ items: [Item], on scene: Scene) -> [Placed] {
        var placed: [Placed] = []
        let find: (Kind) -> Item? = { kind in items.first { $0.kind == kind } }
        // The sky's annotation first (its place is fixed), the ground pair next, "You, today" last: it can move up or down.
        if let energy = find(.energy) {
            placed.append(placeBesidePart(energy, scene: scene, placed: placed, anchor: energyAnchor(scene)))
        }
        placed += placeGround(items.filter { $0.kind == .recovery || $0.kind == .road }, scene: scene, placed: placed)
        if let you = find(.you) {
            placed.append(placeBesidePart(you, scene: scene, placed: placed, anchor: youAnchor(scene)))
        }
        return items.compactMap { item in placed.first { $0.kind == item.kind } }
    }

    // MARK: - Energy and You: beside a part, on a side, moved along its height

    /// Where an annotation's near edge is, which way it reads and at what level.
    private struct Anchor {
        /// The x the annotation's near edge is held at: its trailing edge when it reads `trailing`, else its leading edge.
        let edge: CGFloat
        let alignment: Alignment
        /// The level the annotation sits at: its middle when `isMiddle`, else its top.
        let y: CGFloat
        let isMiddle: Bool
        /// The same on the other side of the part, when this side has no room.
        let opposite: (edge: CGFloat, alignment: Alignment)
        /// The rect the annotation must stay out of beside its part.
        let part: CGRect
    }

    private static func energyAnchor(_ scene: Scene) -> Anchor {
        let rect: CGRect = scene.skyRect.isEmpty ? CGRect(origin: scene.skyCenter, size: .zero) : scene.skyRect
        // Its inner side: the one the figure is on, where the picture's weight is balanced against the sky's piece.
        let left = (edge: rect.minX - gap, alignment: Alignment.trailing)
        let right = (edge: rect.maxX + gap, alignment: Alignment.leading)
        return scene.skyIsTrailing
            ? Anchor(edge: left.edge, alignment: left.alignment, y: scene.skyCenter.y, isMiddle: true, opposite: right, part: rect)
            : Anchor(edge: right.edge, alignment: right.alignment, y: scene.skyCenter.y, isMiddle: true, opposite: left, part: rect)
    }

    private static func youAnchor(_ scene: Scene) -> Anchor {
        let rect: CGRect = scene.figureHeadRect
        let leftRoom: CGFloat = rect.minX - margin
        let rightRoom: CGFloat = scene.size.width - margin - rect.maxX
        let left = (edge: rect.minX - gap, alignment: Alignment.trailing)
        let right = (edge: rect.maxX + gap, alignment: Alignment.leading)
        // Beside the head: a little under the top of the figure, and under the sky's annotation.
        let y: CGFloat = max(rect.minY + 0.11 * rect.height, scene.skyCenter.y + 64)
        return rightRoom >= leftRoom
            ? Anchor(edge: right.edge, alignment: right.alignment, y: y, isMiddle: false, opposite: left, part: rect)
            : Anchor(edge: left.edge, alignment: left.alignment, y: y, isMiddle: false, opposite: right, part: rect)
    }

    private static func placeBesidePart(_ item: Item, scene: Scene, placed: [Placed], anchor: Anchor) -> Placed {
        var first: Placed?
        /// Tries one place; the first clear one ends the search.
        func attempt(_ frame: CGRect, _ alignment: Alignment, _ variant: Variant) -> Placed? {
            let candidate = Placed(
                kind: item.kind, frame: frame, alignment: alignment, showsNote: variant.showsNote, isNarrow: variant.isNarrow,
                isClear: isClear(frame, item.kind, scene: scene, placed: placed)
            )
            if first == nil { first = candidate }
            return candidate.isClear ? candidate : nil
        }
        // In order of preference: level with the part on its side, with the note, without it and wrapped; then under the part
        // (Energy: where a tall body at the far end of a small screen leaves no room beside it); then moved along its height in
        // steps and on the other side of the part.
        let all: [Variant] = variants(of: item)
        for variant in all {
            let top: CGFloat = anchor.isMiddle ? anchor.y - variant.size.height / 2 : anchor.y
            let level: CGRect = framed(near: anchor.edge, alignment: anchor.alignment, top: top, size: variant.size, scene: scene)
            if let found = attempt(level, anchor.alignment, variant) { return found }
        }
        if item.kind == .energy {
            for variant in all {
                let near: CGFloat = anchor.alignment == .leading ? anchor.part.minX : anchor.part.maxX
                let under: CGRect = framed(
                    near: near, alignment: anchor.alignment, top: anchor.part.maxY + gap, size: variant.size, scene: scene
                )
                if let found = attempt(under, anchor.alignment, variant) { return found }
            }
        }
        for variant in all {
            let height: CGFloat = variant.size.height
            let top: CGFloat = anchor.isMiddle ? anchor.y - height / 2 : anchor.y
            let step: CGFloat = height + clearance
            for sidePick in 0..<2 {
                let near: (edge: CGFloat, alignment: Alignment) = sidePick == 0 ? (anchor.edge, anchor.alignment) : anchor.opposite
                for move in [1, -1, 2, -2, 3] as [CGFloat] {
                    let frame: CGRect = framed(near: near.edge, alignment: near.alignment, top: top + move * step, size: variant.size, scene: scene)
                    if let found = attempt(frame, near.alignment, variant) { return found }
                }
                if sidePick == 0 {
                    let other: CGRect = framed(near: anchor.opposite.edge, alignment: anchor.opposite.alignment, top: top, size: variant.size, scene: scene)
                    if let found = attempt(other, anchor.opposite.alignment, variant) { return found }
                }
            }
        }
        return first ?? Placed(kind: item.kind, frame: .zero, alignment: anchor.alignment, showsNote: false, isNarrow: false, isClear: false)
    }


    // MARK: - Recovery and Day so far: on the ground under the ends of the slope

    /// The ground pair is placed as one: a plan is a variant (note, no note, wrapped) for both, on a level (the pair's line a little
    /// under the ground line, or `stepDown` further below the feet and the seat's lowest frames), side by side or stacked.
    private static func placeGround(_ items: [Item], scene: Scene, placed: [Placed]) -> [Placed] {
        let level: CGFloat = scene.groundStart.y + groundOffset
        let recovery: Item? = items.first { $0.kind == .recovery }
        let road: Item? = items.first { $0.kind == .road }
        // The seat's lowest frames reach 0.33 of the figure's height behind its feet and 0.52 ahead, 39 pt under the line.
        let height: CGFloat = scene.figureRect.height
        let sink = CGRect(
            x: scene.figureGround.x - sinkBehind * height, y: scene.groundStart.y, width: (sinkBehind + sinkAhead) * height, height: 80
        )
        var overlaps = false
        if let recovery { overlaps = overlaps || sink.minX < margin + recovery.size.width + gap }
        if let road { overlaps = overlaps || sink.maxX > scene.size.width - margin - road.size.width - gap }
        let levels: [CGFloat] = overlaps ? [level + stepDown, level] : [level, level + stepDown]
        let depth: Int = max(recovery.map { variants(of: $0).count } ?? 1, road.map { variants(of: $0).count } ?? 1)
        var first: [Placed]?
        for step in 0..<depth {
            for stacked in [false, true] {
                for top in levels {
                    var result: [Placed] = []
                    var bottom: CGFloat = top
                    for item in [recovery, road].compactMap({ $0 }) {
                        let list: [Variant] = variants(of: item)
                        let variant: Variant = list[min(step, list.count - 1)]
                        let isRoad: Bool = item.kind == .road
                        let alignment: Alignment = isRoad ? .trailing : .leading
                        let edge: CGFloat = isRoad ? scene.size.width - margin : margin
                        let y: CGFloat = stacked && isRoad && recovery != nil ? bottom + 2 * clearance : top
                        let frame: CGRect = framed(near: edge, alignment: alignment, top: y, size: variant.size, scene: scene)
                        bottom = frame.maxY
                        let clear: Bool = isClear(frame, item.kind, scene: scene, placed: placed + result)
                        result.append(Placed(
                            kind: item.kind, frame: frame, alignment: alignment, showsNote: variant.showsNote, isNarrow: variant.isNarrow,
                            isClear: clear
                        ))
                    }
                    if first == nil { first = result }
                    if result.allSatisfy({ $0.isClear }) { return result }
                }
            }
        }
        return first ?? []
    }


    // MARK: - Shared

    private struct Variant {
        let size: CGSize
        let showsNote: Bool
        let isNarrow: Bool
    }

    /// The annotation with its note line, then without it, then with its value wrapped, each only when it differs from the one before.
    private static func variants(of item: Item) -> [Variant] {
        var result: [Variant] = [Variant(size: item.size, showsNote: true, isNarrow: false)]
        if item.compactSize != item.size {
            result.append(Variant(size: item.compactSize, showsNote: false, isNarrow: false))
        }
        if item.narrowSize != item.compactSize {
            result.append(Variant(size: item.narrowSize, showsNote: false, isNarrow: true))
        }
        return result
    }

    /// The frame of `size` with its near edge at `near` (its trailing edge for `trailing` text), clamped inside the margins.
    private static func framed(near: CGFloat, alignment: Alignment, top: CGFloat, size: CGSize, scene: Scene) -> CGRect {
        let width: CGFloat = min(size.width, max(scene.size.width - 2 * margin, 0))
        let x: CGFloat = alignment == .trailing ? near - width : near
        let clamped: CGFloat = min(max(x, margin), max(scene.size.width - margin - width, margin))
        return CGRect(x: clamped, y: top, width: width, height: size.height)
    }

    /// Inside the screen's margins and between the limits, clear of the figure (its head and shoulders for "You, today", which sits
    /// beside them) and the sky's piece, and of every other annotation.
    private static func isClear(_ frame: CGRect, _ kind: Kind, scene: Scene, placed: [Placed]) -> Bool {
        guard frame.minX >= margin - 0.01, frame.maxX <= scene.size.width - margin + 0.01,
              frame.minY >= scene.topLimit - 0.01, frame.maxY <= scene.bottomLimit + 0.01 else { return false }
        let slack: CGFloat = -clearance
        let figure: CGRect = kind == .you ? scene.figureHeadRect : scene.figureRect
        if frame.intersects(figure.insetBy(dx: slack, dy: slack)) { return false }
        if !scene.skyRect.isEmpty, frame.intersects(scene.skyRect.insetBy(dx: slack, dy: slack)) { return false }
        for other in placed where frame.intersects(other.frame.insetBy(dx: slack, dy: slack)) { return false }
        return true
    }
}
