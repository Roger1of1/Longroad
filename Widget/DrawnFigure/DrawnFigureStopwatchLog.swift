#if LONGROAD_FREE && LONGROAD_MOTION_TEST
import Foundation
import SceneRendering
import Storage
import Synchronization
import VitalsCore
import WidgetCore
import WidgetKit

/// The drawn widgets' stopwatch, as the extension writes it (27 November 2026; Roger, TestFlight 2171.2: both drawn widgets
/// stood still a long, unpredictable while after he added them; SceneRendering's `DrawnFigureStopwatch` says what is kept and
/// why). A JSON file of the latest `DrawnFigureStopwatch.limit` events in the App Group container's Library/Caches (not backed
/// up; the system may purge it, which loses only old times): when this process first ran the widget's code (written with its
/// first drawn-widget event), each placeholder, snapshot and timeline request with how long the provider took
/// (`DrawnFigureRequestLog`), and each entry drawn, once per entry, still-first or moving, and how late against its date (the
/// entry views' `body`, which WidgetKit runs here when it archives an entry). The app's beta Settings read it ("Widget start
/// times (beta)") and Delete All Data removes it (App/Home/DrawnFigure.swift, `DrawnFigureStopwatchFile`, the same file name).
/// Only kinds, sizes, the build and the process's own times, and since 28 November 2026 the drawn pack an entry showed where it
/// was picked in the beta Settings' "Widget clip (beta)" (never the day's own choice): a plain file read and written whole, no
/// file date and no defaults (required-reason APIs; the widget's privacy manifest declares neither for it). Every write reads,
/// appends, trims and writes atomically under one lock; a write that fails (the container locked before the first unlock after a
/// restart) loses that event and nothing else. The file's name is a Release-only needle of tools/check-release-harness.sh.
///
/// The Internal build only since 25 December 2026 (D-UI-25), as the Settings row that shows it: until then the Beta wrote it too, and
/// its app still removes what it left (`DrawnFigure.clearWidgetStopwatch`).
enum DrawnFigureStopwatchLog {
    /// The record's file name (App/Home/DrawnFigure.swift's `DrawnFigureStopwatchFile.fileName` is the same).
    static let fileName = "drawn-figure-stopwatch.json"

    /// When this process first ran the widget's code: the widget bundle made (`LongroadWidgetBundle.init` calls `noteLaunch`),
    /// else the first event.
    static let launched: Date = Date()

    private struct State: Sendable {
        /// The launch is in the file (it goes in with the process's first event that is written).
        var launchWritten = false
        /// The entries already recorded as drawn in this process (kind, size, date, still-first).
        var rendered: Set<String> = []
    }

    private static let state = Mutex(State())

    /// Notes this process's start (the widget bundle's init): reads `launched` and writes nothing, so a launch for another widget
    /// alone (the Hillside Walker's renewal, a Live Activity) leaves no trace.
    static func noteLaunch() {
        _ = launched
    }

    /// The file: `Library/Caches/drawn-figure-stopwatch.json` in the App Group container; nil without a container (a preview).
    static var fileURL: URL? {
        guard let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier) else {
            return nil
        }
        let caches: URL = container.appendingPathComponent("Library/Caches", isDirectory: true)
        return caches.appendingPathComponent(fileName, isDirectory: false)
    }

    /// `entry` drawn now, showing `picture`: once per entry (kind, size, date, still-first) in this process, and not when it is drawn
    /// more than `DrawnFigureStopwatch.earliestRecordedRender` ahead of its date. With the pack's name (`middle.walk`) where the entry
    /// played one picked in Settings' clip preview; never the day's own choice, which would name the day's age and state.
    @MainActor
    static func rendered(_ picture: DrawnFigurePicture, kind: String, family: WidgetFamily, entry: DrawnFigureEntry) {
        let shown: DrawnFigureStopwatch.Picture
        if picture.isMoving {
            shown = .moving
        } else {
            shown = picture.decision == .still(.startingUp) && picture.isClipFrame ? .firstFrame : .still
        }
        rendered(
            kind: kind, family: family, entry: entry.date, startsStill: entry.startsStill, picture: shown,
            clip: picture.isPicked ? picture.play?.pack.rawValue : nil
        )
    }

    /// An entry dated `entry` drawn now, showing `picture`: once per entry (kind, size, date, still-first) in this process, and
    /// not when it is drawn more than `DrawnFigureStopwatch.earliestRecordedRender` ahead of its date. `clip`: the pack's name
    /// (`middle.walk`) where the entry played one picked in the beta Settings' clip preview; nil otherwise (never the day's own
    /// choice, which would name the day's age and state).
    static func rendered(
        kind: String, family: WidgetFamily, entry: Date, startsStill: Bool, picture: DrawnFigureStopwatch.Picture, clip: String? = nil
    ) {
        let now = Date()
        guard DrawnFigureStopwatch.recordsRender(late: now.timeIntervalSince(entry)) else { return }
        let size: String = DrawnFigureWarmUp.size(family)
        let key: String = kind + " " + size + " " + String(entry.timeIntervalSince1970) + (startsStill ? " still" : " moving")
        let first: Bool = state.withLock { $0.rendered.insert(key).inserted }
        guard first else { return }
        let event: DrawnFigureStopwatch.Event = .rendered(
            widget: kind, size: size, picture: picture, startsStill: startsStill, build: DrawnFigureWarmUp.build, entry: entry, at: now,
            clip: clip
        )
        record(event)
    }

    /// Appends `event` (after the launch, the first time one is written) to the file, keeping the latest events.
    static func record(_ event: DrawnFigureStopwatch.Event) {
        guard let url = fileURL else { return }
        let launch: DrawnFigureStopwatch.Event = .launch(build: DrawnFigureWarmUp.build, at: launched)
        state.withLock { state in
            let added: [DrawnFigureStopwatch.Event] = state.launchWritten ? [event] : [launch, event]
            let stored: Data? = try? Data(contentsOf: url)
            let record: DrawnFigureStopwatch.Record = DrawnFigureStopwatch.Record.decoded(stored).appending(added)
            guard let data = record.encoded() else { return }
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: url, options: .atomic)
                state.launchWritten = true
            } catch {
                return
            }
        }
    }
}
#endif
