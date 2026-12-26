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
/// until it is baked. The Internal build's clip preview (`DrawnFigureClipPreviewSwitch`) can pick any pack the table holds.
///
/// It moves (18 November 2026; Roger, after TestFlight 1826.2: "手机桌面上的widget完全不在动"): each drawing plays its sequence or
/// its own baked loop (`DrawnFigureDrawing.sequence`, `.loop`) continuously at the still's place, small or medium, on relay lanes
/// (`DrawnFigureClipView`; the loops since 20 November 2026, the outside review's W-1). It plays in every Home Screen style, the
/// tinted and clear ones as a one-ink figure, in StandBy, under Low Power Mode, over a sketch and over a placeholder (Roger, 20
/// November 2026: "w3不要停，别管低电量"); the still stays only for the emergency stop (Settings' "Moving widget",
/// `DrawnFigureMotionSwitch`, the review's W-4), Reduce Motion, Always-On, and a clip the bundle cannot play (its table, its clip or
/// one of its fonts missing) (`DrawnFigureMotion`). In the Internal build a line says which, and why (`DrawnFigureDiagnostic`), so a
/// look at the phone tells the cause: under a still. Over the moving picture it is not drawn since 2 December 2026 (Roger:
/// "下面还有那一行字遮住", it covered the figure's feet): its words are part of the picture's accessibility label there
/// (`DrawnFigureLightScene.tester`), which VoiceOver and the simulator check read. The timeline is the scene widget's: the clip needs
/// no reload, and the drawing follows the app's snapshot as the Hillside Walker's figure does (same store, same reloads).
///
/// While a clip plays, the picture is light (18 November 2026; Roger, TestFlight 1962.2: the prototype was a black box on his
/// phone, with no crash and no memory kill of the widget, while the motion test, a plain sky and the loop alone, moved): the
/// painted scene's sky, ground and sky's piece, each one plain picture with nothing over the clip (since 4 December 2026, Roger:
/// "完全没有显示天气的效果"; until then a plain gradient and the line), and the clip at the still's place and scale, bent to the
/// slope (`DrawnFigureLightScene`, SceneRendering's `SceneDrawnLightView`), instead of the painted scene with its caption and buttons;
/// a placeholder's caption ("Open Longroad", the review's W-10) is laid at its top. Until 20 November 2026 each drawn entry left a breadcrumb in the App Group, which nothing read (the review's W-13: the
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
/// visible switch; the drawing's still only where that frame cannot be drawn. In the Internal build each request and each entry
/// drawn is timed into the App Group (`DrawnFigureStopwatchLog`), which its Settings show ("Widget start times (beta)").
///
/// The Hillside Walker's Home Screen widget in these builds since 18 December 2026 (Roger, asked which of the two widgets is the
/// finished one: "只留会动的"): the gallery shows it under the Hillside Walker's own name and description (`WidgetCopy`; until
/// then "Longroad — drawn figure (prototype)" and a sentence of its own), and `SceneWidget` keeps only its Lock Screen sizes
/// there, so the Home Screen gallery has one Hillside Walker, the one that moves. Its kind keeps the word "prototype": a stored
/// name, so a drawn widget already on a Home Screen stays where it is through the update. The simulator check's tag for it, the
/// diagnostic's subject and the stopwatch's kind constant keep the word with it. The public Release build has none of this: its
/// Hillside Walker is the painted scene in all five sizes.
///
/// It says what it shows since 25 December 2026 (D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.8 and 3.13): one line
/// of words in its sky, and a touch on him or on the line that names the whole picture for ten seconds (`DrawnFigureWords`,
/// `PictureWordsIntent`). He walks through the day
/// there, whatever his posture on Home (`SceneWidgetEntry.pictured`), and every still is a frame of his clip in the same light picture
/// (`DrawnFigurePicture`), so the painted scene is drawn only where no clip can be. The tester's line, the stopwatch and the two
/// previews are the Internal build's alone.
///
/// He walks along the scene Home's coast since the same day (D-UI-27, `docs/handoffs/coast-widget.md`): the bay, the dunes, the path and the
/// grass stand still behind him in the light picture, moving or not (`DrawnFigureCoast`).
struct DrawnFigureWidget: Widget {
    static let kind = "com.longroad.app.widget.drawn-prototype"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: DrawnFigureTimelineProvider(kind: Self.kind)) { entry in
            DrawnFigureEntryView(entry: entry)
                .unredactedSample(entry.scene.isSample)
                .sceneTint()
                .widgetLanguageEnvironment()
                // While the answer stands, a touch opens the app on what the line at rest was about (`WidgetLine.about`).
                .widgetURL(WidgetCoreConstants.sceneURL(answering: entry.scene.content.line?.about))
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        // The Hillside Walker's name (18 December 2026): in these builds this is its Home Screen widget. What it is, in one sentence of
        // its own since 25 December 2026 (D-UI-25): it moves, and a touch says more.
        .configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))
        .description(Self.about.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }

    /// The gallery's sentence: it moves, unless this build's never does.
    private static var about: LocalizedCopy {
        DrawnFigureMotionSwitch.buildIsStill ? WidgetFacts.stillGalleryDescription : WidgetFacts.galleryDescription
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
/// same entries), with the words in the sky and he walking by day (`worded(family:)`, 25 December 2026), made a drawn widget's by
/// WidgetCore's `renewedForDrawnFigure` (asked again within three hours, a
/// placeholder within one, never `.never`; an entry at each UTC day's start), and, when this kind and size has not had a moving
/// timeline from this build within a day (`DrawnFigureWarmUp`), its first entry drawn as the clip's first frame and a moving
/// copy a second later (`DrawnFigureTimeline.movingFrom`; 8 s until 27 November 2026). A renewal goes straight to the moving
/// entries, whose lanes count from the same reference all day: nothing restarts. The gallery and the placeholder draw the first
/// frame too: the gallery's sample (`SceneEntry.isSample`), built at once from the bundle (no store; the clips' table and one
/// font), drawn unredacted. Each request is logged and timed (`DrawnFigureRequestLog`).
struct DrawnFigureTimelineProvider: TimelineProvider {
    /// The widget's kind (`DrawnFigureWidget.kind`), for its warm-up mark.
    let kind: String
    /// Where its day comes from: the app's snapshot. The Internal build's words test gives a made-up one (`WordsTestDay`).
    var day: @Sendable () async -> SceneWidgetTimeline = { await WidgetStoreAccess.loader().timeline() }

    func placeholder(in context: Context) -> DrawnFigureEntry {
        let started = Date()
        let sample = SceneEntry(content: .gallerySamplePicture(at: started), isSample: true)
        let entry = DrawnFigureEntry(scene: sample, startsStill: true)
        DrawnFigureRequestLog.placeholder(kind: kind, family: context.family, started: started)
        return entry
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (DrawnFigureEntry) -> Void) {
        let started = Date()
        let kind: String = self.kind
        let family: WidgetFamily = context.family
        guard !context.isPreview else {
            let sample: SceneWidgetEntry = .gallerySample(at: started, language: WidgetLanguage.current)
            DrawnFigureRequestLog.snapshot(kind: kind, family: family, preview: true, started: started)
            completion(DrawnFigureEntry(scene: SceneEntry(content: sample, isSample: true), startsStill: true))
            return
        }
        let day = self.day
        Task {
            let timeline: SceneWidgetTimeline = await Self.worded(day, family: family)
            let shown: SceneWidgetEntry = timeline.entries.first ?? .placeholder(.noScene, at: Date())
            DrawnFigureRequestLog.snapshot(kind: kind, family: family, preview: false, started: started)
            completion(DrawnFigureEntry(scene: SceneEntry(content: shown), startsStill: true))
        }
    }

    /// The Hillside Walker's timeline with the words in its sky (`SceneWidgetTimeline.withWords`), as far as the touches on the widget
    /// of this size have gone (`WidgetTap`, one App Group value).
    private static func worded(_ day: @Sendable () async -> SceneWidgetTimeline, family: WidgetFamily) async -> SceneWidgetTimeline {
        let timeline: SceneWidgetTimeline = await day()
        let tap: WidgetTap? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).flatMap(WidgetTap.stored(in:))
        return timeline.withWords(
            tap: tap, size: DrawnFigureWarmUp.size(family), calendar: .current, language: WidgetLanguage.current
        )
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<DrawnFigureEntry>) -> Void) {
        let kind: String = self.kind
        let family: WidgetFamily = context.family
        let day = self.day
        Task {
            let now = Date()
            let timeline: SceneWidgetTimeline = await Self.worded(day, family: family).renewedForDrawnFigure(now: now)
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
/// 2026 each request goes into the stopwatch too (`DrawnFigureStopwatchLog`), which the phone shows without a Mac (in the Internal
/// build alone since 25 December 2026). Internal and Beta only, like both widgets.
enum DrawnFigureRequestLog {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-figure-requests")

    static func placeholder(kind: String, family: WidgetFamily, started: Date) {
        let size: String = DrawnFigureWarmUp.size(family)
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        logger.notice("placeholder \(kind, privacy: .public) \(size, privacy: .public) in \(elapsed) ms")
        record(
            .placeholder(widget: kind, size: size, build: DrawnFigureWarmUp.build, started: started, at: answered)
        )
    }

    static func snapshot(kind: String, family: WidgetFamily, preview: Bool, started: Date) {
        let size: String = DrawnFigureWarmUp.size(family)
        let source: String = preview ? "gallery" : "live"
        let answered = Date()
        let elapsed: Int = DrawnFigureStopwatch.milliseconds(answered.timeIntervalSince(started))
        logger.notice("snapshot \(kind, privacy: .public) \(size, privacy: .public) \(source, privacy: .public) in \(elapsed) ms")
        record(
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
        record(event)
    }

    /// Into the stopwatch, in the Internal build, whose Settings show it.
    private static func record(_ event: DrawnFigureStopwatch.Event) {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        DrawnFigureStopwatchLog.record(event)
        #endif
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

/// One entry drawn (25 December 2026, D-UI-25): his picture (`DrawnFigurePicture`: the clip, moving or held still, in the light picture)
/// and, over it, the words in the sky with the finger's place (`DrawnFigureWords`). The words are a view beside the picture in one
/// stack: nothing that holds the timer lanes holds a word, and nothing over the lanes changes how they are drawn.
///
/// Where none of his clip can be drawn, the painted scene stands in, under the same words. A placeholder has no words of its own here:
/// the picture says what it says ("Open Longroad"). The Internal build adds the tester's line: spoken with a moving picture, and at the
/// bottom edge of a still, where the words in the sky leave it room.
struct DrawnFigureEntryView: View {
    let entry: DrawnFigureEntry
    /// Whose entry it is, for the stopwatch.
    var kind: String = DrawnFigureWidget.kind
    /// What answers a touch on him.
    var control: DrawnFigureWords.Control = DrawnFigureWords.chosen

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.showsWidgetContainerBackground) private var showsContainerBackground

    var body: some View {
        let scene: SceneEntry = entry.scene
        let parameters: SceneParameters = scene.content.parameters
        let environment = DrawnFigureMotion.Environment.reading(
            family: family, renderingMode: renderingMode, luminanceReduced: luminanceReduced, reduceMotion: reduceMotion,
            showsContainerBackground: showsContainerBackground
        )
        let picture = DrawnFigurePicture(entry: entry, environment: environment)
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        let tester: String? = picture.testerLine(
            environment: environment, placeholder: scene.content.placeholder, language: WidgetLanguage.current
        )
        // The stopwatch (27 November 2026): this entry drawn, once, and what it showed.
        let _: Void = DrawnFigureStopwatchLog.rendered(picture, kind: kind, family: family, entry: entry)
        #else
        let tester: String? = nil
        #endif
        ZStack(alignment: .topLeading) {
            if let motion = picture.motion {
                DrawnFigureLightScene(
                    entry: scene, motion: motion, tester: tester,
                    figureBody: WidgetStoreAccess.figureBody(level: picture.age)
                )
            } else {
                SceneEntryView(entry: scene)
                    .environment(\.sceneDrawnFigure, picture.painted)
            }
            #if LONGROAD_FREE && LONGROAD_MOTION_TEST
            if let tester, !picture.isMoving {
                DrawnFigureDiagnosticLine(text: tester)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            #endif
            if let line = scene.content.line {
                DrawnFigureWords(
                    line: line, parameters: parameters, date: scene.date,
                    isOnCoast: picture.motion != nil && DrawnFigureCoast.coast != nil, isPainted: picture.motion == nil, control: control
                )
            }
        }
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
/// diagnostic line since 2 December 2026 (`tester`). The entry and its parameters are the scene widget's, so the drawing and its clip
/// follow the app's snapshot as before. Since 25 December 2026 (D-UI-25) every still of the widget is drawn in it too, one frame of the
/// clip in the clip's place (`DrawnFigurePicture`), and the day's words stand over it, in a view of their own (`DrawnFigureWords`).
/// Since the same day the coast stands behind him in place of the wash and the hill (`DrawnFigureCoast`).
struct DrawnFigureLightScene: View {
    let entry: SceneEntry
    let motion: SceneDrawnFigure.Motion
    /// The tester's line (`DrawnFigureDiagnostic`), in the Internal build only since 25 December 2026 (D-UI-25); nil in the Beta, whose
    /// picture speaks the scene's words alone. Since 2 December 2026 it is not drawn over the moving picture
    /// (Roger: "下面还有那一行字遮住": the line at the bottom covered the figure's feet and the ground): the picture is one
    /// accessibility element whose label is the scene's words (`SceneVocabulary`), the placeholder's caption and these words, so
    /// VoiceOver still reads them and the simulator check still finds the widget by their ▶ or ■ (UITests/WidgetSimCheckTests.swift).
    /// Where the system hides private content the label keeps only the scene's words, as the line was redacted there (the review's
    /// W-14).
    let tester: String?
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
            scene: scene, caption: caption, tester: tester, privacy: redactionReasons.contains(.privacy)
        )
        ZStack(alignment: .topLeading) {
            SceneDrawnLightView(parameters: parameters, context: backdrop, motion: motion)
                .environment(\.sceneFigureBody, figureBody)
                .environment(\.sceneCoast, DrawnFigureCoast.coast)
            SceneDrawnLightView(parameters: parameters, context: figure, motion: motion)
                .widgetAccentable()
            if let caption {
                SceneCaptionView(caption: caption, symbol: entry.content.placeholder?.symbol)
                    .padding(8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: label))
    }

    /// The picture's accessibility label: the scene's words, then the placeholder's caption and the tester's line; where the system
    /// hides private content (`privacy`), a private caption and the tester's line are left out.
    static func label(scene: String, caption: SceneWidgetCaption?, tester: String?, privacy: Bool) -> String {
        var parts: [String] = [scene]
        if let caption, !(privacy && caption.isPrivacySensitive) {
            parts.append(caption.text)
        }
        if let tester, !privacy {
            parts.append(tester)
        }
        return parts.joined(separator: ". ")
    }
}

/// What stops the moving figure of the Internal and Beta builds. Either way each drawn widget shows one frame of its clip in the same
/// picture, under the same words, and a touch answers as before (`DrawnFigurePicture`); the Internal build says why.
///
/// - **On one phone** (the outside review's W-4, 20 November 2026; the widget animation plan's "if review or iOS breaks it, turn the
///   switch off"): an App Group boolean the app's Settings row writes ("Moving widget", `DrawnFigureMotionSetting` in
///   App/Home/DrawnFigure.swift, which reloads the widgets), read here before anything else, so a moving figure that misbehaves on
///   one phone (energy, a new iOS) can be stopped without a new build. Absent, the figure moves.
/// - **In a whole build** (25 December 2026, D-UI-25): `LONGROAD_STILL_WIDGET` among a configuration's compilation conditions makes a build
///   whose widget cannot move, for everyone and for good, in case App Review objects to how it moves. No timer is drawn in it at all.
///   Set nowhere today; docs/handoffs/widget-animation.md, "A build whose widget does not move", says where to set it.
enum DrawnFigureMotionSwitch {
    /// The App Group key (the app writes the same one). tools/check-release-harness.sh fails a Release build that contains it.
    static let key = "LongroadDrawnFigureStill"

    /// The build's own switch: its widget never moves.
    static var buildIsStill: Bool {
        #if LONGROAD_STILL_WIDGET
        true
        #else
        false
        #endif
    }

    /// Whether the moving figure is turned off.
    static var isOff: Bool {
        buildIsStill || (UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)?.bool(forKey: key) ?? false)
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
