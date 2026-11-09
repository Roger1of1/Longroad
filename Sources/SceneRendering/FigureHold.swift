import Foundation

/// When the app screen's moving figure may stop drawing: the frame just posed is the frame at every later time while the request
/// stays the same apart from its time. One rule for both paths (the integration review's F5, 8 November 2026): the `Canvas`
/// clock holds such a frame (`SceneAnimationClock` through `WatercolorFigureLayer`, `SceneAnimationHold`), and the Metal path's
/// display link pauses on it (`FigureMetalPlayer`, through `FigureMetalScene`). It has two parts:
/// - **The pose settles** (`settled`): the pose source says so (`FigurePoseSource.isSettled(_:)`; `RigPoseSource` reads the same
///   rule with each mesh frame, `FigureMeshPose.holds`): the drawn pose, or a posture's clips or a DEBUG preview stopped at their
///   freeze, with no posture change under way.
/// - **The figure does not travel** (`travels(showsGround:travel:at:)`): no walking segment still moves it along the ground line at
///   or after the frame's date. A family without a ground line (the circular widget's) never travels.
///
/// What starts the frames again is each path's own: the `Canvas` clock compares the request without its time and the segment;
/// the Metal view compares its whole scene (the same, plus where its layer goes, which a held `Canvas` frame redraws for nothing).
/// Pure, so it is checked off the Mac (`tools/figure-rig/app-probe/run.sh check`) as well as in SceneRenderingTests.
enum FigureHold {
    /// Whether a walking segment still moves the figure along the ground at or after `date` (`SceneFocusTimer.Travel.moves(after:)`):
    /// only where the family shows a ground line.
    static func travels(showsGround: Bool, travel: SceneFocusTimer.Travel?, at date: Date) -> Bool {
        showsGround && (travel?.moves(after: date) ?? false)
    }

    /// Whether the frame posed at `date` may be held: the figure does not travel, and its pose settles (`settled` is asked only
    /// then: the `Canvas` path asks its pose source for it, which takes a lock).
    static func mayStop(settled: @autoclosure () -> Bool, showsGround: Bool, travel: SceneFocusTimer.Travel?, at date: Date) -> Bool {
        !travels(showsGround: showsGround, travel: travel, at: date) && settled()
    }
}
