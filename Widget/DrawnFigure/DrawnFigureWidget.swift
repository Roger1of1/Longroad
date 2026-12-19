#if LONGROAD_FREE
import CoreText
import Foundation
import ImageIO
import os
import SceneEngine
import SceneRendering
import Storage
import SwiftUI
import VitalsCore
import Synchronization
import WidgetCore
import WidgetKit

/// The drawn-figure widget (D-UI-21, 16 November 2026: AI-made frames are allowed for the figure; WidgetCore's
/// `DrawnFigureDrawing`): a prototype until 18 December 2026, since then the Hillside Walker's Home Screen widget in the builds
/// that have it (the last paragraph). Compiled and registered only in the Internal and Beta builds (`LONGROAD_FREE`,
/// `LongroadWidgetBundle`): project.yml leaves its drawings, its clips' fonts and their table out of the Release and Debug
/// bundles and gives Internal and Beta the widget Info.plist that registers the fonts (`Info-Prototype.plist`), and
/// tools/check-release-harness.sh looks for its kind, its diagnostic's words and its fonts in Release and for its tables,
/// drawings and registered fonts in Internal's and Beta's widget.
///
/// The Hillside Walker's picture (`SceneWidget`: the same provider, entries and views), on the Home Screen only, with the figure
/// drawn as one of six stills instead of the rig's figure (SceneRendering's `sceneDrawnFigure`), chosen by the entry's posture,
/// energy band and `recovering`. Four stills are AI-made; the walking one is the illustrator's own hand-painted child, not
/// generated (`Widget/DrawnFigure/PROVENANCE.md`). A drawing that cannot be read leaves the rig's figure, with a fault in the log
/// (`DrawnFigureArt`). Since 28 November 2026 the day's age chooses too: the table's drawn packs (an age's action, WidgetCore's
/// `DrawnFigurePack`) play by the one table of `DrawnFigurePlays` (a grown-up's or an older man's day that body's loop, a running
/// child his run) wherever the table holds the pack; none leaves the child's drawings exactly as before. On 28 November 2026 the
/// table holds seven packs; the older man's walk is still being drawn, so his walking and running days play the child's drawings
/// until it is baked. The beta builds' clip preview (`DrawnFigureClipPreviewSwitch`) can pick any pack the table holds.
///
/// It moves (18 November 2026; Roger, after TestFlight 1826.2: "手机桌面上的widget完全不在动"): each drawing plays its sequence or
/// its own baked loop (`DrawnFigureDrawing.sequence`, `.loop`) continuously at the still's place, small or medium, on relay lanes
/// (`DrawnFigureClipView`; the loops since 20 November 2026, the outside review's W-1). It plays in every Home Screen style, the
/// tinted and clear ones as a one-ink figure, in StandBy, under Low Power Mode, over a sketch and over a placeholder (Roger, 20
/// November 2026: "w3不要停，别管低电量"); the still stays only for the kill switch (the beta Settings' row, `DrawnFigureMotionSwitch`,
/// the review's W-4), Reduce Motion, Always-On, and a clip the bundle cannot play (its table, its clip or one of its fonts missing)
/// (`DrawnFigureMotion`). A line says which, and why (`DrawnFigureDiagnostic`), so a look at the phone tells the cause: over a
/// still, at the top of the painted scene, whose caption and focus button are at the bottom (the review's W-11). Over the moving
/// picture it is not drawn since 2 December 2026 (Roger: "下面还有那一行字遮住", it covered the figure's feet): its words are the
/// picture's accessibility label there (`DrawnFigureLightScene.words`), which VoiceOver and the simulator check read. The timeline
/// is the scene widget's: the clip needs no reload, and the drawing follows the app's snapshot exactly as the Hillside Walker's
/// figure does (same provider, same entries, same reloads).
///
/// While a clip plays, the picture is light (18 November 2026; Roger, TestFlight 1962.2: the prototype was a black box on his
/// phone, with no crash and no memory kill of the widget, while the motion test, a plain sky and the loop alone, moved): the
/// painted scene's sky, ground and sky's piece, each one plain picture with nothing over the clip (since 4 December 2026, Roger:
/// "完全没有显示天气的效果"; until then a plain gradient and the line), and the clip at the still's place and scale, bent to the
/// slope (`DrawnFigureLightScene`, SceneRendering's `SceneDrawnLightView`), instead of the painted scene with its caption and buttons;
/// a placeholder's caption ("Open Longroad", the review's W-10) is laid at its top. The painted scene stays wherever the still is
/// drawn. Until 20 November 2026 each drawn entry left a breadcrumb in the App Group, which nothing read (the review's W-13: the
/// app removes them, `DrawnFigure.clearWidgetBreadcrumbs`).
///
/// Its own timeline since 23 November 2026 (`DrawnFigureTimelineProvider`; Roger, TestFlight 2062.2: "过几天widget会变黑要点进去再
/// 出来才能继续", and "一开始下载进去会黑屏，卡住好几秒才正常"): the Hillside Walker's entries, renewed within three hours (a
/// placeholder within one) and anchored at every UTC day's start, so it never waits for the app (`DrawnFigureTimeline`); and a
/// timeline it has not drawn moving lately starts with the still for a few seconds, so a cold start shows the drawing, not black.
///
/// Its placeholder unredacted since 26 November 2026 (Roger, TestFlight 2153.2: "黑屏，然后一个方块儿，然后过几秒才能显示正常的
/// 画面"): WidgetKit draws `placeholder(in:)` before the first timeline under `.redacted(reason: .placeholder)`, which masked the
/// still (an image) into a grey block and the diagnostic line into a bar. The placeholder is the gallery's sample, no one's data,
/// drawn as it is (`unredactedSample(_:)`), so the first picture after adding the widget is the finished still.
///
/// Its cold start since 27 November 2026 (Roger, TestFlight 2171.2: the picture at once, then a long, unpredictable wait before
/// it moved, and a jump when it did; "要保证这个打开的体验要丝滑"): one second of the still, not eight, and that still is the
/// clip's own first frame (WidgetCore's `DrawnFigureStartFrame`), at the clip's place and scale, so the move begins with no
/// visible switch; the drawing's still only where that frame cannot be drawn. Each request and each entry drawn is timed into the
/// App Group (`DrawnFigureStopwatchLog`), which the beta Settings show ("Widget start times (beta)").
///
/// The Hillside Walker's Home Screen widget in these builds since 18 December 2026 (Roger, asked which of the two widgets is the
/// finished one: "只留会动的"): the gallery shows it under the Hillside Walker's own name and description (`WidgetCopy`; until
/// then "Longroad — drawn figure (prototype)" and a sentence of its own), and `SceneWidget` keeps only its Lock Screen sizes
/// there, so the Home Screen gallery has one Hillside Walker, the one that moves. Its kind keeps the word "prototype": a stored
/// name, so a drawn widget already on a Home Screen stays where it is through the update. The simulator check's tag for it, the
/// diagnostic's subject and the stopwatch's kind constant keep the word with it. The public Release build has none of this: its
/// Hillside Walker is the painted scene in all five sizes.
struct DrawnFigureWidget: Widget {
    static let kind = "com.longroad.app.widget.drawn-prototype"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: DrawnFigureTimelineProvider(kind: Self.kind)) { entry in
            DrawnFigureEntryView(entry: entry)
                .unredactedSample(entry.scene.isSample)
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        // The Hillside Walker's name and description (18 December 2026): in these builds this is its Home Screen widget.
        .configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))
        .description(WidgetCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

/// One entry of the prototype's timeline: the Hillside Walker's entry, and whether it is the first second of a cold timeline,
/// drawn as the clip's first frame (`DrawnFigureTimeline.warmUp`, `DrawnFigureStartFrame`).
struct DrawnFigureEntry: TimelineEntry {
    let scene: SceneEntry
    /// The still, no timers: the first entry of a timeline the widget has not drawn moving lately, the placeholder and the
    /// gallery's.
    var startsStill: Bool = false
    /// When the moving entry that follows a cold timeline's first one starts (`DrawnFigureTimeline.movingFrom`, or the next
    /// entry's date where that comes sooner): the first frame is the frame due then. Nil where no moving entry follows (the
    /// placeholder, a snapshot): `DrawnFigureTimeline.firstFrameDate` takes a second after the entry's date.
    var movesAt: Date?

    var date: Date { scene.date }
    var relevance: TimelineEntryRelevance? { scene.relevance }
}

/// The prototype's timeline (23 November 2026; Roger, TestFlight 2062.2: the widget black after a few days until the app was
/// opened, and black for several seconds when first put on the Home Screen): the Hillside Walker's (`WidgetStoreAccess`, the
/// same entries and drawing), made a drawn widget's by WidgetCore's `renewedForDrawnFigure` (asked again within three hours, a
/// placeholder within one, never `.never`; an entry at each UTC day's start), and, when this kind and size has not had a moving
/// timeline from this build within a day (`DrawnFigureWarmUp`), its first entry drawn as the clip's first frame and a moving
/// copy a second later (`DrawnFigureTimeline.movingFrom`; 8 s until 27 November 2026). A renewal goes straight to the moving
/// entries, whose lanes count from the same reference all day: nothing restarts. The gallery and the placeholder draw the first
/// frame too: the gallery's sample (`SceneEntry.isSample`), built at once from the bundle (no store; the clips' table and one
/// font), drawn unredacted. Each request is logged and timed (`DrawnFigureRequestLog`).
struct DrawnFigureTimelineProvider: TimelineProvider {
    /// The widget's kind (`DrawnFigureWidget.kind`), for its warm-up mark.
    let kind: String

    func placeholder(in context: Context) -> DrawnFigureEntry {
        let started = Date()
        let entry = DrawnFigureEntry(scene: SceneEntry(content: .gallery(at: started), isSample: true), startsStill: true)
        DrawnFigureRequestLog.placeholder(kind: kind, family: context.family, started: started)
        return entry
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (DrawnFigureEntry) -> Void) {
        let started = Date()
        let kind: String = self.kind
        let family: WidgetFamily = context.family
        let preview: Bool = context.isPreview
        SceneTimelineProvider().getSnapshot(in: context) { scene in
            DrawnFigureRequestLog.snapshot(kind: kind, family: family, preview: preview, started: started)
            completion(DrawnFigureEntry(scene: scene, startsStill: true))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<DrawnFigureEntry>) -> Void) {
        let kind: String = self.kind
        let family: WidgetFamily = context.family
        Task {
            let now = Date()
            let timeline: SceneWidgetTimeline = await WidgetStoreAccess.loader().timeline().renewedForDrawnFigure(now: now)
            var entries: [DrawnFigureEntry] = SceneTimelineProvider.entries(timeline).map { DrawnFigureEntry(scene: $0) }
            let cold: Bool = DrawnFigureWarmUp.startsStill(kind: kind, family: family, now: now)
            if cold, let first = entries.first {
                let next: Date? = entries.count > 1 ? entries[1].date : nil
                let moving: Date? = DrawnFigureTimeline.movingFrom(first: first.date, next: next, now: now)
                entries[0] = DrawnFigureEntry(scene: first.scene, startsStill: true, movesAt: moving ?? next)
                if let moving {
                    let copy = SceneEntry(content: first.scene.content.copy(at: moving), smartStack: first.scene.smartStack)
                    entries.insert(DrawnFigureEntry(scene: copy), at: 1)
                }
            }
            DrawnFigureWarmUp.record(kind: kind, family: family, now: now)
            let policy: TimelineReloadPolicy
            switch timeline.policy {
            case .after(let date): policy = .after(date)
            case .atEnd: policy = .atEnd
            case .never: policy = .after(now.addingTimeInterval(DrawnFigureTimeline.renewal))
            }
            DrawnFigureRequestLog.timeline(kind: kind, family: family, entries: entries.count, startsStill: cold, started: now)
            completion(Timeline(entries: entries, policy: policy))
        }
    }
}

/// When each drawn-figure widget is asked for a picture and how long its answer took (26 November 2026; Roger, TestFlight
/// 2153.2: black, then a box, then the picture a few seconds after adding the widget): one notice per request in the widget's
/// log (subsystem com.longroad.app.widget, category drawn-figure-requests), with the widget's kind and size, the entries'
/// count and milliseconds; nothing of the person's. tools/widget-sim-check.sh saves the run's log beside the screenshots it
/// takes in the first seconds after adding each widget, and Console on a Mac shows the phone's, so the time from adding a
/// widget to its first request (the extension starting) and to its first timeline can be read, not guessed. Since 27 November
/// 2026 each request goes into the stopwatch too (`DrawnFigureStopwatchLog`), which the phone shows without a Mac. Internal and
/// Beta only, like both widgets.
enum DrawnFigureRequestLog {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure-requests")

    static func placeholder(kind: String, family: WidgetFamily, started: Date) {
        let size: String = DrawnFigureWarmUp.size(family)
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        logger.notice("placeholder \(kind, privacy: .public) \(size, privacy: .public) in \(elapsed) ms")
        DrawnFigureStopwatchLog.record(
            .placeholder(widget: kind, size: size, build: DrawnFigureWarmUp.build, started: started, at: answered)
        )
    }

    static func snapshot(kind: String, family: WidgetFamily, preview: Bool, started: Date) {
        let size: String = DrawnFigureWarmUp.size(family)
        let source: String = preview ? "gallery" : "live"
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        logger.notice("snapshot \(kind, privacy: .public) \(size, privacy: .public) \(source, privacy: .public) in \(elapsed) ms")
        DrawnFigureStopwatchLog.record(
            .snapshot(widget: kind, size: size, gallery: preview, build: DrawnFigureWarmUp.build, started: started, at: answered)
        )
    }

    static func timeline(kind: String, family: WidgetFamily, entries: Int, startsStill: Bool, started: Date) {
        let size: String = DrawnFigureWarmUp.size(family)
        let first: String = startsStill ? "starts still" : "moves at once"
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        logger.notice(
            "timeline \(kind, privacy: .public) \(size, privacy: .public): \(entries) entries, \(first, privacy: .public), in \(elapsed) ms"
        )
        let event: DrawnFigureStopwatch.Event = .timeline(
            widget: kind, size: size, entries: entries, startsStill: startsStill, build: DrawnFigureWarmUp.build, started: started,
            at: answered
        )
        DrawnFigureStopwatchLog.record(event)
    }
}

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
/// restart) loses that event and nothing else. Internal and Beta only; the file's name is a Release-only needle of
/// tools/check-release-harness.sh.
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

/// When each drawn widget kind and size last had a moving timeline, and from which build (23 November 2026,
/// `DrawnFigureTimeline.startsStill`): a small property list in the widget extension's own Caches (not the App Group: the app
/// never reads it, and a backup or Delete All Data has nothing of the person's to keep or clear in it). A file, not the
/// extension's standard defaults: `UserDefaults` is a required-reason API, and the widget's privacy manifest declares the App
/// Group's reason only (PrivacyManifestGuardTests); plain file reads and writes need no reason. Unreadable (before the first
/// unlock after a restart) or purged by the system reads as never, so that timeline starts with the still.
enum DrawnFigureWarmUp {
    static func key(kind: String, family: WidgetFamily) -> String {
        "drawnFigure.moving." + kind + "." + size(family)
    }

    /// The widget's size as the record and the request log name it.
    static func size(_ family: WidgetFamily) -> String {
        switch family {
        case .systemSmall: "small"
        case .systemMedium: "medium"
        default: "other"
        }
    }

    /// The bundle's build (`CFBundleVersion`): a new build starts with the still once, as an install or an update does.
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    }

    /// The record's file in the extension's Caches; nil if the system gives no Caches directory.
    static var fileURL: URL? {
        let caches: URL? = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        return caches?.appendingPathComponent("DrawnFigureWarmUp.plist", isDirectory: false)
    }

    /// Every kind and size's record, keyed by `key(kind:family:)`; empty when the file is missing or cannot be read.
    static func records() -> [String: Any] {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return [:] }
        let object: Any? = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return object as? [String: Any] ?? [:]
    }

    static func startsStill(kind: String, family: WidgetFamily, now: Date) -> Bool {
        let stored: [String: Any]? = records()[key(kind: kind, family: family)] as? [String: Any]
        let lastDate: Date? = (stored?["at"] as? Double).map { Date(timeIntervalSince1970: $0) }
        return DrawnFigureTimeline.startsStill(lastBuild: stored?["build"] as? String, lastDate: lastDate, build: build, now: now)
    }

    /// Two timelines written at once can lose one record; that widget then starts with the still once more, nothing worse.
    static func record(kind: String, family: WidgetFamily, now: Date) {
        guard let url = fileURL else { return }
        var all: [String: Any] = records()
        let entry: [String: Any] = ["build": build, "at": now.timeIntervalSince1970]
        all[key(kind: kind, family: family)] = entry
        guard let data = try? PropertyListSerialization.data(fromPropertyList: all, format: .binary, options: 0) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}

/// The scene widget's view for the entry with the entry's drawn still in the environment; where its clip plays, the light picture
/// with the clip instead (`DrawnFigureLightScene`); the diagnostic line at the bottom edge of the light picture, at the top of the
/// painted scene (its caption and focus button are at the bottom).
struct DrawnFigureEntryView: View {
    let entry: DrawnFigureEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground

    var body: some View {
        let scene: SceneEntry = entry.scene
        let parameters: SceneParameters = scene.content.parameters
        let environment: DrawnFigureMotion.Environment = motionEnvironment
        // A drawn pack where the table holds one for the day (28 November 2026, `DrawnFigurePlays`): the beta builds' clip
        // preview (`DrawnFigureClipPreviewSwitch`) where one is chosen, else the scene's state at the age the rig's body is drawn
        // at. No pack: today's choice below, exactly as before the packs.
        let age: FigureAgeLevel? = WidgetStoreAccess.figureAge(for: parameters, at: scene.date)
        let chosen: DrawnFigurePack? = DrawnFigureClipPreviewSwitch.chosen
        if let play = DrawnFigureArt.play(parameters: parameters, age: age, chosen: chosen) {
            packBody(play, scene: scene, environment: environment, chosen: chosen == play.pack)
        } else {
            drawingBody(scene: scene, environment: environment)
        }
    }

    /// The play `play` (a pack, an age's action: the grown-up's walk, the child's run; or since 2 December 2026 a cycle, an
    /// age's period that rests and acts: the tired child's seat) in the light picture where it plays (the first step of its play:
    /// several steps in a row are baked as a cycle, not played by entries). A cold timeline's first second starts, as a drawing's
    /// clip does since 27 November 2026, on the play's own first frame (`DrawnFigureArt.firstFrameMotion(_:at:)`,
    /// `DrawnFigureStartFrame`), so the move begins with no visible switch. Where a still is drawn instead (the environment's,
    /// a play the bundle cannot play, or a first frame that cannot be drawn), a child's play keeps the child's still (his
    /// drawing for the scene, as before), and the older bodies, which have no drawn still, the painted scene with the rig's
    /// figure at the day's age (`LayeredSceneView`'s body, `WidgetStoreAccess.figureBody`).
    @ViewBuilder
    private func packBody(
        _ play: DrawnFigurePlay, scene: SceneEntry, environment: DrawnFigureMotion.Environment, chosen: Bool
    ) -> some View {
        let pack: DrawnFigurePack = play.pack
        let parameters: SceneParameters = scene.content.parameters
        let drawing = DrawnFigureDrawing(parameters: parameters)
        let childStill: Bool = pack.age == .child
        let wanted: DrawnFigureMotion.Decision = DrawnFigureMotion.decide(play: play, environment: environment)
        let moving: DrawnFigureMotion.Decision = play.isCycle ? .playCycle(pack) : .playPack(pack)
        let plays: Bool = wanted == moving
        // A cold timeline's first second (`DrawnFigureTimeline.warmUp`; the placeholder's and a snapshot's picture too): the
        // frame the play's moving entry starts on, one glyph of one lane's font and no timers, at the play's own place in the
        // light picture, as for a drawing's clip. Where that frame cannot be drawn: the child's still in the light picture (where
        // it can be read, as for his drawings); for an older body the painted scene's rig. No other font is asked about.
        let startsStill: Bool = entry.startsStill && plays
        let firstFrame: SceneDrawnFigure.Motion? = startsStill ? DrawnFigureArt.firstFrameMotion(
            play, at: DrawnFigureTimeline.firstFrameDate(entry: scene.date, movesAt: entry.movesAt)
        ) : nil
        let stillInstead: SceneDrawnFigure.Motion? = startsStill && firstFrame == nil && childStill
            ? DrawnFigureArt.stillMotion(drawing) : nil
        let warmingUp: SceneDrawnFigure.Motion? = firstFrame ?? stillInstead
        let startingUp: Bool = childStill ? warmingUp != nil : startsStill
        let availability: DrawnFigureMotion.Availability = plays && !startingUp ? DrawnFigureArt.availability(play) : .ready
        let resolved: DrawnFigureMotion.Decision = play.isCycle
            ? DrawnFigureMotion.resolve(wanted, cycleAvailability: availability)
            : DrawnFigureMotion.resolve(wanted, packAvailability: availability)
        let decision: DrawnFigureMotion.Decision = startingUp ? .still(.startingUp) : resolved
        let motion: SceneDrawnFigure.Motion? = warmingUp ?? DrawnFigureArt.motion(for: decision, date: scene.date)
        let drawn: SceneDrawnFigure? = motion == nil && childStill ? DrawnFigureArt.figure(for: parameters) : nil
        let diagnostic = DrawnFigureDiagnostic(
            subject: .prototype, decision: decision, environment: environment,
            stillMissing: motion == nil && childStill && drawn == nil, placeholder: scene.content.placeholder,
            lanes: DrawnFigureArt.lanes(decision), holdLanes: DrawnFigureArt.holdLanes(decision), firstFrame: firstFrame != nil,
            clipChosen: chosen
        )
        let line: String = diagnostic.line(WidgetLanguage.current)
        // The stopwatch (27 November 2026): this entry drawn, once, and what it showed, as for a drawing's clip; the pack's name
        // only where it was picked in the beta Settings (the day's own choice would name the day's age and state, which the record
        // never holds).
        let shown: DrawnFigureStopwatch.Picture = firstFrame != nil ? .firstFrame : (warmingUp == nil && motion != nil ? .moving : .still)
        let _: Void = DrawnFigureStopwatchLog.rendered(
            kind: DrawnFigureWidget.kind, family: family, entry: scene.date, startsStill: entry.startsStill, picture: shown,
            clip: chosen ? pack.rawValue : nil
        )
        // The line is drawn only over a still, at the top; over the moving picture its words are the picture's accessibility
        // label (2 December 2026; Roger: "下面还有那一行字遮住", the line covered the figure's feet and the ground).
        Group {
            if let motion {
                DrawnFigureLightScene(
                    entry: scene, motion: motion, words: line,
                    landing: SceneDrawnLanding.landing(posture: parameters.posture, age: SceneFrameAge(bodyAge: pack.age.rawValue)),
                    figureBody: WidgetStoreAccess.figureBody(level: pack.age)
                )
            } else {
                SceneEntryView(entry: scene)
                    .environment(\.sceneDrawnFigure, drawn)
                    .overlay(alignment: .top) {
                        DrawnFigureDiagnosticLine(text: line)
                    }
            }
        }
    }

    /// Today's choice (until 28 November 2026 the only one): the scene's drawing, its sequence or loop where it plays.
    @ViewBuilder
    private func drawingBody(scene: SceneEntry, environment: DrawnFigureMotion.Environment) -> some View {
        let parameters: SceneParameters = scene.content.parameters
        let drawing = DrawnFigureDrawing(parameters: parameters)
        let wanted: DrawnFigureMotion.Decision = DrawnFigureMotion.decide(drawing: drawing, environment: environment)
        let plays: Bool = wanted == .play(drawing.loop)
        // A cold timeline's first second (`DrawnFigureTimeline.warmUp`; the placeholder's and a snapshot's picture too): since 27
        // November 2026 the frame the clip's moving entry starts on, one glyph of one lane's font and no timers, at the clip's
        // own place in the light picture (`DrawnFigureStartFrame`), so the move begins with no visible switch; the drawing's
        // still there (23 November 2026) only where that frame cannot be drawn. No other font is asked about.
        let startsStill: Bool = entry.startsStill && plays
        let firstFrame: SceneDrawnFigure.Motion? = startsStill ? DrawnFigureArt.firstFrameMotion(
            drawing, at: DrawnFigureTimeline.firstFrameDate(entry: scene.date, movesAt: entry.movesAt)
        ) : nil
        let warmingUp: SceneDrawnFigure.Motion? = startsStill ? (firstFrame ?? DrawnFigureArt.stillMotion(drawing)) : nil
        // Only the clip that would play is asked about (23 November 2026: until then every clip's fonts were checked at the
        // first render): the sequence, and the loop only where the sequence cannot play.
        let sequenceAvailability: DrawnFigureMotion.Availability? = plays && warmingUp == nil
            ? drawing.sequence.map { DrawnFigureArt.availability($0) } : nil
        let loopAvailability: DrawnFigureMotion.Availability = !plays || warmingUp != nil || sequenceAvailability == .ready
            ? .ready : DrawnFigureArt.availability(drawing.loop)
        let decision: DrawnFigureMotion.Decision = warmingUp != nil ? .still(.startingUp) : DrawnFigureMotion.resolve(
            wanted, drawing: drawing, sequence: sequenceAvailability ?? .notInTable, loop: loopAvailability
        )
        // The still is read only where it is drawn (the review's W-27: a moving figure no longer decodes it, nor needs it).
        let motion: SceneDrawnFigure.Motion? = warmingUp ?? DrawnFigureArt.motion(for: decision, date: scene.date)
        let drawn: SceneDrawnFigure? = motion == nil ? DrawnFigureArt.figure(for: parameters) : nil
        let missing: DrawnFigureDiagnostic.SequenceMissing? = warmingUp != nil ? nil : Self.sequenceMissing(
            drawing: drawing, wanted: wanted, decision: decision, availability: sequenceAvailability
        )
        let diagnostic = DrawnFigureDiagnostic(
            subject: .prototype, decision: decision, environment: environment, stillMissing: motion == nil && drawn == nil,
            placeholder: scene.content.placeholder, assembledFromLoops: DrawnFigureArt.isAssembled(decision),
            sequenceMissing: missing, lanes: DrawnFigureArt.lanes(decision), firstFrame: firstFrame != nil
        )
        let line: String = diagnostic.line(WidgetLanguage.current)
        // The stopwatch (27 November 2026): this entry drawn, once, and what it showed.
        let shown: DrawnFigureStopwatch.Picture = firstFrame != nil ? .firstFrame : (warmingUp == nil && motion != nil ? .moving : .still)
        let _: Void = DrawnFigureStopwatchLog.rendered(
            kind: DrawnFigureWidget.kind, family: family, entry: scene.date, startsStill: entry.startsStill, picture: shown
        )
        // As for a pack: the line only over a still, at the top; over the moving picture, its accessibility label.
        Group {
            if let motion {
                DrawnFigureLightScene(
                    entry: scene, motion: motion, words: line,
                    landing: SceneDrawnLanding.landing(posture: parameters.posture, age: .child),
                    figureBody: WidgetStoreAccess.figureBody(level: .child)
                )
            } else {
                SceneEntryView(entry: scene)
                    .environment(\.sceneDrawnFigure, drawn)
                    .overlay(alignment: .top) {
                        DrawnFigureDiagnosticLine(text: line)
                    }
            }
        }
    }

    /// The drawing's sequence, when it would have played (the environment let the figure move) but the bundle cannot play it.
    private static func sequenceMissing(
        drawing: DrawnFigureDrawing, wanted: DrawnFigureMotion.Decision, decision: DrawnFigureMotion.Decision,
        availability: DrawnFigureMotion.Availability?
    ) -> DrawnFigureDiagnostic.SequenceMissing? {
        guard case .play = wanted, let name = drawing.sequence, let availability else { return nil }
        if case .playSequence = decision { return nil }
        return DrawnFigureDiagnostic.SequenceMissing(name: name, availability: availability)
    }

    /// What the widget's environment says, for `DrawnFigureMotion`.
    private var motionEnvironment: DrawnFigureMotion.Environment {
        DrawnFigureMotion.Environment.reading(
            family: family, renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
    }
}

/// The prototype's picture while its clip plays (18 November 2026; the painted scene and the 60-lane loop together drew a black
/// box on Roger's phone): SceneRendering's `SceneDrawnLightView`, its backdrop (since 4 December 2026 the painted scene's sky wash
/// for the weather and its sun, moon, cloud or rain, the hill's wash under the line in pencil, each plain; until then a plain
/// gradient in the entry's light and the line; since 7 December 2026 the pool of shadow under the clip, the rig's still's at the
/// clip's age, `figureBody`) and its figure (the clip at the still's place and scale, pixel for pixel at 3x on the 170 pt
/// reference, bent to the slope, at full strength: from 20 November to 7 December 2026 a veil of the backdrop over it faded it,
/// which showed as a pale box on Roger's phone) laid as two views, the figure `.widgetAccentable()`, as `LayeredSceneView` lays the
/// scene; one ink outside full colour. No focus button or age-line button: the whole widget opens the app
/// (`widgetURL`). A placeholder's caption, the scene widget's ("Open Longroad to update" and the like, `SceneWidgetEntry.caption`),
/// is laid at the top (the review's W-10: until 20 November 2026 the moving prototype dropped it); no other caption, and no
/// diagnostic line since 2 December 2026 (`words`). The entry and its parameters are the scene widget's, so the drawing and its clip
/// follow the app's snapshot as before.
struct DrawnFigureLightScene: View {
    let entry: SceneEntry
    let motion: SceneDrawnFigure.Motion
    /// The diagnostic line's words (`DrawnFigureDiagnostic`). Since 2 December 2026 they are not drawn over the moving picture
    /// (Roger: "下面还有那一行字遮住": the line at the bottom covered the figure's feet and the ground): the picture is one
    /// accessibility element whose label is the scene's words (`SceneVocabulary`), the placeholder's caption and these words, so
    /// VoiceOver still reads them and the simulator check still finds the widget by their ▶ or ■ (UITests/WidgetSimCheckTests.swift).
    /// Where the system hides private content the label keeps only the scene's words, as the line was redacted there (the review's
    /// W-14).
    let words: String
    /// Where the clip's frames touch the ground (`SceneDrawnLanding`, 2 December 2026; Roger: sitting and walking should meet the
    /// ground naturally). The frames are drawn on level ground; since 4 December 2026 the figure is bent to the day's slope and the
    /// line runs straight under it (until then the ground lay level under the figure, which hid the small widget's slope; Roger:
    /// "坡度完全没有看到").
    var landing: SceneDrawnLanding?
    /// The body at the clip's age (`WidgetStoreAccess.figureBody(level:)`; nil, the reference): the pool of shadow under the clip
    /// is its rig's still's, as the app lays one under its drawn frames (7 December 2026; Roger: "小人坐着的时候，他没有影子").
    var figureBody: SceneFigureBody?

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        let parameters: SceneParameters = entry.content.parameters
        let medium: Bool = family == .systemMedium
        let canvas: SceneCanvas = medium ? .systemMedium : .systemSmall
        let monochrome: Bool = renderingMode != .fullColor
        let daylight = SceneDaylight(at: entry.date, calendar: .autoupdatingCurrent)
        let backdrop: SceneRenderContext = .widget(canvas, monochrome: monochrome, layers: .backdrop, daylight: daylight)
        let figure: SceneRenderContext = .widget(canvas, monochrome: monochrome, layers: .figure, daylight: daylight)
        let language = WidgetLanguage.current
        let characters: Int = medium ? SceneConstants.Scene.Subtitle.maxMedium(language) : SceneConstants.Scene.Subtitle.maxSmall(language)
        let caption: SceneWidgetCaption? = entry.content.placeholder == nil
            ? nil : entry.content.caption(maxSubtitleCharacters: characters, language: language)
        let scene: String = SceneVocabulary.accessibilityLabel(for: parameters, language: language)
        let label: String = Self.label(
            scene: scene, caption: caption, words: words, privacy: redactionReasons.contains(.privacy)
        )
        ZStack(alignment: .topLeading) {
            SceneDrawnLightView(parameters: parameters, context: backdrop, motion: motion, landing: landing)
                .environment(\.sceneFigureBody, figureBody)
            SceneDrawnLightView(parameters: parameters, context: figure, motion: motion, landing: landing)
                .widgetAccentable()
            if let caption {
                SceneCaptionView(caption: caption, symbol: entry.content.placeholder?.symbol)
                    .padding(8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
    }

    /// The moving picture's accessibility label: the scene's words, then the placeholder's caption and the diagnostic line's
    /// words; where the system hides private content (`privacy`), a private caption and the line's words are left out.
    static func label(scene: String, caption: SceneWidgetCaption?, words: String, privacy: Bool) -> String {
        var parts: [String] = [scene]
        if let caption, !(privacy && caption.isPrivacySensitive) {
            parts.append(caption.text)
        }
        if !privacy {
            parts.append(words)
        }
        return parts.joined(separator: ". ")
    }
}

/// The beta builds' kill switch for the moving figure (the outside review's W-4, 20 November 2026; the widget animation plan's
/// "if review or iOS breaks it, turn the switch off"): an App Group boolean the app's Settings row writes ("Moving widget figure
/// (beta)", `DrawnFigureMotionSetting` in App/Home/DrawnFigure.swift, which reloads the widgets), read here before anything else,
/// so a moving figure that misbehaves on a tester's phone (energy, a new iOS) can be stopped without a new build. Both
/// drawn-figure widgets then draw their stills and say why. Absent, the figure moves.
enum DrawnFigureMotionSwitch {
    /// The App Group key (the app writes the same one). tools/check-release-harness.sh fails a Release build that contains it.
    static let key = "LongroadDrawnFigureStill"

    /// Whether the moving figure is turned off.
    static var isOff: Bool {
        UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)?.bool(forKey: key) ?? false
    }
}

/// The beta builds' clip preview (28 November 2026; Roger asked to look at every new drawn loop on his phone): an App Group
/// string the app's Settings row writes ("Widget clip (beta)", `DrawnFigureClipPreviewSetting` in App/Home/DrawnFigure.swift,
/// which reloads the widgets), `<age>.<action>` (`DrawnFigurePack.rawValue`). Set, the drawn-figure prototype plays that pack
/// whatever the day's age and state (where the table holds it; else the day's own choice); absent or unreadable, it follows the
/// day. The environment's stills (the kill switch, Reduce Motion, Always-On) still apply. The motion test ignores it.
enum DrawnFigureClipPreviewSwitch {
    /// The App Group key (the app writes the same one). tools/check-release-harness.sh fails a Release build that contains it.
    static let key = "LongroadDrawnFigureClip"

    /// The chosen pack; nil: follow the day.
    static var chosen: DrawnFigurePack? {
        UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)?.string(forKey: key).flatMap(DrawnFigurePack.init(rawValue:))
    }
}

extension DrawnFigureMotion.Environment {
    /// The environment from what a widget's view reads (both drawn-figure widgets), with Low Power Mode as the process sees it
    /// when the entry is drawn and the kill switch (`DrawnFigureMotionSwitch`).
    static func reading(
        family: WidgetFamily, renderingMode: WidgetRenderingMode, luminanceReduced: Bool, reduceMotion: Bool,
        showsContainerBackground: Bool
    ) -> DrawnFigureMotion.Environment {
        let kind: Family
        switch family {
        case .systemSmall: kind = .systemSmall
        case .systemMedium: kind = .systemMedium
        default: kind = .other
        }
        let rendering: Rendering
        if renderingMode == .fullColor {
            rendering = .fullColor
        } else if renderingMode == .accented {
            rendering = .accented
        } else {
            rendering = .vibrant
        }
        return DrawnFigureMotion.Environment(
            family: kind, rendering: rendering, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            switchedOff: DrawnFigureMotionSwitch.isOff
        )
    }
}

/// The diagnostic line (`DrawnFigureDiagnostic`) at a drawn-figure widget's edge: small, on a band of paper so it reads over any
/// sky, at most two lines. Drawn only over a still since 2 December 2026 (Roger: "下面还有那一行字遮住": at the bottom of the
/// moving picture it covered the figure's feet and the ground): at the top of the painted scene (since 20 November 2026, the
/// review's W-11: at the bottom it lay over the caption and the focus button), at the bottom of the motion test's still. Over a
/// moving picture its words are the picture's accessibility label instead (`DrawnFigureLightScene.words`, the motion test's
/// label). The simulator check still leaves the bottom band out of the figure's ink (tools/widget-sim-check/analyze.py,
/// `DIAGNOSTIC_SHARE`). It takes no touches, so a button or the figure under it keeps its own. Redacted where the system
/// hides private content (the review's W-14: it names the day's state, "tired yawn"; StandBy on a locked phone shows widgets),
/// as the scene's caption is; its type size stops at Large (the review's W-15: at the largest sizes two lines covered much of a
/// small widget). VoiceOver reads it, drawn or as a label: the simulator check finds the prototype by its ▶ or ■
/// (UITests/WidgetSimCheckTests.swift), and it is a tester's build. Internal and Beta builds only, like both widgets.
struct DrawnFigureDiagnosticLine: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.caption2)
            .foregroundStyle(Color.black)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.78))
            .privacySensitive()
            .allowsHitTesting(false)
    }
}

/// The drawings in the widget's bundle (`drawn-figure.json` and its PNGs, from `Widget/DrawnFigure/`): the table read once, each
/// drawing read the first time it is asked for and kept for the process's life (five pictures of 0.45–0.75 MB each once
/// decoded, well inside a widget's memory budget), and only where a still is drawn. One immutable `static let` per drawing, as
/// `WatercolorFigure.partImages`: Swift initialises each lazily and exactly once, so there is no cache to mutate. A table or
/// drawing that cannot be read logs a fault (subsystem com.longroad.app.widget, category drawn-figure; visible in Console) once
/// per process, and the rig's figure is drawn instead.
@MainActor
enum DrawnFigureArt {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure")

    private static let manifest: DrawnFigureManifest? = {
        guard let url = Bundle.main.url(forResource: "drawn-figure", withExtension: "json") else {
            logger.fault("drawn-figure.json is not in the widget's bundle: the rig's figure is drawn instead")
            return nil
        }
        do {
            return try DrawnFigureManifest.decode(Data(contentsOf: url))
        } catch {
            logger.fault("drawn-figure.json cannot be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }()

    private static let standing: SceneDrawnFigure? = load(.standing)
    private static let standingYawn: SceneDrawnFigure? = load(.standingYawn)
    private static let walking: SceneDrawnFigure? = load(.walking)
    private static let knees: SceneDrawnFigure? = load(.knees)
    private static let seated: SceneDrawnFigure? = load(.seated)
    private static let seatedYawn: SceneDrawnFigure? = load(.seatedYawn)

    /// The clips' table (`drawn-loops.json`, tools/widget-bake/bake.sh --drawn), read once; nil, with a fault logged, when it is
    /// missing or cannot be read (every drawing then stays a still). An entry of it that cannot be read is left out, with a fault
    /// naming it, and the others play (the review's W-18).
    private static let loops: DrawnFigureLoops? = {
        guard let url = Bundle.main.url(forResource: "drawn-loops", withExtension: "json") else {
            logger.fault("drawn-loops.json is not in the widget's bundle: the drawn figure does not move")
            return nil
        }
        do {
            let table = try DrawnFigureLoops.decode(Data(contentsOf: url))
            if !table.isReadable {
                logger.fault("drawn-loops.json is format \(table.format, privacy: .public) \(table.version): the drawn figure does not move")
                return nil
            }
            if !table.unreadable.isEmpty {
                let names: String = table.unreadable.joined(separator: ", ")
                logger.fault("drawn-loops.json entries that cannot be read, left out: \(names, privacy: .public)")
            }
            return table
        } catch {
            logger.fault("drawn-loops.json cannot be read: \(String(describing: error), privacy: .public)")
            return nil
        }
    }()

    /// Whether each loop can play (`DrawnFigureMotion.Availability`): in the table, usable, and its sampled fonts registered (the
    /// Internal and Beta widget's `UIAppFonts`; a font that is not would draw the timer's digits). Checked on a sample of the
    /// clip's fonts (`DrawnFigureLoops.Clip.sampledFontNames`; the review's W-5: every one of 343 fonts was created once to check
    /// it, in a process of about 30 MB), once per process, and only for a clip a widget is about to play (23 November 2026: until
    /// then every clip was checked at the first render, a cold start's cost before anything showed).
    private static var loopAvailabilities: [DrawnFigureLoopName: DrawnFigureMotion.Availability] = [:]
    private static var sequenceAvailabilities: [DrawnFigureSequenceName: DrawnFigureMotion.Availability] = [:]
    private static var probeAvailabilities: [DrawnFigureProbeName: DrawnFigureMotion.Availability] = [:]
    private static var packAvailabilities: [DrawnFigurePack: DrawnFigureMotion.Availability] = [:]
    private static var cycleAvailabilities: [DrawnFigurePack: DrawnFigureMotion.Availability] = [:]

    /// The play the entry plays (`DrawnFigurePlays.play`: the chosen pack or the scene's state at `age`), when the table holds a
    /// pack for it; nil for today's choice. Reads the table only: no font is asked about.
    static func play(parameters: SceneParameters, age: FigureAgeLevel?, chosen: DrawnFigurePack?) -> DrawnFigurePlay? {
        DrawnFigurePlays.play(parameters: parameters, age: age, chosen: chosen, table: loops)
    }

    /// Whether the pack `pack` can play from this bundle, with a fault logged when its fonts are not registered (it is in the
    /// table, so the bundle must carry them).
    static func availability(_ pack: DrawnFigurePack) -> DrawnFigureMotion.Availability {
        if let known = packAvailabilities[pack] { return known }
        let found: DrawnFigureMotion.Availability = loops?.availability(pack, sampled: true, isRegistered: isRegistered) ?? .noTable
        if case .fontsMissing(let count) = found {
            let label: String = pack.rawValue
            logger.fault("\(count) font(s) of the \(label, privacy: .public) pack are not registered: it does not move")
        }
        packAvailabilities[pack] = found
        return found
    }

    /// The pack `pack`'s clip, when it can play.
    static func playable(_ pack: DrawnFigurePack) -> DrawnFigureLoops.Clip? {
        guard availability(pack) == .ready else { return nil }
        return loops?.clip(pack)
    }

    /// Whether the cycle `pack` can play from this bundle (2 December 2026, `DrawnFigureCycle`), with a fault logged when its
    /// fonts are not registered (it is in the table, so the bundle must carry them) and a notice when it is a placeholder.
    static func availability(cycle pack: DrawnFigurePack) -> DrawnFigureMotion.Availability {
        if let known = cycleAvailabilities[pack] { return known }
        let found: DrawnFigureMotion.Availability = loops?.availability(cycle: pack, sampled: true, isRegistered: isRegistered) ?? .noTable
        let label: String = pack.rawValue
        if case .fontsMissing(let count) = found {
            logger.fault("\(count) font(s) of the \(label, privacy: .public) cycle are not registered: it does not move")
        }
        if found == .ready, let placeholder = loops?.cycle(pack)?.placeholder {
            logger.notice("the \(label, privacy: .public) cycle is a placeholder: \(placeholder, privacy: .public)")
        }
        cycleAvailabilities[pack] = found
        return found
    }

    /// The cycle `pack`, when it can play.
    static func playableCycle(_ pack: DrawnFigurePack) -> DrawnFigureCycle? {
        guard availability(cycle: pack) == .ready else { return nil }
        return loops?.cycle(pack)
    }

    /// Whether the play `play` can play from this bundle: its cycle's availability or its pack's.
    static func availability(_ play: DrawnFigurePlay) -> DrawnFigureMotion.Availability {
        play.isCycle ? availability(cycle: play.pack) : availability(play.pack)
    }

    /// Whether the loop `name` can play from this bundle.
    static func availability(_ name: DrawnFigureLoopName) -> DrawnFigureMotion.Availability {
        if let known = loopAvailabilities[name] { return known }
        let found: DrawnFigureMotion.Availability = check(name)
        loopAvailabilities[name] = found
        return found
    }

    /// Whether the sequence `name` can play from this bundle.
    static func availability(_ name: DrawnFigureSequenceName) -> DrawnFigureMotion.Availability {
        if let known = sequenceAvailabilities[name] { return known }
        let found: DrawnFigureMotion.Availability = check(name)
        sequenceAvailabilities[name] = found
        return found
    }

    /// Whether the probe `name` can play from this bundle (the motion test's 15 fps seated loop).
    static func availability(_ name: DrawnFigureProbeName) -> DrawnFigureMotion.Availability {
        if let known = probeAvailabilities[name] { return known }
        let found: DrawnFigureMotion.Availability = loops?.availability(name, sampled: true, isRegistered: isRegistered) ?? .noTable
        if case .fontsMissing(let count) = found {
            logger.fault("\(count) font(s) of the \(name.rawValue, privacy: .public) probe are not registered")
        }
        probeAvailabilities[name] = found
        return found
    }

    /// The probe `name`, when it can play (the motion test's medium size).
    static func playable(_ name: DrawnFigureProbeName) -> DrawnFigureLoops.Clip? {
        guard availability(name) == .ready else { return nil }
        return loops?.probe(name)
    }

    /// The motion test's tile from the table alone (`DrawnFigureLoops.motionTestTile`: sequence A's, else the walk's): where its
    /// still stands, at the moving figure's place and scale. No font is asked about here (26 November 2026); the first frame
    /// drawn in it asks about its one (`firstFrame(of:at:)`, 27 November 2026).
    static var motionTestTile: DrawnFigureLoops.Clip? {
        loops?.motionTestTile
    }

    /// The first frame of the clip `drawing` plays (`DrawnFigureLoops.startClip(for:)`: the table alone), the frame due at
    /// `date`, as a moving picture's place-holder (`SceneDrawnFigure.Motion`) with no timers: one glyph of one lane's font
    /// (`DrawnFigureFirstFrame`), placed exactly as `motion(for:date:)` places the clip (`placed(_:content:)`), so the clip's
    /// first frame lands on the same pixels (27 November 2026, a cold start's first second). Nil when the table has no clip for
    /// the drawing or that frame's font is not registered: the drawing's still is drawn instead (`stillMotion`).
    static func firstFrameMotion(_ drawing: DrawnFigureDrawing, at date: Date) -> SceneDrawnFigure.Motion? {
        guard let clip = loops?.startClip(for: drawing), let start = firstFrame(of: clip, at: date) else { return nil }
        return placed(clip) { tile in
            AnyView(DrawnFigureFirstFrame(start: start, size: tile))
        }
    }

    /// The first frame of the play `play` (the table alone), the frame due at `date`, placed exactly as `motion(for:date:)`
    /// places the play (28 November 2026: a pack starts as a drawing's clip does; 2 December 2026: a cycle too, its frame due
    /// drawn as the lane that draws it as its own, `DrawnFigureCycle.startFrame(at:)`). Nil when the table holds no usable clip
    /// or cycle for it or that frame's font is not registered: the play's still is drawn instead.
    static func firstFrameMotion(_ play: DrawnFigurePlay, at date: Date) -> SceneDrawnFigure.Motion? {
        if play.isCycle {
            guard let cycle = loops?.cycle(play.pack), let start = registered(cycle.startFrame(at: date)) else { return nil }
            return placed(cycle) { tile in
                AnyView(DrawnFigureFirstFrame(start: start, size: tile))
            }
        }
        guard let clip = loops?.startClip(for: play.pack), let start = firstFrame(of: clip, at: date) else { return nil }
        return placed(clip) { tile in
            AnyView(DrawnFigureFirstFrame(start: start, size: tile))
        }
    }

    /// `clip`'s frame due at `date` (`DrawnFigureLoops.Clip.startFrame(at:)`), when its one font is registered: the only CoreText
    /// lookup a first frame makes, once per font and process. Nil otherwise (a still is drawn instead, and a fault logged).
    static func firstFrame(of clip: DrawnFigureLoops.Clip, at date: Date) -> DrawnFigureStartFrame? {
        registered(clip.startFrame(at: date))
    }

    /// `start` when its one font is registered (asked once per font and process), nil otherwise, with a fault logged.
    private static func registered(_ start: DrawnFigureStartFrame?) -> DrawnFigureStartFrame? {
        guard let start else { return nil }
        if let known = firstFrameFonts[start.font] { return known ? start : nil }
        let registered: Bool = isRegistered(start.font)
        if !registered {
            logger.fault("the first frame's font \(start.font, privacy: .public) is not registered: the drawn still stands in")
        }
        firstFrameFonts[start.font] = registered
        return registered ? start : nil
    }

    /// The first frames' fonts asked about in this process, and whether each is registered.
    private static var firstFrameFonts: [String: Bool] = [:]

    /// The drawing `drawing` as a still in the place of a moving picture (`SceneDrawnFigure.Motion`, no timers): what a cold
    /// timeline's first seconds drew in the light picture from 23 November 2026 (`DrawnFigureTimeline.warmUp`), and since 27
    /// November only where the clip's first frame cannot be drawn (`firstFrameMotion`), placed as the still is in the painted
    /// scene (its origin pixel on the figure's origin, at its pixels per unit). Nil when it cannot be read.
    static func stillMotion(_ drawing: DrawnFigureDrawing) -> SceneDrawnFigure.Motion? {
        guard let still = stillPicture(drawing) else { return nil }
        let picture: Image = still.picture
        return SceneDrawnFigure.Motion(
            pixelSize: still.pixelSize, pixelsPerUnit: still.pixelsPerUnit, originPixel: still.originPixel
        ) { size in
            AnyView(picture.resizable().interpolation(.high).frame(width: size.width, height: size.height))
        }
    }

    /// A drawing's picture, its size in pixels, its pixels per figure unit and its origin pixel (`drawn-figure.json`), read
    /// the first time it is asked for and kept: the cold start's still and the motion test's.
    struct StillPicture {
        let picture: Image
        let pixelSize: CGSize
        let pixelsPerUnit: Double
        let originPixel: CGPoint
    }

    private static var stillPictures: [DrawnFigureDrawing: StillPicture] = [:]

    static func stillPicture(_ drawing: DrawnFigureDrawing) -> StillPicture? {
        if let known = stillPictures[drawing] { return known }
        guard let manifest, let entry = manifest.entry(drawing), let origin = entry.origin,
              let url = Bundle.main.url(forResource: entry.resource.name, withExtension: entry.resource.extension),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }
        let still = StillPicture(
            picture: Image(decorative: image, scale: 1), pixelSize: CGSize(width: image.width, height: image.height),
            pixelsPerUnit: entry.pxPerUnit, originPixel: CGPoint(x: origin.x, y: origin.y)
        )
        stillPictures[drawing] = still
        return still
    }

    /// The sequence `name`, when it can play (the motion test's sequence A, `MotionTestWidget`).
    static func playable(_ name: DrawnFigureSequenceName) -> DrawnFigureLoops.Clip? {
        guard availability(name) == .ready else { return nil }
        return loops?.sequence(name)
    }

    /// The loop `name`, when it can play (the motion test's walk, `MotionTestWidget`).
    static func playable(_ name: DrawnFigureLoopName) -> DrawnFigureLoops.Clip? {
        guard availability(name) == .ready else { return nil }
        return loops?.loop(name)
    }

    /// The clip `decision` plays, when it plays one the bundle can play (a cycle is not a clip: `cycle(_:)`).
    static func clip(_ decision: DrawnFigureMotion.Decision) -> DrawnFigureLoops.Clip? {
        switch decision {
        case .play(let name): playable(name)
        case .playSequence(let name): playable(name)
        case .playPack(let pack): playable(pack)
        case .playCycle, .still: nil
        }
    }

    /// The cycle `decision` plays, when it plays one the bundle can play.
    static func cycle(_ decision: DrawnFigureMotion.Decision) -> DrawnFigureCycle? {
        guard case .playCycle(let pack) = decision else { return nil }
        return playableCycle(pack)
    }

    /// Whether `decision` plays a sequence cut together from the drawn loops (the diagnostic line says so).
    static func isAssembled(_ decision: DrawnFigureMotion.Decision) -> Bool {
        clip(decision)?.assembledFromLoops != nil
    }

    /// The lanes of the clip or cycle `decision` plays (the diagnostic line says how many), nil for a still.
    static func lanes(_ decision: DrawnFigureMotion.Decision) -> Int? {
        cycle(decision)?.lanes ?? clip(decision)?.lanes
    }

    /// The hold lanes among them (a cycle's; the diagnostic line says how many), nil for anything else.
    static func holdLanes(_ decision: DrawnFigureMotion.Decision) -> Int? {
        cycle(decision)?.holds.count
    }

    /// The clip `decision` plays as a moving picture (`SceneDrawnFigure.Motion`, its lanes counting from the day of `date`, the
    /// entry's), or nil for a still or a clip the bundle cannot play: its W x H tile placed as the still is (its origin pixel on
    /// the figure's origin, at its pixels per unit), at most its natural size (one tile pixel on one device pixel of a 3x screen on
    /// the 170 pt reference), so the whole figure, raised arms included, is in the tile.
    static func motion(for decision: DrawnFigureMotion.Decision, date: Date) -> SceneDrawnFigure.Motion? {
        let reference: Date = DrawnFigureSequenceLanes.reference(for: date)
        if let cycle = cycle(decision) {
            return placed(cycle) { tile in
                AnyView(DrawnFigureCycleView(cycle: cycle, reference: reference, size: tile))
            }
        }
        guard let clip = clip(decision) else { return nil }
        return placed(clip) { tile in
            AnyView(DrawnFigureClipView(clip: clip, reference: reference, size: tile))
        }
    }

    /// A clip's or a cycle's W x H tile as a moving picture (`SceneDrawnFigure.Motion`), placed as the still is (its origin pixel
    /// on the figure's origin, at its pixels per unit), `content` drawn in the tile fitted to the box: the clip or cycle itself,
    /// or its first frame (`firstFrameMotion`), which so lands where it will play. Nil without an origin.
    private static func placed(
        _ tile: some DrawnFigureTiledPicture, content: @escaping @MainActor @Sendable (CGSize) -> AnyView
    ) -> SceneDrawnFigure.Motion? {
        guard let origin = tile.origin else { return nil }
        let pixelSize = CGSize(width: tile.widthPx, height: tile.heightPx)
        return SceneDrawnFigure.Motion(
            pixelSize: pixelSize, pixelsPerUnit: tile.pxPerUnit, originPixel: CGPoint(x: origin.x, y: origin.y)
        ) { size in
            // Never stretched (`DrawnFigureTile`): the box is the tile at the still's scale, its natural size on the 170 pt
            // reference and less on every smaller widget, so this only guards a box larger than any iPhone widget gives.
            let fitted = tile.size(fittingWidth: Double(size.width), height: Double(size.height))
            return content(CGSize(width: fitted.width, height: fitted.height))
        }
    }

    /// Whether the loop `name` can play, with a fault logged when the walk cannot (it must: the Internal and Beta widget carries
    /// it) or a loop's fonts are not registered, and a notice when the frames are a stand-in.
    private static func check(_ name: DrawnFigureLoopName) -> DrawnFigureMotion.Availability {
        guard let loops else { return .noTable }
        let label: String = name.rawValue
        let availability: DrawnFigureMotion.Availability = loops.availability(name, sampled: true, isRegistered: isRegistered)
        switch availability {
        case .ready:
            if let standIn = loops.loop(name)?.standIn {
                logger.notice("the \(label, privacy: .public) loop is a stand-in: \(standIn, privacy: .public)")
            }
        case .noTable:
            logger.fault("drawn-loops.json cannot be played: the drawn figure does not move")
        case .notInTable:
            if name == .walk {
                logger.fault("drawn-loops.json has no usable walk loop: the walking drawing does not move")
            } else {
                logger.notice("drawn-loops.json has no \(label, privacy: .public) loop yet: that drawing stays a still")
            }
        case .fontsMissing(let count):
            let missing: [String] = (loops.loop(name)?.sampledFontNames ?? []).filter { !isRegistered($0) }
            let names: String = missing.prefix(3).joined(separator: ", ")
            logger.fault("\(count) font(s) of the \(label, privacy: .public) loop are not registered (\(names, privacy: .public)): it does not move")
        }
        return availability
    }

    /// Whether the sequence `name` can play, with a fault logged when its fonts are not registered, and notices for a sequence
    /// not baked yet, a stand-in or one assembled from the loops.
    private static func check(_ name: DrawnFigureSequenceName) -> DrawnFigureMotion.Availability {
        guard let loops else { return .noTable }
        let label: String = name.rawValue
        let availability: DrawnFigureMotion.Availability = loops.availability(name, sampled: true, isRegistered: isRegistered)
        switch availability {
        case .ready:
            if let standIn = loops.sequence(name)?.standIn {
                logger.notice("the \(label, privacy: .public) sequence is a stand-in: \(standIn, privacy: .public)")
            }
            if let assembled = loops.sequence(name)?.assembledFromLoops {
                logger.notice("the \(label, privacy: .public) sequence is assembled from loops: \(assembled, privacy: .public)")
            }
        case .noTable:
            break
        case .notInTable:
            logger.notice("drawn-loops.json has no \(label, privacy: .public) sequence: its drawings play their loops")
        case .fontsMissing(let count):
            let missing: [String] = (loops.sequence(name)?.sampledFontNames ?? []).filter { !isRegistered($0) }
            let names: String = missing.prefix(3).joined(separator: ", ")
            logger.fault("\(count) font(s) of the \(label, privacy: .public) sequence are not registered (\(names, privacy: .public))")
        }
        return availability
    }

    /// Whether a font of this PostScript name is registered: CoreText answers a missing name with a fallback font. Nonisolated:
    /// the table's `availability(_:sampled:isRegistered:)` calls it.
    nonisolated private static func isRegistered(_ postScriptName: String) -> Bool {
        let font: CTFont = CTFontCreateWithName(postScriptName as CFString, 12, nil)
        let found: String = CTFontCopyPostScriptName(font) as String
        return found == postScriptName
    }

    /// The drawn still for `parameters` (WidgetCore's `DrawnFigureDrawing`), or nil when its drawing cannot be read.
    static func figure(for parameters: SceneParameters) -> SceneDrawnFigure? {
        switch DrawnFigureDrawing(parameters: parameters) {
        case .standing: standing
        case .standingYawn: standingYawn
        case .walking: walking
        case .knees: knees
        case .seated: seated
        case .seatedYawn: seatedYawn
        }
    }

    /// `drawing` read from the bundle as the table places it; nil, with a fault logged, when it cannot be (a missing table has
    /// already logged its own).
    private static func load(_ drawing: DrawnFigureDrawing) -> SceneDrawnFigure? {
        guard let manifest else { return nil }
        let name: String = drawing.rawValue
        guard let entry = manifest.entry(drawing), let origin = entry.origin else {
            logger.fault("drawn-figure.json has no usable entry for \(name, privacy: .public): the rig's figure is drawn instead")
            return nil
        }
        guard let url = Bundle.main.url(forResource: entry.resource.name, withExtension: entry.resource.extension) else {
            logger.fault("\(entry.file, privacy: .public) (\(name, privacy: .public)) is not in the widget's bundle")
            return nil
        }
        let originPixel = CGPoint(x: origin.x, y: origin.y)
        guard let figure = SceneDrawnFigure.load(contentsOf: url, pixelsPerUnit: entry.pxPerUnit, originPixel: originPixel) else {
            logger.fault("\(entry.file, privacy: .public) (\(name, privacy: .public)) cannot be read as an image")
            return nil
        }
        return figure
    }
}
#endif
