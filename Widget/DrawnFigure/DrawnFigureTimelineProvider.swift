#if LONGROAD_FREE
import Foundation
import os
import SceneRendering
import Storage
import VitalsCore
import WidgetCore
import WidgetKit

/// One drawn widget of one size, as its record, its touches, the request log and the stopwatch name it.
struct DrawnFigureWidgetName: Sendable, Equatable {
    let kind: String
    let size: String

    init(kind: String, size: String) {
        self.kind = kind
        self.size = size
    }

    init(kind: String, family: WidgetFamily) {
        self.kind = kind
        switch family {
        case .systemSmall: self.size = "small"
        case .systemMedium: self.size = "medium"
        default: self.size = "other"
        }
    }

    var full: String { kind + "." + size }

    /// The bundle's build (`CFBundleVersion`): what an earlier one kept is not this one's.
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    }
}

/// His day on the Home Screen (26 December 2026; WidgetCore's `DrawnFigureLife` works it out, this asks for it): the app's snapshot as the
/// widget without words shows it, what the widget gave the system last, and the last touch on him.
///
/// It never waits for the app: it asks for the next timeline within two hours, and the last minute of one can follow itself until the system
/// comes. A timeline that has not moved lately begins with him standing still for a second in the picture he then goes on from; the
/// placeholder and the gallery show the sample's, no one's data, drawn unredacted (`SceneEntry.isSample`).
struct DrawnFigureTimelineProvider: TimelineProvider {
    let kind: String
    /// Where the day comes from: the app's snapshot. The Internal build's touch test gives a made-up one (`TouchTestDay`).
    var day: @Sendable () async -> SceneWidgetTimeline = { await WidgetStoreAccess.loader().timeline() }
    /// What he does where no tester has picked anything: his day as it is. The touch test's old man is always out walking.
    var choice = DrawnFigureLife.Choice()

    func placeholder(in context: Context) -> DrawnFigureEntry {
        let started = Date()
        let entry: DrawnFigureEntry = Self.sample(at: started)
        DrawnFigureRequestLog.placeholder(DrawnFigureWidgetName(kind: kind, family: context.family), started: started)
        return entry
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (DrawnFigureEntry) -> Void) {
        let started = Date()
        let widget = DrawnFigureWidgetName(kind: kind, family: context.family)
        guard !context.isPreview else {
            let entry: DrawnFigureEntry = Self.sample(at: started)
            DrawnFigureRequestLog.snapshot(widget, preview: true, started: started)
            completion(entry)
            return
        }
        let day = self.day
        let choice: DrawnFigureLife.Choice = self.choice
        Task {
            let timeline: SceneWidgetTimeline = await day()
            let shown: [DrawnFigureEntry] = Self.answer(widget, day: timeline, choice: choice, now: Date()).entries
            var entry: DrawnFigureEntry = shown.first ?? Self.sample(at: Date())
            entry.holds = DrawnFigureMinute.tenth(at: entry.date)
            DrawnFigureRequestLog.snapshot(widget, preview: false, started: started)
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<DrawnFigureEntry>) -> Void) {
        let started = Date()
        let widget = DrawnFigureWidgetName(kind: kind, family: context.family)
        let day = self.day
        let choice: DrawnFigureLife.Choice = self.choice
        Task {
            let timeline: SceneWidgetTimeline = await day()
            let answer: Answer = Self.answer(widget, day: timeline, choice: choice, now: Date())
            if let record = answer.record { DrawnFigureRecords.keep(record, of: widget) }
            DrawnFigureRequestLog.timeline(widget, entries: answer.entries, started: started)
            completion(Timeline(entries: answer.entries, policy: .after(answer.reload)))
        }
    }

    // MARK: - The entries

    /// What a tester has picked in the Internal build's Settings, "Widget clip (beta)"; the Beta reads no value an earlier build left.
    private static var picked: DrawnFigureTesterPick? {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        DrawnFigureClipPreviewSwitch.pick
        #else
        nil
        #endif
    }

    private struct Answer {
        let entries: [DrawnFigureEntry]
        let reload: Date
        /// What this timeline gives the system; nil where he cannot be drawn.
        let record: DrawnFigureRecord?
    }

    private static func answer(
        _ widget: DrawnFigureWidgetName, day: SceneWidgetTimeline, choice: DrawnFigureLife.Choice, now: Date
    ) -> Answer {
        let calendar: Calendar = .autoupdatingCurrent
        let alone: SceneWidgetTimeline = day.alone(calendar: calendar)
        let picked: DrawnFigureTesterPick? = Self.picked
        let touch: WidgetTouch? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).flatMap { defaults in
            WidgetTouch.stored(widget: widget.full, in: defaults)
        }
        let life: DrawnFigureLife? = DrawnFigureTable.clips.flatMap { clips in
            DrawnFigureLife(
                alone, clips: clips, calendar: calendar, language: WidgetLanguage.current, now: now, build: DrawnFigureWidgetName.build,
                record: DrawnFigureRecords.last(of: widget), touch: touch, choice: picked?.choice(in: clips) ?? choice
            ) { picture in
                WidgetStoreAccess.figureAge(for: picture.parameters, at: picture.date)
            }
        }
        guard let life else {
            // No table of clips: the painted scene, asked for again as often.
            let entries: [DrawnFigureEntry] = SceneTimelineProvider.entries(day).map { DrawnFigureEntry(scene: $0, minute: nil) }
            return Answer(entries: entries, reload: now.addingTimeInterval(DrawnFigureTimeline.renewal), record: nil)
        }
        let scenes: [SceneEntry] = SceneTimelineProvider.entries(
            SceneWidgetTimeline(entries: life.entries.map(\.scene), policy: .after(life.reload), freshPicture: alone.freshPicture)
        )
        let entries: [DrawnFigureEntry] = zip(scenes, life.entries).map { scene, shown in
            DrawnFigureEntry(
                scene: scene, minute: shown.minute, looks: shown.looks, holds: shown.holds, answers: life.answers, pick: picked
            )
        }
        return Answer(entries: entries, reload: life.reload, record: life.record)
    }

    /// The gallery's made-up picture with the child out walking in it, standing still: built from the bundle alone, at once.
    private static func sample(at date: Date) -> DrawnFigureEntry {
        let picture: SceneWidgetEntry = .gallerySamplePicture(at: date)
        let life: DrawnFigureLife? = DrawnFigureTable.clips.flatMap { clips in
            DrawnFigureLife(
                SceneWidgetTimeline(entries: [picture], policy: .never), clips: clips, calendar: .autoupdatingCurrent,
                language: WidgetLanguage.current, now: date, build: DrawnFigureWidgetName.build, choice: .walking(.child)
            ) { _ in .child }
        }
        guard let first = life?.entries.first else {
            return DrawnFigureEntry(scene: SceneEntry(content: picture, isSample: true), minute: nil)
        }
        return DrawnFigureEntry(
            scene: SceneEntry(content: first.scene, isSample: true), minute: first.minute, holds: DrawnFigureMinute.tenth(at: first.date)
        )
    }
}

/// What each drawn widget gave the system last (`DrawnFigureRecord`), a small file a widget, so that the next timeline goes on where this one
/// is. In the App Group container's Library/Caches, not backed up: the record names how old he looked and what he did, which came from the
/// person's day, so the app's Delete All Data removes it (App/Home/DrawnFigure.swift, `DrawnFigureRecordFiles`, the same names). A plain file,
/// not a default: no reason to declare. One that cannot be read (before the first unlock, purged by the system) is a widget that has not moved
/// yet, and he stands still for a second.
enum DrawnFigureRecords {
    static let prefix = "drawn-figure-life."

    static func fileURL(of widget: DrawnFigureWidgetName) -> URL? {
        guard let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier) else { return nil }
        let caches: URL = container.appendingPathComponent("Library/Caches", isDirectory: true)
        return caches.appendingPathComponent(prefix + widget.full + ".json", isDirectory: false)
    }

    static func last(of widget: DrawnFigureWidgetName) -> DrawnFigureRecord? {
        guard let url = fileURL(of: widget), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(DrawnFigureRecord.self, from: data)
    }

    static func keep(_ record: DrawnFigureRecord, of widget: DrawnFigureWidgetName) {
        guard let url = fileURL(of: widget), let data = try? JSONEncoder().encode(record) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// When each drawn widget is asked for a picture and how long its answer took (26 November 2026; Roger, TestFlight 2153.2: black, then a
/// box, then the picture a few seconds after adding the widget): one notice per request in the widget's log (subsystem
/// com.longroad.app.widget, category drawn-figure-requests), with the widget's kind and size, the entries' count and milliseconds; nothing of
/// the person's. tools/widget-sim-check.sh saves the run's log beside its screenshots, and Console on a Mac shows a phone's. In the Internal
/// build each goes into the stopwatch too, which its Settings show (`DrawnFigureStopwatchLog`).
enum DrawnFigureRequestLog {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure-requests")

    static func placeholder(_ widget: DrawnFigureWidgetName, started: Date) {
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        logger.notice("placeholder \(widget.full, privacy: .public) in \(elapsed) ms")
        record(.placeholder(widget: widget.kind, size: widget.size, build: DrawnFigureWidgetName.build, started: started, at: answered))
    }

    static func snapshot(_ widget: DrawnFigureWidgetName, preview: Bool, started: Date) {
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        let source: String = preview ? "gallery" : "live"
        logger.notice("snapshot \(widget.full, privacy: .public) \(source, privacy: .public) in \(elapsed) ms")
        record(.snapshot(
            widget: widget.kind, size: widget.size, gallery: preview, build: DrawnFigureWidgetName.build, started: started, at: answered
        ))
    }

    static func timeline(_ widget: DrawnFigureWidgetName, entries: [DrawnFigureEntry], started: Date) {
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        let startsStill: Bool = entries.first?.holds != nil
        let first: String = startsStill ? "starts still" : "moves at once"
        let count: Int = entries.count
        logger.notice("timeline \(widget.full, privacy: .public): \(count) entries, \(first, privacy: .public), in \(elapsed) ms")
        record(.timeline(
            widget: widget.kind, size: widget.size, entries: count, startsStill: startsStill, build: DrawnFigureWidgetName.build,
            started: started, at: answered
        ))
    }

    /// `control`: which of the two on him the finger found (`TouchHimIntent.Control`); tools/widget-sim-check.sh reads the line.
    static func touch(_ widget: DrawnFigureWidgetName, through control: String, at date: Date) {
        logger.notice("touch \(widget.full, privacy: .public) through the \(control, privacy: .public)")
        record(.touch(widget: widget.kind, size: widget.size, build: DrawnFigureWidgetName.build, at: date))
    }

    /// Into the stopwatch, in the Internal build, whose Settings show it.
    private static func record(_ event: DrawnFigureStopwatch.Event) {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        DrawnFigureStopwatchLog.record(event)
        #endif
    }
}
#endif
