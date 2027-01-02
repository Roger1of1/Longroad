import Foundation
import os
import SceneRendering
import Storage
import Synchronization
import VitalsCore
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

/// What each drawn widget gave the system last, a small file a widget, so that the next timeline goes on where this one is. In the App Group
/// container's Library/Caches, not backed up: the record names how old he looked and what he did, which came from the person's day, so the
/// app's Delete All Data removes it (App/Home/DrawnFigure.swift, `DrawnFigureRecordFiles`, the same names). A plain file, not a default: no
/// reason to declare. One that cannot be read (before the first unlock, purged by the system) is a widget that has shown nothing yet.
enum DrawnFigureRecords {
    static let prefix = "drawn-figure-life."

    static func fileURL(of widget: DrawnFigureWidgetName, suffix: String = ".json") -> URL? {
        guard let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier) else { return nil }
        let caches: URL = container.appendingPathComponent("Library/Caches", isDirectory: true)
        return caches.appendingPathComponent(prefix + widget.full + suffix, isDirectory: false)
    }

    static func last<Record: Decodable>(_ record: Record.Type, of widget: DrawnFigureWidgetName) -> Record? {
        read(record, from: fileURL(of: widget))
    }

    static func keep<Record: Encodable>(_ record: Record, of widget: DrawnFigureWidgetName) {
        write(record, to: fileURL(of: widget))
    }

    /// Whether it is there and cannot be read: nobody has unlocked the phone since it started (Data Protection, as `SceneWidgetStoreGate.unreadable`).
    static func isLocked(_ widget: DrawnFigureWidgetName) -> Bool {
        guard let url = fileURL(of: widget), FileManager.default.fileExists(atPath: url.path) else { return false }
        return (try? Data(contentsOf: url)) == nil
    }

    static func read<Kept: Decodable>(_ kept: Kept.Type, from url: URL?) -> Kept? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(kept, from: data)
    }

    /// false: it could not be written.
    @discardableResult
    static func write<Kept: Encodable>(_ kept: Kept, to url: URL?) -> Bool {
        guard let url, let data = try? JSONEncoder().encode(kept) else { return false }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return (try? data.write(to: url, options: .atomic)) != nil
    }
}

/// What became of each drawn widget's last timeline (`DrawnFigureReceipt`, 29 December 2026), beside its record: how many entries it has, and
/// which of them WidgetKit has drawn. Where one was not drawn to its end the next one holds less; and the app's diagnostics report lists them, so
/// that a widget that stands still says why (App/Home/DrawnFigure.swift, `DrawnFigureRecordFiles`, the same names).
enum DrawnFigureReceipts {
    static let suffix = ".receipt.json"
    private static let readingSuffix = ".reading.json"
    /// This process, by a name of its own.
    private static let process: String = UUID().uuidString
    /// The receipts of the timelines this process made, by the widget's name.
    private static let kept = Mutex<[String: DrawnFigureReceipt]>([:])
    /// Whether the last mark this process left could be written; if not, no receipt can be either.
    private static let keeps = Mutex<Bool>(true)

    static func next(of widget: DrawnFigureWidgetName, now: Date) -> DrawnFigureReceipt.Next {
        let last: DrawnFigureReceipt? = DrawnFigureRecords.read(
            DrawnFigureReceipt.self, from: DrawnFigureRecords.fileURL(of: widget, suffix: suffix)
        )
        let keeps: Bool = self.keeps.withLock { $0 }
        return DrawnFigureReceipt.next(after: last, build: DrawnFigureWidgetName.build, process: process, keeps: keeps, now: now)
    }

    /// The day is being read for `widget` (`DrawnFigureReading`): the mark this process leaves.
    static func reads(_ widget: DrawnFigureWidgetName) -> DrawnFigureReading {
        let url: URL? = DrawnFigureRecords.fileURL(of: widget, suffix: readingSuffix)
        let last: DrawnFigureReading? = DrawnFigureRecords.read(DrawnFigureReading.self, from: url)
        let mark = DrawnFigureReading(after: last, build: DrawnFigureWidgetName.build, process: process)
        let isWritten: Bool = DrawnFigureRecords.write(mark, to: url)
        keeps.withLock { $0 = isWritten }
        return mark
    }

    /// It has been read, and what he does is worked out: the mark goes.
    static func hasRead(_ widget: DrawnFigureWidgetName) {
        guard let url = DrawnFigureRecords.fileURL(of: widget, suffix: readingSuffix) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Where an entry stands in the timeline that was made at `made`.
    struct Place: Sendable, Equatable {
        let made: Date
        let index: Int
    }

    /// A timeline of so many entries, with so many texts in all of them, is given to the system now: when, by which its entries are known.
    static func begin(_ entries: Int, texts: Int, of widget: DrawnFigureWidgetName, next: DrawnFigureReceipt.Next) -> Date {
        let now = Date()
        let receipt = DrawnFigureReceipt(build: DrawnFigureWidgetName.build, made: now, process: process, next: next, entries: entries, texts: texts)
        kept.withLock { $0[widget.full] = receipt }
        DrawnFigureRecords.write(receipt, to: DrawnFigureRecords.fileURL(of: widget, suffix: suffix))
        return now
    }

    /// WidgetKit draws the entry at `place`. `still`: why he stands still in it, in one word; nil: he moves. A placeholder and a snapshot are no
    /// part of a timeline and have no place.
    @MainActor
    static func drew(_ place: Place?, still: String?, of widget: DrawnFigureWidgetName) {
        guard let place else { return }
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

    static func timeline(_ widget: DrawnFigureWidgetName, entries: Int, startsStill: Bool, weight: DrawnFigureWeight, started: Date) {
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        let first: String = startsStill ? "starts still" : "moves at once"
        let day: String = weight.rawValue
        logger.notice("timeline \(widget.full, privacy: .public): \(entries) entries, \(first, privacy: .public), \(day, privacy: .public), in \(elapsed) ms")
        record(.timeline(
            widget: widget.kind, size: widget.size, entries: entries, startsStill: startsStill, build: DrawnFigureWidgetName.build,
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
