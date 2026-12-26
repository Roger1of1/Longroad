import Foundation
import SceneEngine

/// What a touch on the scene Home's picture lands on (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`,
/// section 3.3): the person, the Notebook's grabber, the hill or the sky's piece, or nothing (the open sky). Pure geometry in the
/// screen's points, so that the order and the size of the targets are checked on every slope and every screen off the Mac; the
/// host lays one clear layer over the picture and asks here.
///
/// In this order, so that a place two targets share belongs to the first:
/// - **the person**: the standing figure's rect and every place his frames reach in his posture (`SceneGeometry.figureZones`),
///   so that a hand, a cane or a foot under the line is his and not the hill's. With body age off he has no page and takes no
///   touch (`hasPerson`): the road he stands on answers;
/// - **the grabber**: its own target (`SceneNotebookHandle.Grabber.target`), which the host's button draws over the layer;
/// - **the hill**: from half a target above the ground line (`overTheLine`) down to the foot's card, across the whole picture and the
///   words under the grabber. The line is the road, and a finger aimed at a line lands on both sides of it. Where the card stands high
///   (a large text size), the hill still answers for a target's height above the card;
/// - **the sky**: the piece's rect; on a morning without an energy reading, with nothing painted there, the place it would have
///   (`SceneGeometry.skyPlace`): that page is where the person can say how they feel.
///
/// Each is at least `least` points wide and high.
public struct SceneTouchMap: Sendable, Equatable {

    /// What a touch lands on.
    public enum Target: Sendable, Hashable {
        case part(ScenePart)
        case grabber
    }

    /// The platform's least side of a target.
    public static let least: CGFloat = 44
    /// How far above the ground line the hill answers.
    public static let overTheLine: CGFloat = least / 2

    /// Where a touch is the person's; empty where he has no page.
    public let person: [CGRect]
    /// The grabber's target; `.zero` where no grabber stands.
    public let grabber: CGRect
    /// Where a touch is the sky's; nil in a picture that never has a piece of sky.
    public let sky: CGRect?
    /// The measured top of the foot's card, which ends the hill.
    public let footTop: CGFloat
    private let geometry: SceneGeometry

    public init(geometry: SceneGeometry, grabber: CGRect, footTop: CGFloat, hasPerson: Bool = true) {
        person = hasPerson ? [Self.widened(geometry.figureRect)] + geometry.figureZones : []
        self.grabber = grabber
        sky = geometry.skyPlace.isEmpty ? nil : Self.widened(geometry.skyPlace)
        self.footTop = footTop
        self.geometry = geometry
    }

    /// What a touch at `point` lands on; nil for the open sky.
    public func target(at point: CGPoint) -> Target? {
        if person.contains(where: { $0.contains(point) }) { return .part(.you) }
        if grabber.contains(point) { return .grabber }
        if point.y >= hillTop(at: point.x), point.y < footTop { return .part(.hill) }
        if let sky, sky.contains(point) { return .part(.sky) }
        return nil
    }

    /// Where the hill's target begins at `x`: over the ground line, and never less than a target's height over the foot's card.
    func hillTop(at x: CGFloat) -> CGFloat {
        min(geometry.groundY(at: x) - Self.overTheLine, footTop - Self.least)
    }

    /// `rect`, at least `least` points wide and high about its own middle.
    private static func widened(_ rect: CGRect) -> CGRect {
        let dx: CGFloat = max(least - rect.width, 0) / 2
        let dy: CGFloat = max(least - rect.height, 0) / 2
        return rect.insetBy(dx: -dx, dy: -dy)
    }
}
