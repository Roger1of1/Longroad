import Foundation
import Synchronization
import SwiftUI
#if canImport(QuartzCore)
import QuartzCore
#endif

/// A frame-pacing log for the app screen's moving figure (DEBUG only; the smooth-player research, item 1, step A): each time the
/// figure's `Canvas` draws, the host clock (`CACurrentMediaTime()`) and the `TimelineView` date the frame was posed at, summed
/// up every `window` seconds of drawing as a histogram of the intervals between draws, the spacing of the dates against those
/// intervals and an estimate of the hitch time, printed to the console.
///
/// Only the app's DEBUG launch argument makes one (`-DVFrameLog YES`, `DebugLaunchScreen.frameLog`) and puts it on Home's
/// picture (`.environment(\.sceneFrameLog, …)`, under `#if DEBUG`); without it the figure records nothing. The type itself is in
/// every build (inert, nil by default), as `SceneFigurePreview` is. It changes nothing the figure draws or when: the clock stays
/// `SceneAnimationClock` (`TimelineView(.animation(minimumInterval: 1/30))`, Roger's cap).
///
/// What a summary says (one line each, prefixed `[frame-log]`):
/// - `draws`: frames drawn in the window and their rate; `pauses`: gaps over `pause` seconds (the clock held: the app inactive,
///   a sheet over Home, the picture scrolled away), left out of everything below.
/// - `draw intervals`: how many intervals between two draws fell in each bucket (ms); at Roger's cap they should all be 33.3 ms
///   (two 60 Hz vsyncs, four 120 Hz ones): 50 ms is a 60 Hz vsync missed, 25 ms a 120 Hz frame early. `within 2 ms`: the share
///   within ±2 ms of 33.3 ms (the research's pass mark: 99 %).
/// - `hitch`: milliseconds a second by which intervals exceed 33.3 ms by more than 4 ms, summed (Apple's hitch rate, against
///   the cap's interval: up to 10 ms/s good, 25 warning, 50 critical).
/// - `date vs draw`: the interval between two frames' dates minus the interval between their draws (ms): mean, standard
///   deviation and largest; near 0 when the date follows when the frame is drawn, large when the date is the schedule's and the
///   draw lands a vsync later (the pose then is a vsync behind what is shown). `date lag`: how long after its date each frame
///   was drawn, relative to the window's first frame (ms, min / median / max): constant when the dates are presentation-like.
/// - `repeats`: draws that showed a date already drawn (the same pose drawn twice).
///
/// The Metal path (`-DVFigureRenderer metal`, the GPU mesh plan's phase P2) records instead when the GPU finished each frame
/// (`recordPresented`: host time from the command buffer's completed handler; the drawable's own presented time is not available
/// to Swift on `CAMetalDrawable` in the iOS 26 SDK, so the time on glass comes from Instruments' Animation Hitches) beside the scene
/// time it was posed at and the display link's target time, summed up the same way with the prefix `[frame-log metal]`: the
/// intervals are then between finished frames, and `date vs draw` near 0 with a steady `date lag` says each frame was posed for
/// when it was due. A fifth line counts the frames never finished (dropped) and how long after its target time each one finished.
public final class SceneFrameLog: @unchecked Sendable {
    /// How often a summary is printed (s of drawing).
    public let window: Double
    /// A gap between two draws longer than this (s) is a pause, not an interval.
    public static let pause: Double = 0.5
    /// The interval Roger's cap asks for (s).
    public static let expected: Double = 1.0 / 30

    private struct Sample {
        let host: Double
        let date: Double
    }

    private let samples = Mutex<[Sample]>([])

    private struct Presented {
        let presented: Double
        let target: Double
        let date: Double
    }

    /// The Metal path's presentations, and its drawables dropped since the last summary.
    private let presentations = Mutex<(list: [Presented], dropped: Int)>(([], 0))
    private let printer: @Sendable (String) -> Void

    /// `window`: seconds of drawing per summary (at least 2). `printer`: where the summary lines go (the console by default).
    public init(window: Double = 20, printer: @escaping @Sendable (String) -> Void = { print($0) }) {
        self.window = max(2, window)
        self.printer = printer
    }

    /// The host clock now (s): `CACurrentMediaTime()` where QuartzCore exists (the same clock as `ProcessInfo.systemUptime`).
    public static var hostTime: Double {
        #if canImport(QuartzCore)
        CACurrentMediaTime()
        #else
        ProcessInfo.processInfo.systemUptime
        #endif
    }

    /// Records one draw of the frame posed at `date` (s since the reference date), drawn now; prints a summary once the samples
    /// span `window` seconds.
    public func recordDraw(date: Double, at host: Double = SceneFrameLog.hostTime) {
        let due: [Sample]? = samples.withLock { list in
            list.append(Sample(host: host, date: date))
            guard let first = list.first, host - first.host >= window else { return nil }
            let full = list
            list = [list[list.count - 1]]
            return full
        }
        if let due {
            for line in Self.summary(hosts: due.map(\.host), dates: due.map(\.date)) { printer(line) }
        }
    }

    /// Records one frame of the Metal path: posed at `date` (scene time, s since the reference date) for the display link's
    /// `target` (host time), finished by the GPU at `presented` (host time; 0: never finished). Prints a summary once the
    /// recorded frames span `window` seconds. Called from the command buffer's completed handler, on any thread.
    public func recordPresented(date: Double, target: Double, presented: Double) {
        let due: (list: [Presented], dropped: Int)? = presentations.withLock { state in
            guard presented > 0 else {
                state.dropped += 1
                return nil
            }
            state.list.append(Presented(presented: presented, target: target, date: date))
            guard let first = state.list.first, presented - first.presented >= window else { return nil }
            let full = state
            state = ([state.list[state.list.count - 1]], 0)
            return full
        }
        if let due {
            let lines = Self.presentSummary(
                presented: due.list.map(\.presented), targets: due.list.map(\.target), dates: due.list.map(\.date), dropped: due.dropped
            )
            for line in lines { printer(line) }
        }
    }

    /// The Metal path's summary: `summary(hosts:dates:)` over the presentation times, prefixed `[frame-log metal]`, and a line
    /// with the drawables dropped and the time from each frame's target to its presentation (ms).
    public static func presentSummary(presented: [Double], targets: [Double], dates: [Double], dropped: Int) -> [String] {
        let lines: [String] = summary(hosts: presented, dates: dates).map { line in
            line.hasPrefix("[frame-log] ") ? "[frame-log metal] " + line.dropFirst("[frame-log] ".count) : line
        }
        guard presented.count == targets.count, !presented.isEmpty else { return lines }
        let late: [Double] = zip(presented, targets).map { ($0 - $1) * 1000 }.sorted()
        func f(_ x: Double) -> String { String(format: "%.1f", x) }
        return lines + [
            "[frame-log metal] finished \(presented.count), dropped \(dropped); finished after target (ms) min \(f(late[0])), median \(f(late[late.count / 2])), max \(f(late[late.count - 1]))"
        ]
    }

    /// The summary of draws at host times `hosts` showing frames posed at `dates` (s), as lines.
    public static func summary(hosts: [Double], dates: [Double]) -> [String] {
        guard hosts.count == dates.count, hosts.count >= 2 else { return ["[frame-log] fewer than two draws"] }
        var intervals: [Double] = []
        var dateMinusDraw: [Double] = []
        var lags: [Double] = []
        var pauses = 0
        var repeats = 0
        var drawn: Double = 0
        let lag0 = hosts[0] - dates[0]
        for k in 1..<hosts.count {
            let interval = hosts[k] - hosts[k - 1]
            if dates[k] == dates[k - 1] { repeats += 1 }
            guard interval <= pause else {
                pauses += 1
                continue
            }
            intervals.append(interval)
            dateMinusDraw.append((dates[k] - dates[k - 1]) - interval)
            lags.append((hosts[k] - dates[k]) - lag0)
            drawn += interval
        }
        guard !intervals.isEmpty else { return ["[frame-log] \(hosts.count) draws, all pauses"] }
        let ms = { (s: Double) in s * 1000 }
        // Buckets (ms): under 25, 25–31.3, 31.3–35.3 (33.3 ± 2), 35.3–45, 45–55 (one 60 Hz vsync missed), 55–70, 70 and over.
        let edges: [Double] = [25, 31.33, 35.33, 45, 55, 70]
        var counts = [Int](repeating: 0, count: edges.count + 1)
        for i in intervals { counts[edges.firstIndex { ms(i) < $0 } ?? edges.count] += 1 }
        let labels = ["<25", "25-31", "31-35", "35-45", "45-55", "55-70", ">=70"]
        let histogram = zip(labels, counts).map { "\($0) \($1)" }.joined(separator: ", ")
        let within = Double(intervals.filter { abs(ms($0) - ms(expected)) <= 2 }.count) / Double(intervals.count)
        let late = intervals.filter { ms($0) - ms(expected) > 4 }.reduce(0) { $0 + ($1 - expected) }
        let hitch = drawn > 0 ? ms(late) / drawn : 0
        let mean = intervals.reduce(0, +) / Double(intervals.count)
        let sd = (intervals.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(intervals.count)).squareRoot()
        let dMean = dateMinusDraw.reduce(0, +) / Double(dateMinusDraw.count)
        let dSD = (dateMinusDraw.reduce(0) { $0 + ($1 - dMean) * ($1 - dMean) } / Double(dateMinusDraw.count)).squareRoot()
        let dMax = dateMinusDraw.map(abs).max() ?? 0
        let sortedLags = lags.sorted()
        func f(_ x: Double, _ digits: Int = 1) -> String { String(format: "%.\(digits)f", x) }
        return [
            "[frame-log] draws \(hosts.count) over \(f(hosts[hosts.count - 1] - hosts[0])) s (\(f(Double(intervals.count) / max(drawn, 1e-9))) fps while drawing), pauses \(pauses), repeats \(repeats)",
            "[frame-log] draw intervals (ms): \(histogram); mean \(f(ms(mean), 2)), sd \(f(ms(sd), 2)); within 2 ms of 33.3: \(f(within * 100)) %",
            "[frame-log] hitch \(f(hitch)) ms/s (intervals over 37.3 ms, their excess over 33.3 ms per second drawn)",
            "[frame-log] date vs draw (ms): mean \(f(ms(dMean), 2)), sd \(f(ms(dSD), 2)), largest \(f(ms(dMax), 2)); date lag (ms) min \(f(ms(sortedLags.first ?? 0))), median \(f(ms(sortedLags[sortedLags.count / 2]))), max \(f(ms(sortedLags.last ?? 0)))",
        ]
    }
}

/// The environment's frame log, nil by default (only the app's DEBUG launch argument sets one).
struct SceneFrameLogKey: EnvironmentKey {
    static let defaultValue: SceneFrameLog? = nil
}

extension EnvironmentValues {
    /// The moving figure's frame-pacing log (`SceneFrameLog`, set by the app's DEBUG launch argument `-DVFrameLog` only), nil
    /// for none.
    public var sceneFrameLog: SceneFrameLog? {
        get { self[SceneFrameLogKey.self] }
        set { self[SceneFrameLogKey.self] = newValue }
    }
}
