import Foundation
import SceneEngine
import SceneRendering
import Storage
import VitalsCore
import WidgetCore
import WidgetKit

/// His day on the Home Screen, in one film (1 January 2027, D-UI-35; WidgetCore's `DrawnFilmLife` works it out, this asks for it): the app's snapshot
/// as the widget without words shows it, what the widget gave the system last, and the last touch on him.
///
/// It never waits for the app, and it asks for the next timeline after two hours; where the widget has just come, after five minutes, until the system
/// has drawn one of its timelines to the end. He moves in every entry of one, the first one too; the placeholder and the gallery show the sample's
/// picture, no one's data, drawn unredacted (`SceneEntry.isSample`), in which he stands still. And he moves where his day cannot be read
/// (`DrawnFigureReading`).
struct DrawnFilmTimelineProvider: TimelineProvider {
    let kind: String
    /// Where the day comes from: the app's snapshot. The Internal build's touch test gives a made-up one (`TouchTestDay`).
    var day: @Sendable () async -> SceneWidgetTimeline = { await WidgetStoreAccess.loader().timeline() }
    /// Who does what all the time, whatever the day; nil: his day as it is. The touch test's old man is always out walking.
    var choice: DrawnFilmMood?

    func placeholder(in context: Context) -> DrawnFilmTimelineEntry {
        let started = Date()
        let entry: DrawnFilmTimelineEntry = Self.sample(at: started, on: Picture(context))
        DrawnFigureRequestLog.placeholder(DrawnFigureWidgetName(kind: kind, family: context.family), started: started)
        return entry
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (DrawnFilmTimelineEntry) -> Void) {
        let started = Date()
        let widget = DrawnFigureWidgetName(kind: kind, family: context.family)
        let picture = Picture(context)
        guard !context.isPreview else {
            let entry: DrawnFilmTimelineEntry = Self.sample(at: started, on: picture)
            DrawnFigureRequestLog.snapshot(widget, preview: true, started: started)
            completion(entry)
            return
        }
        let day = self.day
        let choice: DrawnFilmMood? = self.choice
        Task {
            let timeline: SceneWidgetTimeline = await Self.read(day, for: widget)
            let next = DrawnFigureReceipt.Next(weight: .whole, since: .distantPast)
            let shown: [DrawnFilmTimelineEntry] = Self.answer(widget, on: picture, day: timeline, choice: choice, next: next, now: Date()).entries
            DrawnFigureReceipts.hasRead(widget)
            var entry: DrawnFilmTimelineEntry = shown.first ?? Self.sample(at: Date(), on: picture)
            entry.isHeld = true
            DrawnFigureRequestLog.snapshot(widget, preview: false, started: started)
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<DrawnFilmTimelineEntry>) -> Void) {
        let started = Date()
        let widget = DrawnFigureWidgetName(kind: kind, family: context.family)
        let picture = Picture(context)
        let day = self.day
        let choice: DrawnFilmMood? = self.choice
        Task {
            let timeline: SceneWidgetTimeline = await Self.read(day, for: widget)
            let next: DrawnFigureReceipt.Next = DrawnFigureReceipts.next(of: widget, now: Date())
            let answer: Answer = Self.answer(widget, on: picture, day: timeline, choice: choice, next: next, now: Date())
            DrawnFigureReceipts.hasRead(widget)
            var entries: [DrawnFilmTimelineEntry] = answer.entries
            if let record = answer.record {
                DrawnFigureRecords.keep(record, of: widget)
                let made: Date = DrawnFigureReceipts.begin(entries.count, texts: answer.timers, of: widget, next: next)
                for index in entries.indices { entries[index].place = DrawnFigureReceipts.Place(made: made, index: index) }
            }
            DrawnFigureRequestLog.timeline(widget, entries: entries.count, startsStill: false, weight: next.weight, started: started)
            #if LONGROAD_MOTION_TEST
            DrawnFilmLog.keep(entries, of: widget)
            #endif
            completion(Timeline(entries: entries, policy: .after(answer.reload)))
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
    private static var picked: DrawnFilmPick? {
        #if LONGROAD_MOTION_TEST
        DrawnFilmPickSwitch.pick
        #else
        nil
        #endif
    }

    private struct Answer {
        let entries: [DrawnFilmTimelineEntry]
        let reload: Date
        /// What this timeline gives the system, and the timers of all its entries; nil where he cannot be drawn.
        var record: DrawnFilmRecord?
        var timers = 0
    }

    /// Which picture of the scene the widget is, and how large the system draws it: how much of the road it shows goes by that.
    private struct Picture: Sendable {
        let canvas: SceneCanvas
        let size: CGSize

        init(_ context: Context) {
            canvas = context.family == .systemMedium ? .systemMedium : .systemSmall
            size = context.displaySize
        }

        /// Of whoever walks up the road or down it, only what can be seen is made into texts.
        func edges(of film: DrawnFilm) -> @Sendable (SlopeTier) -> DrawnFilmEdges {
            let picture: Picture = self
            return { slope in film.edges(canvas: picture.canvas, slope: slope, size: picture.size) }
        }
    }

    /// `next`: how much this phone draws, how long a timeline it gets, and since when the widget is there.
    private static func answer(
        _ widget: DrawnFigureWidgetName, on picture: Picture, day: SceneWidgetTimeline, choice: DrawnFilmMood?, next: DrawnFigureReceipt.Next,
        now: Date
    ) -> Answer {
        let calendar: Calendar = .autoupdatingCurrent
        // (A change of the person is asked of the widget of the day. Beside it the touch test's old man walks on.)
        let picked: DrawnFilmPick? = Self.picked.flatMap { $0.leaves != nil && choice != nil ? nil : $0 }
        let alone: SceneWidgetTimeline = Self.day(day, for: picked, now: now).alone(calendar: calendar)
        let touch: WidgetTouch? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).flatMap { defaults in
            WidgetTouch.stored(widget: widget.full, in: defaults)
        }
        let last: DrawnFilmRecord? = DrawnFigureRecords.last(DrawnFilmRecord.self, of: widget)
        guard let film = DrawnFilmTable.film,
              let life = DrawnFilmLife(
                  alone, film: film, edges: picture.edges(of: film), calendar: calendar, language: WidgetLanguage.current, now: now,
                  build: DrawnFigureWidgetName.build, record: last, isLocked: last == nil && DrawnFigureRecords.isLocked(widget), touch: touch,
                  weight: next.weight, pace: next.pace, choice: choice, pick: picked, since: next.since,
                  age: { picture in WidgetStoreAccess.figureAge(for: picture.parameters, at: picture.date) }
              )
        else {
            // No film: the painted scene, asked for again as often.
            let entries: [DrawnFilmTimelineEntry] = SceneTimelineProvider.entries(day).map { DrawnFilmTimelineEntry(scene: $0, film: nil) }
            return Answer(entries: entries, reload: now.addingTimeInterval(DrawnFilmLife.renewal))
        }
        let scenes: [SceneEntry] = SceneTimelineProvider.entries(alone.pictures(under: life.entries))
        let entries: [DrawnFilmTimelineEntry] = zip(scenes, life.entries).map { scene, shown in
            DrawnFilmTimelineEntry(scene: scene, film: shown, weight: life.weight, answers: life.answers, pick: picked)
        }
        let timers: Int = life.entries.reduce(0) { $0 + film.timers(of: $1, life.weight) }
        return Answer(entries: entries, reload: life.reload, record: life.record, timers: timers)
    }

    /// The day a tester's pick is shown on: the day as it is, and where there is none yet, as on a simulator, the gallery's clear one, on a road that is
    /// known, where people have their shadows.
    private static func day(_ day: SceneWidgetTimeline, for pick: DrawnFilmPick?, now: Date) -> SceneWidgetTimeline {
        guard pick != nil, day.entries.first?.placeholder != nil else { return day }
        return SceneWidgetTimeline(entries: [.gallerySamplePicture(at: now)], policy: .never)
    }

    /// The gallery's made-up picture with the child out walking in it, standing still: built from the bundle alone, at once.
    private static func sample(at date: Date, on picture: Picture) -> DrawnFilmTimelineEntry {
        let scene: SceneWidgetEntry = .gallerySamplePicture(at: date)
        let life: DrawnFilmLife? = DrawnFilmTable.film.flatMap { film in
            DrawnFilmLife(
                SceneWidgetTimeline(entries: [scene], policy: .never), film: film, edges: picture.edges(of: film), calendar: .autoupdatingCurrent,
                language: WidgetLanguage.current, now: date, build: DrawnFigureWidgetName.build, choice: DrawnFilmMood(age: .child, doing: .walk)
            ) { _ in .child }
        }
        return DrawnFilmTimelineEntry(scene: SceneEntry(content: scene, isSample: true), film: life?.entries.first, isHeld: true)
    }
}
