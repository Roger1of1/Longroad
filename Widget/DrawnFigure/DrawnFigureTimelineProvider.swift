import Foundation
import os
import SceneRendering
import Storage
import Synchronization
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
/// comes. He moves in every entry, the first one too; the placeholder and the gallery show the sample's picture, no one's data, drawn unredacted
/// (`SceneEntry.isSample`), in which he stands. And he moves where his day cannot be read (`DrawnFigureReading`).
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
            let timeline: SceneWidgetTimeline = await Self.read(day, for: widget)
            let shown: [DrawnFigureEntry] = Self.answer(widget, day: timeline, choice: choice, now: Date()).entries
            DrawnFigureReceipts.hasRead(widget)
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
            let timeline: SceneWidgetTimeline = await Self.read(day, for: widget)
            let next: DrawnFigureReceipt.Next = DrawnFigureReceipts.next(of: widget, now: Date())
            let answer: Answer = Self.answer(widget, day: timeline, choice: choice, weight: next.weight, since: next.since, now: Date())
            DrawnFigureReceipts.hasRead(widget)
            var entries: [DrawnFigureEntry] = answer.entries
            if let record = answer.record {
                DrawnFigureRecords.keep(record, of: widget)
                let made: Date = DrawnFigureReceipts.begin(entries, of: widget, next: next)
                for index in entries.indices { entries[index].place = DrawnFigureEntry.Place(made: made, index: index) }
            }
            DrawnFigureRequestLog.timeline(widget, entries: entries, weight: next.weight, started: started)
            // (A new widget begins with him walking and nothing else, and asks for more in a few minutes.)
            let reload: Date = next.soon(after: Date()).map { min($0, answer.reload) } ?? answer.reload
            completion(Timeline(entries: entries, policy: .after(reload)))
        }
    }

    /// The day, or where two processes in a row have not come back with it the picture that waits for one: he walks in it, and in five minutes the
    /// day is read again.
    private static func read(_ day: @Sendable () async -> SceneWidgetTimeline, for widget: DrawnFigureWidgetName) async -> SceneWidgetTimeline {
        guard DrawnFigureReceipts.reads(widget).isWithoutDay else { return await day() }
        let now = Date()
        return .placeholder(.unavailable, at: now, policy: .after(now.addingTimeInterval(300)))
    }

    // MARK: - The entries

    /// What a tester has picked in the Internal build's Settings, "Widget clip (beta)"; no other build reads a value one left.
    private static var picked: DrawnFigureTesterPick? {
        #if LONGROAD_MOTION_TEST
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
        _ widget: DrawnFigureWidgetName, day: SceneWidgetTimeline, choice: DrawnFigureLife.Choice, weight: DrawnFigureWeight = .whole,
        since: Date? = nil, now: Date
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
                record: DrawnFigureRecords.last(of: widget), touch: touch, choice: picked?.choice(in: clips) ?? choice, weight: weight, since: since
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
            DrawnFigureEntry(scene: scene, minute: shown.minute, looks: shown.looks, answers: life.answers, pick: picked)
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
/// not a default: no reason to declare. One that cannot be read (before the first unlock, purged by the system) is a widget that has shown nothing
/// yet.
enum DrawnFigureRecords {
    static let prefix = "drawn-figure-life."

    static func fileURL(of widget: DrawnFigureWidgetName, suffix: String = ".json") -> URL? {
        guard let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier) else { return nil }
        let caches: URL = container.appendingPathComponent("Library/Caches", isDirectory: true)
        return caches.appendingPathComponent(prefix + widget.full + suffix, isDirectory: false)
    }

    static func last(of widget: DrawnFigureWidgetName) -> DrawnFigureRecord? {
        read(DrawnFigureRecord.self, from: fileURL(of: widget))
    }

    static func keep(_ record: DrawnFigureRecord, of widget: DrawnFigureWidgetName) {
        write(record, to: fileURL(of: widget))
    }

    static func read<Kept: Decodable>(_ kept: Kept.Type, from url: URL?) -> Kept? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(kept, from: data)
    }

    static func write<Kept: Encodable>(_ kept: Kept, to url: URL?) {
        guard let url, let data = try? JSONEncoder().encode(kept) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// What became of each drawn widget's last timeline (`DrawnFigureReceipt`, 29 December 2026), beside its record: how many entries it has, and
/// which of them WidgetKit has drawn. A new widget begins with the lightest, gets more with every one that is drawn to its end and less where one is
/// not; and the app's diagnostics report lists them, so that a widget that stands still says why (App/Home/DrawnFigure.swift,
/// `DrawnFigureRecordFiles`, the same names).
enum DrawnFigureReceipts {
    static let suffix = ".receipt.json"
    private static let readingSuffix = ".reading.json"
    /// This process, by a name of its own.
    private static let process: String = UUID().uuidString
    /// The receipts of the timelines this process made, by the widget's name.
    private static let kept = Mutex<[String: DrawnFigureReceipt]>([:])

    static func next(of widget: DrawnFigureWidgetName, now: Date) -> DrawnFigureReceipt.Next {
        let last: DrawnFigureReceipt? = DrawnFigureRecords.read(
            DrawnFigureReceipt.self, from: DrawnFigureRecords.fileURL(of: widget, suffix: suffix)
        )
        return DrawnFigureReceipt.next(after: last, build: DrawnFigureWidgetName.build, process: process, now: now)
    }

    /// The day is being read for `widget` (`DrawnFigureReading`): the mark this process leaves.
    static func reads(_ widget: DrawnFigureWidgetName) -> DrawnFigureReading {
        let url: URL? = DrawnFigureRecords.fileURL(of: widget, suffix: readingSuffix)
        let last: DrawnFigureReading? = DrawnFigureRecords.read(DrawnFigureReading.self, from: url)
        let mark = DrawnFigureReading(after: last, build: DrawnFigureWidgetName.build, process: process)
        DrawnFigureRecords.write(mark, to: url)
        return mark
    }

    /// It has been read, and what he does is worked out: the mark goes.
    static func hasRead(_ widget: DrawnFigureWidgetName) {
        guard let url = DrawnFigureRecords.fileURL(of: widget, suffix: readingSuffix) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// The timeline of `entries` is given to the system now: when, by which its entries are known.
    static func begin(_ entries: [DrawnFigureEntry], of widget: DrawnFigureWidgetName, next: DrawnFigureReceipt.Next) -> Date {
        let now = Date()
        let texts: Int = entries.reduce(0) { $0 + ($1.minute?.texts ?? 0) }
        let receipt = DrawnFigureReceipt(
            build: DrawnFigureWidgetName.build, made: now, process: process, next: next, entries: entries.count, texts: texts
        )
        kept.withLock { $0[widget.full] = receipt }
        DrawnFigureRecords.write(receipt, to: DrawnFigureRecords.fileURL(of: widget, suffix: suffix))
        return now
    }

    /// WidgetKit draws `entry`, showing `picture` (nil: the painted scene). A placeholder and a snapshot are no part of a timeline.
    @MainActor
    static func drew(_ entry: DrawnFigureEntry, _ picture: DrawnFigurePicture?, of widget: DrawnFigureWidgetName) {
        guard let place = entry.place else { return }
        let still: String?
        if let picture { still = picture.still?.inWords } else { still = "not drawn" }
        let receipt: DrawnFigureReceipt? = kept.withLock { kept in
            guard var receipt = kept[widget.full], receipt.made == place.made, receipt.drew(place.index, still: still) else { return nil }
            kept[widget.full] = receipt
            return receipt
        }
        guard let receipt else { return }
        DrawnFigureRecords.write(receipt, to: DrawnFigureRecords.fileURL(of: widget, suffix: suffix))
        if place.index == receipt.entries - 1 { DrawnFigureRequestLog.drawn(widget, receipt) }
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

    static func timeline(_ widget: DrawnFigureWidgetName, entries: [DrawnFigureEntry], weight: DrawnFigureWeight, started: Date) {
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        let startsStill: Bool = entries.first?.holds != nil
        let first: String = startsStill ? "starts still" : "moves at once"
        let count: Int = entries.count
        let day: String = weight.rawValue
        logger.notice("timeline \(widget.full, privacy: .public): \(count) entries, \(first, privacy: .public), \(day, privacy: .public), in \(elapsed) ms")
        record(.timeline(
            widget: widget.kind, size: widget.size, entries: count, startsStill: startsStill, build: DrawnFigureWidgetName.build,
            started: started, at: answered
        ))
    }

    /// The last entry of a timeline is drawn: how many of them were, what the timeline weighs, and whether he moves in it
    /// (tools/widget-sim-check.sh reads the line).
    static func drawn(_ widget: DrawnFigureWidgetName, _ receipt: DrawnFigureReceipt) {
        let counts = "\(receipt.drawn.count) of \(receipt.entries) entries, \(receipt.texts) texts"
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(Date().timeIntervalSince(receipt.made))
        let shown: String = receipt.still ?? "he moves"
        logger.notice("drawn \(widget.full, privacy: .public): \(counts, privacy: .public), \(shown, privacy: .public), after \(elapsed) ms")
    }

    /// `control`: which of the two on him the finger found (`TouchHimIntent.Control`); tools/widget-sim-check.sh reads the line.
    static func touch(_ widget: DrawnFigureWidgetName, through control: String, at date: Date) {
        logger.notice("touch \(widget.full, privacy: .public) through the \(control, privacy: .public)")
        record(.touch(widget: widget.kind, size: widget.size, build: DrawnFigureWidgetName.build, at: date))
    }

    /// Into the stopwatch, in the Internal build, whose Settings show it.
    private static func record(_ event: DrawnFigureStopwatch.Event) {
        #if LONGROAD_MOTION_TEST
        DrawnFigureStopwatchLog.record(event)
        #endif
    }
}
