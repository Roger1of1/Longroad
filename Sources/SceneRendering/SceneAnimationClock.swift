import CoreGraphics
import SwiftUI

/// The app screen's animation clock (ruling R-P6-6), on which both figure layers draw their moving figure:
/// `TimelineView(.animation)` at 30 frames a second at most (`SceneRenderingConstants.Animation.minimumFrameInterval`, Roger's
/// cap), each frame's date handed to `content`.
///
/// It holds the last frame drawn while the figure cannot be seen, and goes on from the clock's time when it can: the rig and a
/// walking segment's travel follow the clock, so the figure is where it would have walked to. The walk draws about 184 strips a
/// frame (D-UI-16; the figure-animation handoff, backlog item 1, its cost). It holds
/// - while the app is not active (`scenePhase`: in the background, in the app switcher, under Control Center);
/// - while the host hides the picture (`sceneAnimationPaused`: Home under a full-height sheet);
/// - while `reach`, where the figure can draw, lies wholly outside where the scroll view that holds the picture shows its content
///   (Home scrolled down to its Notes; `SceneViewport`). Any overlap keeps it running, so a picture in sight looks the same.
///
/// It also stops while nothing moves (3 November 2026). After a frame that `settles` says stays as it is while `subject` does
/// (the drawn pose, which no posture of the bundled manifest draws since 9 November 2026; a DEBUG preview past its freeze),
/// the clock holds that frame on screen and draws nothing. It draws again
/// when `subject` changes (`SceneAnimationHold`). While it holds, `content` is a plain view of the held frame
/// (`SceneAnimationFrame.isHeld`) with no timeline under it. When frames are needed again, a new timeline starts from the
/// current time. The first frame after a hold says so (`SceneAnimationFrame.resumesHold`).
///
/// Its rate follows the device's power and heat (`sceneEnergy`, `SceneEnergy.frameRate`): 30 frames a second, 15 under Low
/// Power Mode or when seriously hot. Critically hot, the context has already turned the animation off (the still); the clock
/// would hold if it were asked.
struct SceneAnimationClock<Subject: Equatable, Content: View>: View {
    typealias Frame = SceneAnimationFrame

    /// Where the figure can draw, in this view's coordinates: a figure layer fills its scene, so these are the layout's.
    let reach: CGRect
    /// What the frames show, without the time: the clock may hold while this stays the same.
    let subject: Subject
    /// Whether the frame just made by `content` for a date stays as it is while `subject` does. It is asked after `content`.
    let settles: (Date) -> Bool
    @ViewBuilder let content: (Frame) -> Content

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.sceneAnimationPaused) private var hostPaused
    @Environment(\.sceneEnergy) private var energy
    /// Some of `reach` lies where the scroll view shows its content, or there is no scroll view.
    @State private var inViewport = true
    /// The settled frame the clock holds on screen.
    @State private var hold = SceneAnimationHold<Subject>()
    /// The signposts of the holds and the pauses (`FigureSignposts`).
    @State private var heldSignpost = FigureSignposts.Interval("held")
    @State private var pausedSignpost = FigureSignposts.Interval("paused")

    init(reach: CGRect, holding subject: Subject, settles: @escaping (Date) -> Bool, @ViewBuilder content: @escaping (Frame) -> Content) {
        self.reach = reach
        self.subject = subject
        self.settles = settles
        self.content = content
    }

    var body: some View {
        let reach: CGRect = reach
        let paused: Bool = isPaused
        let held: Date? = hold.heldDate(for: subject)
        Group {
            if let date = held {
                content(Frame(date: date, isHeld: true, resumesHold: false))
            } else {
                timeline(paused: paused)
            }
        }
        .onGeometryChange(for: Bool.self) { proxy in
            let viewport: CGRect? = SceneViewport.viewport(
                scrollBounds: proxy.bounds(of: .scrollView), windowTop: -proxy.frame(in: .global).minY
            )
            return SceneViewport.shows(reach, in: viewport)
        } action: { shows in
            inViewport = shows
        }
        .onChange(of: paused, initial: true) { _, now in
            // Out of sight: the hold ends, so the frames after the pause start afresh, as they did before the hold.
            if now { hold.release() }
            pausedSignpost.set(now)
        }
        .onChange(of: held != nil, initial: true) { _, now in
            heldSignpost.set(now)
        }
        .onChange(of: energy.frameRate, initial: true) { _, rate in
            FigureSignposts.rate(rate)
        }
        .onDisappear {
            heldSignpost.end()
            pausedSignpost.end()
        }
    }

    /// The frames: each asks `content`, then `settles`; a settled frame starts the hold.
    private func timeline(paused: Bool) -> some View {
        let subject: Subject = subject
        let resumes: Bool = hold.resumes(subject)
        let interval: Double = energy.frameRate.minimumInterval ?? SceneRenderingConstants.Animation.minimumFrameInterval
        return TimelineView(.animation(minimumInterval: interval, paused: paused)) { timeline in
            let date: Date = timeline.date
            let drawn: Content = content(Frame(date: date, isHeld: false, resumesHold: resumes))
            // Asked after `content` posed the frame; out of sight nothing is held.
            let settled: Subject? = !paused && settles(date) ? subject : nil
            drawn.onChange(of: settled, initial: true) { _, value in
                hold.drew(settled: value, at: date)
            }
        }
    }

    private var isPaused: Bool {
        scenePhase != .active || hostPaused || !inViewport || !energy.frameRate.animates
    }
}

/// One frame `SceneAnimationClock` asks its content for.
struct SceneAnimationFrame {
    /// The date the frame is posed at.
    let date: Date
    /// The held frame drawn again (a new layout, a new theme), not a tick of the clock.
    let isHeld: Bool
    /// The first frame after a hold: the picture held until now stayed on screen.
    let resumesHold: Bool
}

extension SceneAnimationClock where Subject == Bool {
    /// A clock that never holds: every frame moves (the placeholder's figure breathes, reads and walks in every posture).
    init(reach: CGRect, @ViewBuilder content: @escaping (Date) -> Content) {
        self.init(reach: reach, holding: false, settles: { _ in false }) { frame in content(frame.date) }
    }
}
