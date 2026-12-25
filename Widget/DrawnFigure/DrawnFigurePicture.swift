#if LONGROAD_FREE
import Foundation
import SceneEngine
import SceneRendering
import VitalsCore
import WidgetCore

/// What one entry of the drawn widget shows of him, worked out once for its view (25 December 2026, D-UI-25,
/// `docs/plans/2026-12-24-clear-first-minute.md`, section 3.8.4): his clip moving, or one frame of it held still in the same place.
///
/// **One rule for every still.** Reduce Motion, Always-On, "Moving widget" turned off, a cold timeline's first second, a clip the bundle
/// cannot play: each shows a frame of the clip itself in the light picture the clip plays in, under the same words. Until that day all
/// but the first second drew another widget, the painted scene with a caption, a focus button and a tester's line. Where that frame
/// cannot be drawn, the child's painted still stands in its place (`DrawnFigureArt.stillMotion`; the older bodies have none); where
/// that cannot be read either, `motion` is nil and the painted scene stands in, still under the same words (`HomeSceneView`).
///
/// Which clip: a drawn pack where the table holds one for the day's age and state (28 November 2026, `DrawnFigurePlays`; in the
/// Internal build the one picked in Settings before it), a cycle among them since 2 December 2026, else the child's drawing with its
/// own sequence or loop. Only the clip about to play is asked for its fonts (23 November 2026).
@MainActor
struct DrawnFigurePicture {
    /// Him in the light picture: his clip moving, or a still in its place. Nil: the painted scene stands in.
    let motion: SceneDrawnFigure.Motion?
    /// The child's painted still for the painted scene that stands in; nil: the scene's own figure.
    let painted: SceneDrawnFigure?
    /// Whose clip it is: the pool of shadow under it is this body's.
    let age: FigureAgeLevel
    /// What is drawn, and where it is a still, why.
    let decision: DrawnFigureMotion.Decision
    /// The still is a frame of the clip itself.
    let isClipFrame: Bool
    /// The drawing and the play it was chosen from (the tester's words name what is missing).
    let drawing: DrawnFigureDrawing
    let play: DrawnFigurePlay?
    /// The play was picked in the Internal build's Settings, not by the day.
    let isPicked: Bool

    /// The clip moves.
    var isMoving: Bool { decision.plays && motion != nil }

    init(entry: DrawnFigureEntry, environment: DrawnFigureMotion.Environment) {
        let date: Date = entry.scene.date
        let parameters: SceneParameters = entry.scene.content.parameters
        let drawing = DrawnFigureDrawing(parameters: parameters)
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        let picked: DrawnFigurePack? = DrawnFigureClipPreviewSwitch.chosen
        #else
        let picked: DrawnFigurePack? = nil
        #endif
        let play: DrawnFigurePlay? = DrawnFigureArt.play(
            parameters: parameters, age: WidgetStoreAccess.figureAge(for: parameters, at: date), chosen: picked
        )
        self.drawing = drawing
        self.play = play
        self.age = play?.pack.age ?? .child
        self.isPicked = play != nil && play?.pack == picked

        let wanted: DrawnFigureMotion.Decision = Self.wanted(play: play, drawing: drawing, environment: environment)
        if entry.startsStill, wanted.plays,
           let first = Self.still(play: play, drawing: drawing, at: DrawnFigureTimeline.firstFrameDate(entry: date, movesAt: entry.movesAt)) {
            // A cold timeline's first second, the placeholder and the gallery: the frame the moving entry starts on, so the move begins
            // with no visible switch (27 November 2026, `DrawnFigureStartFrame`).
            motion = first.motion
            isClipFrame = first.isClipFrame
            decision = .still(.startingUp)
        } else {
            let resolved: DrawnFigureMotion.Decision = wanted.plays ? Self.resolved(wanted, play: play, drawing: drawing) : wanted
            let moving: SceneDrawnFigure.Motion? = DrawnFigureArt.motion(for: resolved, date: date)
            let held = moving == nil
                ? Self.still(play: play, drawing: drawing, at: DrawnFigureTimeline.heldFrameDate(entry: date)) : nil
            motion = moving ?? held?.motion
            isClipFrame = held?.isClipFrame ?? false
            decision = resolved
        }
        painted = motion == nil && age == .child ? DrawnFigureArt.figure(for: parameters) : nil
    }

    /// What the widget would like to draw: the clip, or a still the environment asks for (`DrawnFigureMotion.environmentStill`).
    private static func wanted(
        play: DrawnFigurePlay?, drawing: DrawnFigureDrawing, environment: DrawnFigureMotion.Environment
    ) -> DrawnFigureMotion.Decision {
        guard let play else { return DrawnFigureMotion.decide(drawing: drawing, environment: environment) }
        return DrawnFigureMotion.decide(play: play, environment: environment)
    }

    /// What the bundle can play of it: a pack, a cycle, or a drawing's sequence, and its loop only where the sequence cannot play.
    private static func resolved(
        _ wanted: DrawnFigureMotion.Decision, play: DrawnFigurePlay?, drawing: DrawnFigureDrawing
    ) -> DrawnFigureMotion.Decision {
        guard let play else {
            let sequence: DrawnFigureMotion.Availability = drawing.sequence.map { DrawnFigureArt.availability($0) } ?? .notInTable
            let loop: DrawnFigureMotion.Availability = sequence == .ready ? .ready : DrawnFigureArt.availability(drawing.loop)
            return DrawnFigureMotion.resolve(wanted, drawing: drawing, sequence: sequence, loop: loop)
        }
        let availability: DrawnFigureMotion.Availability = DrawnFigureArt.availability(play)
        return play.isCycle
            ? DrawnFigureMotion.resolve(wanted, cycleAvailability: availability)
            : DrawnFigureMotion.resolve(wanted, packAvailability: availability)
    }

    /// The still in the clip's place: the clip's frame due at `date`, one glyph of one font and no timers; else the child's painted
    /// still. Nil for an older body whose frame cannot be drawn.
    private static func still(
        play: DrawnFigurePlay?, drawing: DrawnFigureDrawing, at date: Date
    ) -> (motion: SceneDrawnFigure.Motion, isClipFrame: Bool)? {
        let frame: SceneDrawnFigure.Motion? = if let play {
            DrawnFigureArt.firstFrameMotion(play, at: date)
        } else {
            DrawnFigureArt.firstFrameMotion(drawing, at: date)
        }
        if let frame { return (frame, true) }
        guard (play?.pack.age ?? .child) == .child, let painted = DrawnFigureArt.stillMotion(drawing) else { return nil }
        return (painted, false)
    }
}
#endif
