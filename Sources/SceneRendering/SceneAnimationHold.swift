import Foundation

/// When the app screen's clock (`SceneAnimationClock`) stops drawing a picture in which nothing moves.
///
/// A frame settles when its pose stays the same at every later time while its subject stays the same. The subject is what the
/// figure is asked to show, without the time: posture, body, spirit, slope, a session's end, a preview, a travelling segment. The
/// pose source decides whether a pose settles (`FigurePoseSource.isSettled(_:)`: the drawn pose, with no posture change under way
/// and no actions). The figure layer adds one condition: the figure is not travelling. After a settled frame the clock holds that
/// frame on screen and draws nothing. The figure's `Canvas` and the picture that holds it (`WashFrame` on Home) are then not
/// redrawn or composited 30 times a second. Before this, a drawn posture (reading or standing, the PSD's own pose) was.
///
/// A hold ends in one of two ways:
/// - **The subject changes.** The clock draws again. The first frame says it follows a held picture (`resumes(_:)`), so the pose
///   source takes that picture as shown until this frame. A posture change then blends from it, as it did when frames came every
///   1/30 s.
/// - **The picture goes out of sight.** These are the clock's other pauses: the app is not active, a sheet covers Home, or the
///   figure is scrolled away. The hold is released (`release()`), the clock pauses as it always did, and the frames after the
///   pause start afresh.
///
/// So every frame the clock draws is the frame it drew before the hold existed. The only frames left out are those identical to
/// the frame on screen (`SceneAnimationHoldTests`; `tools/figure-rig/app-probe/run.sh check` runs the same replay off the Mac).
/// Pure, so it is tested without SwiftUI; the clock keeps one in its state and calls it in the order the replay does.
struct SceneAnimationHold<Subject: Equatable>: Equatable {

    /// The settled frame on screen.
    struct Held: Equatable {
        /// What the frame showed.
        let subject: Subject
        /// The date the frame was posed at.
        let date: Date
    }

    /// The frame held on screen, or nil while the clock draws.
    private(set) var held: Held?

    init() {}

    /// The date of the held frame while the clock holds `subject`; nil when the clock must draw: nothing is held, or what is held
    /// shows something else.
    func heldDate(for subject: Subject) -> Date? {
        guard let held, held.subject == subject else { return nil }
        return held.date
    }

    /// Whether a frame drawn now for `subject` follows a picture that the clock held on screen until now. A frame for another
    /// subject comes after the hold ends. Such a frame takes over from a picture that stayed in sight, so the pose source counts
    /// that picture as shown until this frame (`FigurePoseRequest.resumesHold`).
    func resumes(_ subject: Subject) -> Bool {
        guard let held else { return false }
        return held.subject != subject
    }

    /// After the clock drew a frame posed at `date`. `settled` is the frame's subject when its pose stays as it is, so the clock
    /// holds that frame. It is nil when something moves, and the clock draws on.
    mutating func drew(settled subject: Subject?, at date: Date) {
        held = subject.map { Held(subject: $0, date: date) }
    }

    /// The picture went out of sight. The hold ends, and the next frame is drawn afresh.
    mutating func release() {
        held = nil
    }
}
