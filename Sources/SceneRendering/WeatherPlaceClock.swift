import SwiftUI

/// Holds the side the sky's piece is on and hands `content` the blend between the weather place and its mirror image
/// (`WeatherPlaceDissolve`). At rest `content` is a plain view of the side, with no timeline under it. When the side changes on
/// the app screen the clock runs for the dissolve's 1.6 s and then stops.
///
/// It runs inside the picture's frame-rate policy (`SceneEnergy.frameRate`): frames come at most 30 a second (the owner's cap, the
/// same constant the figure's clock uses), 15 under Low Power Mode or when seriously hot, and at critical heat, with Reduce
/// Motion, in a widget and under a host's pause (a full-height sheet over Home) there is no dissolve: the piece is at its new
/// place at once. The schedule ends with the dissolve (its last frame is the end itself), so nothing is redrawn after it.
struct WeatherPlaceClock<Content: View>: View {
    /// The side the piece belongs on now (`PlaceholderLayout.weatherPlace(figureAt:)`'s).
    let side: Double
    /// Whether the change may be shown as a dissolve (`SceneRenderContext.animatesLimbs`: false for widgets, Reduce Motion, a
    /// still, critical heat).
    let animates: Bool
    @ViewBuilder let content: (Double) -> Content

    @Environment(\.sceneEnergy) private var energy
    @Environment(\.sceneAnimationPaused) private var hostPaused
    @State private var dissolve: WeatherPlaceDissolve

    init(side: Double, animates: Bool, @ViewBuilder content: @escaping (Double) -> Content) {
        self.side = side
        self.animates = animates
        self.content = content
        _dissolve = State(initialValue: WeatherPlaceDissolve(side: side))
    }

    var body: some View {
        let target: Double = side < 0 ? -1 : 1
        Group {
            if target == dissolve.target, !dissolve.isMoving(at: Date()) {
                content(target)
            } else if target == dissolve.target, let interval = energy.frameRate.minimumInterval {
                TimelineView(WeatherPlaceSchedule(dissolve: dissolve, interval: interval)) { timeline in
                    content(dissolve.blend(at: timeline.date))
                }
            } else {
                // The change has just arrived (`onChange` below starts the dissolve): the old place, for this one frame.
                content(dissolve.blend(at: Date()))
            }
        }
        .onChange(of: target) { _, now in
            dissolve.retarget(to: now, at: Date(), animated: animates && !hostPaused && energy.frameRate.animates)
        }
    }
}

/// The frames of a dissolve, for `TimelineView`: `WeatherPlaceDissolve.frames`, ending with the dissolve itself.
struct WeatherPlaceSchedule: TimelineSchedule {
    let dissolve: WeatherPlaceDissolve
    let interval: TimeInterval

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> [Date] {
        dissolve.frames(from: startDate, interval: interval)
    }
}
