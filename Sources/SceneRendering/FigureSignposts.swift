import Foundation
#if canImport(os)
import os
#endif

/// The `Canvas` path's signposts for Instruments, on SceneRendering's signposter (`SceneRenderingSignposts.figure`: subsystem
/// `com.longroad.app`, category `figure`, research BG-1's one file per subsystem). They are in every build and cost a check of a
/// flag while nothing records (3 November 2026; the animation review's gap 2, "no signposts"). The names are the ones
/// `tools/figure-rig/measure-device.sh` summarises; the Metal path marks `pose` and `encode` on the same signposter:
///
/// | Name | Kind | Around |
/// |---|---|---|
/// | `pose` | interval, message: the posture | the pose source's work for one moving frame (`WatercolorFigureLayer`) |
/// | `draw` | interval | the figure's `Canvas` drawing one frame's strips (`WatercolorFigure`); the render server's work is not in it |
/// | `hand-over` | interval | finding the stretch's hand-over (`RigPoseSource.Handover.find`), off the main thread on a walk's first frame |
/// | `held` | interval | the clock holding a frame because nothing moves (`SceneAnimationHold`) |
/// | `paused` | interval | the clock paused: the app not active, a sheet over Home, the figure scrolled away, or critically hot |
/// | `rate` | event, message: `30 fps`, `15 fps` or `still` | the clock's frame rate when it appears and when it changes (`SceneEnergy`) |
///
/// Off Apple's platforms (the Linux probe, which builds `RigPoseSource`) every call is the work alone.
enum FigureSignposts {

    /// `body`, inside a `pose` interval whose message is `posture`.
    static func pose<T>(_ posture: String, _ body: () throws -> T) rethrows -> T {
        #if canImport(os)
        return try SceneRenderingSignposts.figure.withIntervalSignpost("pose", id: .exclusive, "\(posture, privacy: .public)", around: body)
        #else
        return try body()
        #endif
    }

    /// `body`, inside a `draw` interval.
    static func draw<T>(_ body: () throws -> T) rethrows -> T {
        #if canImport(os)
        return try SceneRenderingSignposts.figure.withIntervalSignpost("draw", id: .exclusive, around: body)
        #else
        return try body()
        #endif
    }

    /// `body`, inside a `hand-over` interval with an id of its own: two hand-overs may be found at once.
    static func handover<T>(_ body: () throws -> T) rethrows -> T {
        #if canImport(os)
        let signposter: OSSignposter = SceneRenderingSignposts.figure
        return try signposter.withIntervalSignpost("hand-over", id: signposter.makeSignpostID(), around: body)
        #else
        return try body()
        #endif
    }

    /// A `rate` event: the clock's frame rate.
    static func rate(_ rate: SceneEnergy.FrameRate) {
        #if canImport(os)
        let text: String = switch rate {
        case .full: "30 fps"
        case .reduced: "15 fps"
        case .still: "still"
        }
        SceneRenderingSignposts.figure.emitEvent("rate", "\(text, privacy: .public)")
        #endif
    }

    /// An interval that spans several view updates (`held`, `paused`): begun once, ended once.
    @MainActor
    final class Interval {
        private let name: StaticString
        #if canImport(os)
        private var state: OSSignpostIntervalState?
        #endif

        init(_ name: StaticString) {
            self.name = name
        }

        /// Begins the interval unless it is already open.
        func begin() {
            #if canImport(os)
            guard state == nil else { return }
            let signposter: OSSignposter = SceneRenderingSignposts.figure
            state = signposter.beginInterval(name, id: signposter.makeSignpostID())
            #endif
        }

        /// Ends the interval if it is open.
        func end() {
            #if canImport(os)
            guard let open = state else { return }
            SceneRenderingSignposts.figure.endInterval(name, open)
            state = nil
            #endif
        }

        /// Begins or ends it.
        func set(_ open: Bool) {
            if open { begin() } else { end() }
        }
    }
}
