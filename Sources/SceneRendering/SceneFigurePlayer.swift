import Foundation
import Synchronization

/// What one picture's drawn figure is doing: its playhead, its glance and its changes of posture, and so how far the road has gone
/// under him (25 December 2026). Every picture has its own, so that two of them on screen at once (a page's header over the waiting
/// Home, one sample day dissolving into the next) do not cut into each other's clips or move each other's road; the frames they
/// draw are shared (`SceneFigureFrames`).
///
/// `WatercolorSceneView` keeps one as long as its picture lives. A host that rebuilds its picture in place (`SceneHomePicture`,
/// whose schedule starts anew with the day's) keeps one itself and hands it in (`sceneFigurePlayer`), and the road goes on.
public final class SceneFigurePlayer: Sendable {
    let play = Mutex(SceneFigurePlay())

    public init() {}

    /// Where along the road he stood when the picture first asked: `position` then, and that place ever after.
    func began(at position: Double) -> Double {
        play.withLock { $0.began(at: position) }
    }
}

/// A `SceneFigurePlayer`'s state: pure and deterministic, the same requests at the same times play the same drawings.
struct SceneFigurePlay: Sendable, Equatable {
    /// What to draw at a moment.
    struct Moment: Sendable, Equatable {
        let shot: SceneFramePlayhead.Shot
        /// The first frames of what starts within `prefetch` seconds, to be decoded ahead.
        let coming: [SceneFramePlayhead.Frame]
    }

    /// How soon before a move or a transition starts its first frames are decoded (seconds).
    static let prefetch: TimeInterval = 0.5

    private var playhead = SceneFramePlayhead()
    private var glances = SceneIdleGlances()
    private var changes = SceneFrameChanges()
    private var start: Double?

    /// How far the road has gone back under him since the picture began, in the clips' pixels.
    var travelled: Double { playhead.travelled }

    /// `SceneFigurePlayer.began(at:)`.
    mutating func began(at position: Double) -> Double {
        let place: Double = start ?? position
        start = place
        return place
    }

    /// The day's state plays `clip` of `clips` at `time`: an idle state with drawn moves (`cell`) rests on it and plays its moves from
    /// each glance on, a change of posture plays its drawn transition where there is one (`SceneFrameChanges`), cut in and out on
    /// `level` ground and dissolved on a slope (there the transition and the pose it joins stand differently); none while he
    /// `travels` (a focus walk moves the figure along the road). Nil where the table has no such clip.
    mutating func show(
        _ clip: String, moves cell: SceneIdleCell?, of clips: [String: SceneFrameTable.Clip], at time: TimeInterval, level: Bool,
        travels: Bool
    ) -> Moment? {
        let loop: (String) -> SceneFramePlayhead.Reel? = { name in
            clips[name].map { .loop(name, fps: $0.fps, count: $0.frames.count, road: $0.road) }
        }
        guard var reel = loop(clip) else { return nil }
        var coming: [SceneFramePlayhead.Frame] = []
        let showing: SceneFrameChanges.Showing = changes.show(
            clip, at: time, notBefore: playhead.busyUntil ?? -Double.infinity, travels: travels,
            shape: { name in clips[name].map { (fps: $0.fps, count: $0.frames.count) } }
        )
        switch showing {
        case .settled:
            if let cell {
                let moving: (now: SceneIdleTimeline.Play?, next: SceneIdleTimeline.Play?) = glances.play(cell, at: time)
                // A move plays where he stands, so it moves no road (the child's stretch is the standing middle of a walk's clip).
                if let now = moving.now { reel = .run(now) }
                if let next = moving.next, next.start - time <= Self.prefetch, let first = next.frames.first {
                    coming.append(SceneFramePlayhead.Frame(clip: next.clip, index: first))
                }
            } else {
                glances.leave()
            }
        case .holding(let held):
            glances.leave()
            if let holding = loop(held) { reel = holding }
        case .playing(let play):
            glances.leave()
            reel = .transition(play, cuts: level, road: clips[play.clip]?.road ?? [])
        }
        if showing != .settled, let next = changes.upcoming(after: time), next.start - time <= Self.prefetch,
           let first = next.frames.first {
            coming.append(SceneFramePlayhead.Frame(clip: next.clip, index: first))
        }
        return Moment(shot: playhead.advance(reel, at: time), coming: coming)
    }
}
