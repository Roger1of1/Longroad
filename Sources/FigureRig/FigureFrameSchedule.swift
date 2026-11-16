import Foundation

/// Which drawing of a bank (`FigureFrameBank`) to show for what the stage is doing (D-UI-21's prototype, 16 November 2026), or nil:
/// the bank has nothing for that moment and the rig draws the figure.
///
/// - **A clip plays** (`Moment.clip`): the bank's clip that stands for it, at the clip's own time, when that time lies in the
///   clip's span; nil before or after it.
/// - **A hold is on** (`Moment.hold`): the bank's looping clip that stands for it, by how long the hold has been on, round and
///   round its span.
///
/// Drawings are held, never blended. Every time is read in whole display frames (30 a second, Roger's cap): a clip's own time by
/// `FigureFrameBank.frame(_:)` (frame k on the k-th tick after it started), a hold's seconds and the manifest's times by
/// `FigureFrameBank.frames(_:)`. A clip at 15 drawings a second shows each drawing for exactly two frames, one at 10 for exactly
/// three, counted from the clip's own start, so a stage advanced on its 1/30 s grid (`FigureActionStage.tick`) turns a drawing over
/// on the same tick every time. Pose to pose, a drawing shows from the frame its time stands for until the next drawing's.
///
/// Pure: the same bank and moment give the same drawing. `FigureFramePlayhead` follows a stage from frame to frame and makes the
/// hand-overs (from the rig to the drawings, between clips, back to the rig) fall on drawing boundaries.
public struct FigureFrameSchedule: Sendable, Equatable {

    /// One drawing of the bank: the clip's index in `FigureFrameBank.clips` and the drawing's in that clip's `drawings`.
    public struct Drawing: Sendable, Hashable {
        public var clip: Int
        public var index: Int

        public init(clip: Int, index: Int) {
            self.clip = clip
            self.index = index
        }
    }

    /// What the stage is doing.
    public enum Moment: Sendable, Equatable {
        /// The rig clip of this name plays, at this time of its own (s).
        case clip(String, time: Double)
        /// The rig's held loop of this name is on, and has been for these seconds.
        case hold(String, seconds: Double)
    }

    /// The shortest a pose-to-pose drawing is held before a hand-over (display frames): the action rate's two frames (15 a
    /// second), so a key is never a one-frame flash.
    public static let poseToPoseMinimumFrames = 2

    public let bank: FigureFrameBank

    public init(bank: FigureFrameBank) {
        self.bank = bank
    }

    /// Where a moment falls in a clip of the bank: the drawing, how many frames of it have been shown before this one
    /// (`framesIn`, 0 on its first), and how many it has left after this one (`framesLeft`; to the span's end for the last).
    public struct Position: Sendable, Equatable {
        public var drawing: Drawing
        public var framesIn: Int
        public var framesLeft: Int
    }

    /// The drawing for `moment`, or nil (the rig draws).
    public func drawing(for moment: Moment) -> Drawing? {
        position(for: moment)?.drawing
    }

    /// Where `moment` falls (`Position`), or nil (the rig draws).
    public func position(for moment: Moment) -> Position? {
        let name: String, frame: Int
        switch moment {
        case .clip(let clipName, let time):
            guard time.isFinite else { return nil }
            name = clipName
            frame = FigureFrameBank.frame(time)
        case .hold(let clipName, let seconds):
            guard seconds.isFinite, seconds >= 0, let index = bank.clip(standingFor: clipName) else { return nil }
            name = clipName
            frame = FigureFrameBank.frames(bank.clips[index].from) + FigureFrameBank.frames(seconds)
        }
        guard let index = bank.clip(standingFor: name) else { return nil }
        let clip: FigureFrameBank.Clip = bank.clips[index]
        // A looping clip goes round its span (by the hold's seconds, or by the rig clip's own time when asked so).
        let at: Int? = clip.loops ? Self.looped(frame, clip) : Self.inside(frame, clip)
        return at.flatMap { position(in: clip, index: index, atFrame: $0) }
    }

    /// Whether a hand-over into `position` keeps its drawing whole: at a rate, on the drawing's first frame; pose to pose, with at
    /// least `poseToPoseMinimumFrames` of it to show (a key is held long, and may be joined after its first frame).
    public func isBoundary(_ position: Position) -> Bool {
        guard bank.clips.indices.contains(position.drawing.clip) else { return false }
        if bank.clips[position.drawing.clip].rate != nil { return position.framesIn == 0 }
        return position.framesLeft + 1 >= Self.poseToPoseMinimumFrames
    }

    /// Whether the bank's clip for the rig clip `name` loops (it stands for a hold, played by how long the hold has been on).
    public func loops(_ name: String) -> Bool {
        bank.clip(standingFor: name).map { bank.clips[$0].loops } ?? false
    }

    /// The fewest display frames `drawing` is shown before a hand-over to another clip or to the rig: its clip's frames a drawing,
    /// or `poseToPoseMinimumFrames`.
    public func minimumFrames(of drawing: Drawing) -> Int {
        guard bank.clips.indices.contains(drawing.clip) else { return 1 }
        return bank.clips[drawing.clip].framesPerDrawing ?? Self.poseToPoseMinimumFrames
    }

    /// The frame inside the clip's span, or nil.
    private static func inside(_ frame: Int, _ clip: FigureFrameBank.Clip) -> Int? {
        let start: Int = FigureFrameBank.frames(clip.from), end: Int = FigureFrameBank.frames(clip.to)
        return frame >= start && frame < end ? frame : nil
    }

    /// The frame brought round the span, from its start.
    private static func looped(_ frame: Int, _ clip: FigureFrameBank.Clip) -> Int? {
        let start: Int = FigureFrameBank.frames(clip.from), length: Int = FigureFrameBank.frames(clip.to) - start
        guard length > 0 else { return nil }
        let offset: Int = (frame - start) % length
        return start + (offset < 0 ? offset + length : offset)
    }

    /// Where `frame` (a frame inside the clip's span) falls.
    private func position(in clip: FigureFrameBank.Clip, index: Int, atFrame frame: Int) -> Position? {
        guard !clip.drawings.isEmpty else { return nil }
        let start: Int = FigureFrameBank.frames(clip.from), end: Int = FigureFrameBank.frames(clip.to)
        if let each = clip.framesPerDrawing {
            let k: Int = (frame - start) / each
            guard k >= 0 && k < clip.drawings.count else { return nil }
            let first: Int = start + k * each
            return Position(drawing: Drawing(clip: index, index: k), framesIn: frame - first, framesLeft: first + each - 1 - frame)
        }
        // Pose to pose: the last drawing whose own time's frame is on or before this one, held until the next one's (or the end).
        let starts: [Int] = clip.drawings.map { $0.time.map(FigureFrameBank.frames) ?? Int.max }
        guard let k = starts.lastIndex(where: { $0 <= frame }) else { return nil }
        let next: Int = k + 1 < starts.count ? starts[k + 1] : end
        return Position(drawing: Drawing(clip: index, index: k), framesIn: frame - starts[k], framesLeft: next - 1 - frame)
    }
}

/// Follows a stage from frame to frame and says which drawing of a bank to show (`FigureFrameSchedule`), or nil for the rig.
///
/// - **What it reads**: at each of the stage's ticks it is asked for (`advance(top:tick:schedule:)`), the clip on top of the body
///   track and its own time (the newest clip the stage started there: a chained clip takes over as it begins to fade in), and the
///   tick. A gesture over a seat (the resting picks are on the gesture track) does not change it.
/// - **The hold**: a rig clip the bank plays as a loop is timed by how long its drawings have been on screen, counted in ticks from
///   the tick its first drawing came on; any other clip by its own time.
/// - **Hand-overs on drawing boundaries**: within one clip of the bank the drawing follows the clip's own timing, so each is held
///   exactly its frames (two at 15 a second, three at 10). A change to another clip of the bank, or to the rig (nil), waits until
///   the drawing on screen has been held its whole hold (`FigureFrameSchedule.minimumFrames(of:)`), and a change into a clip, from
///   the rig or from another clip, until a drawing of that clip begins (`FigureFrameSchedule.isBoundary(_:)`: at most a drawing's
///   frames less one; a hold's count starts with its first drawing, so it begins at once). No drawing is cut short; the one handed
///   over from may be held a frame or two longer. From the rig into a clip that has just started it is at once.
///
/// A tick is the stage's 1/30 s decision grid (`FigureActionStage.tick`); asked less often (frames dropped, the picture away), it
/// takes the stage as it finds it. Pure and deterministic: the same ticks and stage give the same drawings.
public struct FigureFramePlayhead: Sendable, Equatable {

    /// A clip on top of the stage's body track: its name and its own time (s).
    public struct Top: Sendable, Equatable {
        public var clip: String
        public var time: Double

        public init(clip: String, time: Double) {
            self.clip = clip
            self.time = time
        }
    }

    /// The drawing on screen and the tick it came on.
    struct Shown: Sendable, Equatable {
        var drawing: FigureFrameSchedule.Drawing
        var since: Int
    }

    /// A hold on top of the body track and the tick its count starts from.
    struct Hold: Sendable, Equatable {
        var clip: String
        var since: Int
    }

    private(set) var shown: Shown?
    private(set) var hold: Hold?

    public init() {}

    /// The drawing shown last, or nil (the rig).
    public var drawing: FigureFrameSchedule.Drawing? { shown?.drawing }

    /// The drawing to show at `tick`, with `top` on the stage's body track (nil: nothing plays there, or nothing the bank has).
    public mutating func advance(top: Top?, tick: Int, schedule: FigureFrameSchedule) -> FigureFrameSchedule.Drawing? {
        let target: FigureFrameSchedule.Position? = self.target(top: top, tick: tick, schedule: schedule)
        if let current = shown {
            if let target, target.drawing.clip == current.drawing.clip {
                // Within one clip: its own timing.
                if target.drawing != current.drawing { shown = Shown(drawing: target.drawing, since: tick) }
                return target.drawing
            }
            // To another clip or to the rig: once the drawing on screen has been held its whole hold (a tick that went back is
            // taken as now).
            let held: Int = tick - current.since
            guard held >= schedule.minimumFrames(of: current.drawing) || held < 0 else { return current.drawing }
        }
        guard let target else {
            shown = nil
            return nil
        }
        // Into a clip: on the first frame of one of its drawings; until then what is on screen stays (a drawing, or the rig).
        guard schedule.isBoundary(target) else { return shown?.drawing }
        shown = Shown(drawing: target.drawing, since: tick)
        return target.drawing
    }

    /// Where the schedule puts `top` at `tick`, keeping the hold's count: it starts again on every tick until a drawing of the
    /// hold's clip is on screen, so the hold begins with its first drawing.
    private mutating func target(top: Top?, tick: Int, schedule: FigureFrameSchedule) -> FigureFrameSchedule.Position? {
        guard let top else {
            hold = nil
            return nil
        }
        guard schedule.loops(top.clip), let clip = schedule.bank.clip(standingFor: top.clip) else {
            hold = nil
            return schedule.position(for: .clip(top.clip, time: top.time))
        }
        let counting: Bool = hold.map { $0.clip == top.clip && tick >= $0.since } ?? false
        if !(counting && shown?.drawing.clip == clip) { hold = Hold(clip: top.clip, since: tick) }
        let since: Int = hold?.since ?? tick
        let seconds: Double = Double(tick - since) / Double(FigureFrameBank.displayRate)
        return schedule.position(for: .hold(top.clip, seconds: seconds))
    }
}

extension FigureActionStage {
    /// What a playhead of drawn frames follows (`FigureFramePlayhead`): the clip on top of the body track at the last tick, with its
    /// own time, and that tick (counted from `startTime`). The engine is read where it stands (no copy is advanced).
    public var frameCue: (top: FigureFramePlayhead.Top?, tick: Int) {
        let top: FigureActionPlayer.Playing? = engine.playing.last { $0.track == .body }
        return (top.map { FigureFramePlayhead.Top(clip: $0.clip, time: $0.time) }, ticks)
    }
}

extension FigureFramePlayhead {
    /// `advance(top:tick:schedule:)` with what `stage` is doing at its last tick (`FigureActionStage.frameCue`).
    public mutating func advance(stage: FigureActionStage, schedule: FigureFrameSchedule) -> FigureFrameSchedule.Drawing? {
        let cue: (top: Top?, tick: Int) = stage.frameCue
        return advance(top: cue.top, tick: cue.tick, schedule: schedule)
    }
}
