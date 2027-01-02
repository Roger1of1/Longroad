import Foundation
import SceneRendering
import Storage
import VitalsCore
import WidgetCore
import WidgetKit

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
                let texts: Int = entries.reduce(0) { $0 + ($1.minute?.texts ?? 0) }
                let made: Date = DrawnFigureReceipts.begin(entries.count, texts: texts, of: widget, next: next)
                for index in entries.indices { entries[index].place = DrawnFigureReceipts.Place(made: made, index: index) }
            }
            DrawnFigureRequestLog.timeline(
                widget, entries: entries.count, startsStill: entries.first?.holds != nil, weight: next.weight, started: started
            )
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
                record: DrawnFigureRecords.last(DrawnFigureRecord.self, of: widget), touch: touch, choice: picked?.choice(in: clips) ?? choice, weight: weight, since: since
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
