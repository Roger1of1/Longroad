import SceneEngine
import SceneRendering
import Storage
import SwiftUI
import UIKit
import VitalsCore
import WidgetKit

/// The body Home's picture draws (the figure's daily age, phase 2, 11 November 2026; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §10): the age of the drawn parameters (`SceneParameters.drawnFigureAge`: the
/// morning's record, fixed for the day, or who he was last while today's is not known) in the person's figure family (`SceneScreenModel.figureFamily`), resolved by
/// `SceneFigureBody.resolved(family:level:)`: with only the reference painted, every age draws the reference. A sketched figure
/// (the no-data sketch) is a sketch of whoever he was last. The widgets resolve the same way in their own process (`WidgetStoreAccess`).
///
/// - **DEBUG** adds the TEST-ONLY bodies of the app's bundle (`App/Debug/FigureBodies`: the elder at `old`, the child at `child`)
///   to the catalog, so the UI tests and the screenshot tour show the path from a record to a painted body.
/// - **The drawn widget's emergency stop** (20 November 2026, the outside review's W-4): "Moving widget" (until 25 December 2026
///   "Moving widget figure (beta)") turns the drawn widget's moving figure off and on (`DrawnFigureMotionSetting`, below); in every
///   build since 28 December 2026 (D-UI-34), as that widget is.
///
/// The rest is a tester's, in the Internal build alone (`LONGROAD_MOTION_TEST`) since 25 December 2026 (D-UI-25, plan 3.9): the Beta
/// had these rows until then, and reads none of the values they left.
///
/// - **The preview (beta)**: "How you look (beta)", an age drawn instead of today's for the rest of the day
///   (`FigureAgePreviewSetting`, below). It changes the drawing only: no snapshot, record or report, and Home's words keep the
///   recorded age.
/// - **The drawn widgets' stopwatch (beta)** (27 November 2026): "Widget start times (beta)" opens a page with each drawn widget's
///   latest start and the latest touch on him, every step in milliseconds (`DrawnFigureStopwatchPage`, below; the widget extension
///   writes the file).
/// - **The drawn widget's clip preview (beta)** (28 November 2026): "Widget clip (beta)" picks what he does on the Home Screen
///   whatever the day, or a layer of the picture left out (`DrawnFigureClipPreviewSetting`, below), or follows the day (the default).
enum DrawnFigure {

    /// The body for `parameters` at `date`; nil draws the reference figure. `previews`: the Internal build's preview may apply (Home's
    /// own picture; not the example, which keeps the reference).
    @MainActor
    static func body(for parameters: SceneParameters, family: String, at date: Date, previews: Bool) -> SceneFigureBody? {
        let recorded: FigureAgeLevel? = parameters.drawnFigureAge
        #if LONGROAD_MOTION_TEST
        let sketched: Bool = parameters.sketch.contains(.figureSketch)
        let level: FigureAgeLevel? = previews
            ? FigureAgeOverride.drawn(
                recorded: recorded, override: FigureAgePreviewSetting.shared.stored, sketched: sketched, at: date,
                calendar: .autoupdatingCurrent
            )
            : recorded
        #else
        let level: FigureAgeLevel? = recorded
        #endif
        #if DEBUG
        return SceneFigureBody.resolved(family: family, level: level, includingBodiesIn: .main)
        #else
        return SceneFigureBody.resolved(family: family, level: level)
        #endif
    }

    /// The body of a day's head on the "You today" page's week strip: the family's body at that day's recorded age (no preview).
    @MainActor
    static func headBody(level: FigureAgeLevel, family: String) -> SceneFigureBody? {
        #if DEBUG
        return SceneFigureBody.resolved(family: family, level: level, includingBodiesIn: .main)
        #else
        return SceneFigureBody.resolved(family: family, level: level)
        #endif
    }

    /// Settings' "How you look (beta)" row in the Internal build; nothing in any other build.
    @MainActor @ViewBuilder
    static var settingsRow: some View {
        #if LONGROAD_MOTION_TEST
        FigureAgePreviewRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Moving widget" row, the drawn widget's emergency stop; nothing in a build whose widget never moves
    /// (`LONGROAD_STILL_WIDGET`: docs/handoffs/widget-animation.md).
    @MainActor @ViewBuilder
    static var widgetMotionRow: some View {
        #if !LONGROAD_STILL_WIDGET
        DrawnFigureMotionRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Widget start times (beta)" row in the Internal build (the drawn widgets' stopwatch); nothing in any other build.
    @MainActor @ViewBuilder
    static var widgetStopwatchRow: some View {
        #if LONGROAD_MOTION_TEST
        DrawnFigureStopwatchRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Widget clip (beta)" row in the Internal build (the drawn widget's clip preview); nothing in any other build.
    @MainActor @ViewBuilder
    static var widgetClipRow: some View {
        #if LONGROAD_MOTION_TEST
        DrawnFigureClipPreviewRow()
        #else
        EmptyView()
        #endif
    }

    /// What the simulator's check asks the widgets to show, among the app's launch arguments (the setting below); nothing in any build but the Internal.
    @MainActor
    static func followsTheLaunch() {
        #if LONGROAD_MOTION_TEST
        DrawnFigureClipPreviewSetting.shared.followsTheLaunch()
        #endif
    }

    /// Removes what the drawn widget's extension keeps in the App Group container (Delete All Data, `AppEnvironment.deleteAllData`): what
    /// he did last on the Home Screen, which came from the person's day (`DrawnFigureRecordFiles`), and the stopwatch, which the
    /// Internal build writes, as the Beta did until 25 December 2026.
    static func clearWidgetFiles() {
        DrawnFigureRecordFiles.remove()
        DrawnFigureStopwatchFile.remove()
    }

    /// The App Group keys the beta builds' drawn-figure widgets wrote until 20 November 2026, one breadcrumb per widget of what
    /// it last drew (its diagnostic line, which names the day's state: "tired yawn", "hands on knees"); nothing read them. Every
    /// build removes them at launch (the review's W-13), so a phone that moves from a TestFlight build to the public one keeps
    /// none; the widgets no longer write them.
    static let widgetBreadcrumbPrefix = "widget.drawnFigure."

    /// Removes the drawn-figure widgets' breadcrumbs (`widgetBreadcrumbPrefix`) from `defaults` (the App Group's).
    static func clearWidgetBreadcrumbs(in defaults: UserDefaults? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)) {
        guard let defaults else { return }
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(widgetBreadcrumbPrefix) {
            defaults.removeObject(forKey: key)
        }
    }

    /// Draws Home's picture again when the preview changes (the Internal build); nothing in any other build.
    struct Refresh: ViewModifier {
        func body(content: Content) -> some View {
            #if LONGROAD_MOTION_TEST
            content.modifier(FigureAgePreviewRefresh())
            #else
            content
            #endif
        }
    }
}

/// The drawn-figure widgets' emergency stop (20 November 2026, the outside review's W-4; the widget animation plan's "if review or
/// iOS breaks it, turn the switch off"): on, the Home Screen widget holds him still. Stored in the App Group, where the
/// widget reads it first (`DrawnFigureMotionSwitch` in
/// Widget/DrawnFigure/DrawnFigureWidget.swift, the same key); absent, he moves. Never in a backup (it is not an `AppPreferences`
/// field); Delete All Data clears it with the App Group's other defaults.
@Observable @MainActor
final class DrawnFigureMotionSetting {
    /// The App Group key (the widget reads the same one).
    static let key = "LongroadDrawnFigureStill"

    static let shared = DrawnFigureMotionSetting()

    /// Whether the moving figure is turned off.
    private(set) var isStill: Bool

    private init() {
        isStill = Self.defaults?.bool(forKey: Self.key) ?? false
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) }

    /// Turns the moving figure on or off and asks the widgets to draw again (a person's tap in Settings); nothing when it is
    /// so already.
    func setMoving(_ moving: Bool) {
        guard moving == isStill else { return }
        if moving {
            Self.defaults?.removeObject(forKey: Self.key)
        } else {
            Self.defaults?.set(true, forKey: Self.key)
        }
        isStill = !moving
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// "Moving widget" (until 25 December 2026 "Moving widget figure (beta)", with a sentence about what a tester does with it): ticked, he
/// moves in the widget (the default); unticked, he stands still in the same picture. The tick box shows the stored value when the row
/// appears and stores each change.
struct DrawnFigureMotionRow: View {
    @State private var moving: Bool = true

    var body: some View {
        TickBoxRow(title: Text("settings.movingWidget"), isOn: $moving)
            .onAppear {
                moving = !DrawnFigureMotionSetting.shared.isStill
            }
            .onChange(of: moving) { _, now in
                DrawnFigureMotionSetting.shared.setMoving(now)
            }
    }
}

/// The drawn widgets' stopwatch, as the app reads it (27 November 2026; Roger, TestFlight 2171.2: both drawn widgets stood still a
/// long, unpredictable while after he added them, and nobody had measured why on a phone): the JSON file the widget extension
/// writes in the App Group container (`DrawnFigureStopwatchLog` in Widget/DrawnFigure/DrawnFigureStopwatchLog.swift, the same name),
/// SceneRendering's `DrawnFigureStopwatch` its model. Read when the page opens; removed by Delete All Data
/// (`DrawnFigure.clearWidgetFiles`). The Internal build writes it and shows it; every other build only removes it, since the Beta did
/// both until 25 December 2026. Only event kinds, widget kinds and sizes, the build and times, and what was picked in "Widget clip
/// (beta)" (never the day's own choice): nothing of the person's.
enum DrawnFigureStopwatchFile {
    /// The record's file name (the widget's `DrawnFigureStopwatchLog.fileName` is the same).
    static let fileName = "drawn-figure-stopwatch.json"

    /// `Library/Caches/drawn-figure-stopwatch.json` in the App Group container; nil without one.
    static var url: URL? {
        guard let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier) else {
            return nil
        }
        let caches: URL = container.appendingPathComponent("Library/Caches", isDirectory: true)
        return caches.appendingPathComponent(fileName, isDirectory: false)
    }

    /// Removes the file (Delete All Data); nothing when there is none.
    static func remove() {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// What each drawn widget gave the system last, beside the stopwatch (`DrawnFigureRecords` in
/// Widget/DrawnFigure/DrawnFigureRecords.swift, the same names): how old he looked and what he did, so that the widget's next
/// timeline goes on where he is; and what became of that timeline (`DrawnFigureReceipt`). The app removes them, and lists the second kind in the
/// diagnostics report (`AppEnvironment.diagnosticsReport`).
enum DrawnFigureRecordFiles {
    static let prefix = "drawn-figure-life."
    static let receiptSuffix = ".receipt.json"

    private static var all: [URL] {
        guard let caches = DrawnFigureStopwatchFile.url?.deletingLastPathComponent(),
              let names = try? FileManager.default.contentsOfDirectory(atPath: caches.path)
        else { return [] }
        return names.filter { $0.hasPrefix(prefix) }.sorted().map { caches.appendingPathComponent($0, isDirectory: false) }
    }

    static func remove() {
        for url in all { try? FileManager.default.removeItem(at: url) }
    }

    /// By the widget's kind and size ("com.longroad.app.widget.drawn-prototype.small").
    static func receipts() -> [(widget: String, receipt: DrawnFigureReceipt)] {
        all.filter { $0.lastPathComponent.hasSuffix(receiptSuffix) }.compactMap { url in
            guard let data = try? Data(contentsOf: url),
                  let receipt = try? JSONDecoder().decode(DrawnFigureReceipt.self, from: data)
            else { return nil }
            let name: String = String(url.lastPathComponent.dropFirst(prefix.count).dropLast(receiptSuffix.count))
            return (widget: name, receipt: receipt)
        }
    }
}

#if LONGROAD_MOTION_TEST
/// The Internal build's figure preview (11 November 2026, Roger's prototype of the daily age; the Beta's too until 25 December 2026): Today (the default: the recorded age),
/// Child, Grown-up or Old-timer, drawn on Home and the widgets for the rest of the calendar day it is chosen on, then Today again
/// (`FigureAgeOverride`). Stored in the App Group so the widgets read it (`WidgetStoreAccess`); never recorded anywhere else and
/// never in a backup (it is not an `AppPreferences` field). Observable, so Home's picture and the Settings row follow a change at
/// once.
@Observable @MainActor
final class FigureAgePreviewSetting {
    /// The App Group key (the widget reads the same one). `tools/check-release-harness.sh` fails a Release build that contains it.
    static let key = "LongroadFigureAgePreview"

    static let shared = FigureAgePreviewSetting()

    /// The stored choice (it may have lapsed; `FigureAgeOverride.drawn` checks the day).
    private(set) var stored: FigureAgeOverride?

    private init() {
        stored = FigureAgeOverride.decoded(Self.defaults?.data(forKey: Self.key))
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) }

    /// The age chosen for today; nil: Today (none, or a choice from another day).
    func chosen(at date: Date) -> FigureAgeLevel? {
        stored.flatMap { $0.holds(at: date, calendar: .autoupdatingCurrent) ? $0.level : nil }
    }

    /// Chooses `level` for the rest of today (nil: Today) and asks the widgets to draw again (a person's tap in the Internal build; the
    /// reload budget's reasons are the scene's own).
    func choose(_ level: FigureAgeLevel?, at date: Date) {
        let override: FigureAgeOverride? = level.map { FigureAgeOverride(level: $0, chosenAt: date, calendar: .autoupdatingCurrent) }
        if let data = override?.encoded() {
            Self.defaults?.set(data, forKey: Self.key)
        } else {
            Self.defaults?.removeObject(forKey: Self.key)
        }
        stored = override
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// "How you look (beta)": a tap steps through Today, Child, Grown-up and Old-timer; the value shows the choice.
struct FigureAgePreviewRow: View {
    static let order: [FigureAgeLevel?] = [nil, .child, .middle, .old]

    var body: some View {
        let setting: FigureAgePreviewSetting = FigureAgePreviewSetting.shared
        let chosen: FigureAgeLevel? = setting.chosen(at: AppClock.now())
        RuledRow(
            title: Text("settings.agePreview.title"), subtitle: Text("settings.agePreview.footer"),
            action: {
                let index: Int = Self.order.firstIndex(of: chosen) ?? 0
                setting.choose(Self.order[(index + 1) % Self.order.count], at: AppClock.now())
            }
        ) {
            Text(Self.valueKey(chosen))
                .notebookText(.secondary)
        }
        .accessibilityValue(Text(Self.valueKey(chosen)))
        .accessibilityHint(Text("settings.agePreview.hint"))
    }

    static func valueKey(_ level: FigureAgeLevel?) -> LocalizedStringKey {
        switch level {
        case nil: "settings.agePreview.today"
        case .child?: "settings.agePreview.child"
        case .middle?: "settings.agePreview.middle"
        case .old?: "settings.agePreview.old"
        }
    }
}

/// Draws its content again whenever the preview changes.
private struct FigureAgePreviewRefresh: ViewModifier {
    func body(content: Content) -> some View {
        content.id(FigureAgePreviewSetting.shared.stored)
    }
}

/// What the stopwatch's page reads (`DrawnFigureStopwatchPage`).
extension DrawnFigureStopwatchFile {
    /// The drawn widgets' kinds (the widget target's `DrawnFigureWidget.kind` and `TouchTestWidget.kind`), in the page's order.
    static let prototypeKind = "com.longroad.app.widget.drawn-prototype"
    static let touchTestKind = "com.longroad.app.widget.words-test"

    /// The record; empty when there is none or it cannot be read.
    static func read() -> DrawnFigureStopwatch.Record {
        DrawnFigureStopwatch.Record.decoded(url.flatMap { try? Data(contentsOf: $0) })
    }

    /// The widgets to show: the two drawn widgets first, then any other kind the record names.
    static func widgets(in record: DrawnFigureStopwatch.Record) -> [String] {
        let named: [String] = DrawnFigureStopwatch.widgets(in: record.events)
        let known: [String] = [prototypeKind, touchTestKind].filter { named.contains($0) }
        return known + named.filter { !known.contains($0) }
    }
}

/// "Widget start times (beta)": opens the stopwatch's page (`DrawnFigureStopwatchPage`).
struct DrawnFigureStopwatchRow: View {
    @State private var showsPage = false

    var body: some View {
        RuledRow(
            title: Text("settings.widgetStopwatch.title"), subtitle: Text("settings.widgetStopwatch.footer"), showsChevron: true,
            action: { showsPage = true }
        ) {
            EmptyView()
        }
        .sheet(isPresented: $showsPage) {
            DrawnFigureStopwatchPage(close: { showsPage = false })
        }
    }
}

/// The stopwatch's page: for each drawn widget its latest start (`DrawnFigureStopwatch.latestStart(of:in:)`) and the latest touch on him
/// (`latestTouch(of:in:)`, 26 December 2026), every step's time in milliseconds since the first, what it was (the extension starting, a
/// placeholder, a snapshot, a touch, a timeline, an entry drawn: its first frame, a still or moving, and what was picked in "Widget clip
/// (beta)") with its size and its numbers, and the build. Plain on purpose: a look tells how long he stood still, how soon he answered,
/// and where the time went. Read when it opens; it does not follow the file while open.
struct DrawnFigureStopwatchPage: View {
    let close: () -> Void

    @State private var record: DrawnFigureStopwatch.Record = DrawnFigureStopwatchFile.read()

    var body: some View {
        let widgets: [String] = DrawnFigureStopwatchFile.widgets(in: record)
        DetailSheetFrame(
            mark: .page, label: Text("settings.sceneFocus.header"), title: Text("settings.widgetStopwatch.title"),
            close: NotebookCloseAction(identifier: "settings.widgetStopwatch.close", action: close)
        ) {
            VStack(alignment: .leading, spacing: 18) {
                Text("settings.widgetStopwatch.lead")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                if widgets.isEmpty {
                    Text("settings.widgetStopwatch.empty")
                        .notebookText(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(widgets, id: \.self) { widget in
                    if let start = DrawnFigureStopwatch.latestStart(of: widget, in: record.events) {
                        DrawnFigureStopwatchSequenceView(sequence: start, isTouch: false)
                    }
                    if let touch = DrawnFigureStopwatch.latestTouch(of: widget, in: record.events) {
                        DrawnFigureStopwatchSequenceView(sequence: touch, isTouch: true)
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// One widget's latest start, or the latest touch on it: its name and build, then a line a step.
private struct DrawnFigureStopwatchSequenceView: View {
    let sequence: DrawnFigureStopwatch.Sequence
    let isTouch: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Self.name(sequence.widget)
                .notebookText(.sectionTitle)
            if isTouch {
                Text("settings.widgetStopwatch.latestTouch")
                    .notebookText(.secondary)
            }
            Text("settings.widgetStopwatch.build \(sequence.build)")
                .notebookText(.secondary)
            ForEach(Array(sequence.steps.enumerated()), id: \.offset) { _, step in
                DrawnFigureStopwatchStepView(step: step)
            }
        }
        .accessibilityElement(children: .combine)
    }

    static func name(_ widget: String) -> Text {
        switch widget {
        case DrawnFigureStopwatchFile.prototypeKind: Text("settings.widgetStopwatch.prototype")
        case DrawnFigureStopwatchFile.touchTestKind: Text("settings.widgetStopwatch.touchTest")
        default: Text(verbatim: widget)
        }
    }
}

/// One step: its time since the first, then what it was and its numbers.
private struct DrawnFigureStopwatchStepView: View {
    let step: DrawnFigureStopwatch.Step

    var body: some View {
        let event: DrawnFigureStopwatch.Event = step.event
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("settings.widgetStopwatch.ms \(step.sinceStart)")
                .notebookFont(NotebookFont.fact)
                .foregroundStyle(NotebookColor.ink.color)
                .frame(minWidth: 84, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Self.what(event))
                        .notebookText(.body)
                    if let size = event.size {
                        Text(Self.size(size))
                            .notebookText(.secondary)
                    }
                }
                if let detail = Self.detail(event) {
                    Text(detail)
                        .notebookText(.secondary)
                }
                // What was picked in "Widget clip (beta)", where the entry showed that (the day's own choice is never recorded):
                // "Picked in Settings: Grown-up · Walk".
                if let clip = event.clip {
                    let words: String = DrawnFigureClipPreviewRow.words(clip) ?? clip
                    Text("settings.widgetStopwatch.clip \(words)")
                        .notebookText(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    static func what(_ event: DrawnFigureStopwatch.Event) -> LocalizedStringKey {
        switch event.kind {
        case .launch: "settings.widgetStopwatch.launch"
        case .placeholder: "settings.widgetStopwatch.placeholder"
        case .snapshot: event.gallery == true ? "settings.widgetStopwatch.gallery" : "settings.widgetStopwatch.snapshot"
        case .timeline: "settings.widgetStopwatch.timeline"
        case .touch: "settings.widgetStopwatch.touch"
        case .rendered:
            switch event.picture {
            case .firstFrame?: "settings.widgetStopwatch.firstFrame"
            case .moving?: "settings.widgetStopwatch.moving"
            case .still?, nil: "settings.widgetStopwatch.still"
            }
        }
    }

    static func size(_ size: String) -> LocalizedStringKey {
        switch size {
        case "small": "settings.widgetStopwatch.small"
        case "medium": "settings.widgetStopwatch.medium"
        default: "settings.widgetStopwatch.otherSize"
        }
    }

    static func detail(_ event: DrawnFigureStopwatch.Event) -> LocalizedStringKey? {
        switch event.kind {
        case .launch, .touch:
            return nil
        case .placeholder, .snapshot:
            guard let took = event.tookMs else { return nil }
            return "settings.widgetStopwatch.took \(took)"
        case .timeline:
            let entries: Int = event.entries ?? 0
            let took: Int = event.tookMs ?? 0
            if event.startsStill == true {
                return "settings.widgetStopwatch.startsStill \(entries) \(took)"
            }
            return "settings.widgetStopwatch.movesAtOnce \(entries) \(took)"
        case .rendered:
            guard let late = event.lateMs else { return nil }
            if late >= 0 {
                return "settings.widgetStopwatch.late \(late)"
            }
            let early: Int = -late
            return "settings.widgetStopwatch.early \(early)"
        }
    }
}

/// What a tester sees him do on the Home Screen, whatever the day (28 November 2026; Roger asked to look at every new drawn loop on his phone):
/// nil follows the day (the default); somebody who does one thing all the time (`middle.walk`, `old.seatTired`), read from the widget
/// extension's own table, so that a film that is drawn later is offered with no change here; one who leaves and another who comes, twelve seconds later
/// and once (`old.child`); or his day with one layer left out
/// (`off.ground`), to see on a phone what it costs. Stored in the App Group in the words of WidgetCore's `DrawnFilmPick`, which the app does
/// not link; the widget reads the same key (`DrawnFilmPickSwitch` in Widget/DrawnFigure/DrawnFilmDiagnostic.swift). Never in a backup (it is
/// not an `AppPreferences` field); Delete All Data clears it with the App Group's other defaults. Unlike the figure preview it does not
/// lapse at the day's end, and the widget's line says when something is picked.
@Observable @MainActor
final class DrawnFigureClipPreviewSetting {
    /// The App Group key (the widget reads the same one). `tools/check-release-harness.sh` fails a Release build that contains it.
    static let key = "LongroadDrawnFigureClip"

    static let shared = DrawnFigureClipPreviewSetting()

    /// What can be picked: for each age, youngest first, what there is a film of, then the layers.
    let picks: [String]

    /// What is picked; nil follows the day.
    private(set) var chosen: String?

    private init() {
        picks = Self.readPicks()
        chosen = Self.defaults?.string(forKey: Self.key)
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) }

    /// Picks `pick` (nil: follow the day) and asks the widgets to draw again (a person's tap in the Internal build).
    func choose(_ pick: String?) {
        if let pick {
            Self.defaults?.set(pick, forKey: Self.key)
        } else {
            Self.defaults?.removeObject(forKey: Self.key)
        }
        chosen = pick
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// What the simulator's check has the widgets show (tools/widget-sim-check.sh; UITests/WidgetSimCheckTests.swift): `-LongroadDrawnFigureClip
    /// old.child` among the app's launch arguments, or `day` to follow the day again. Picked as the row picks it, once the app is in front: the system
    /// draws a widget again at once only for an app that is. (Out of the arguments themselves: the app's own defaults outlive a deletion, and nothing
    /// here looks into them.)
    func followsTheLaunch() {
        let arguments: [String] = ProcessInfo.processInfo.arguments
        guard let option = arguments.firstIndex(of: "-" + Self.key), arguments.indices.contains(option + 1) else { return }
        let asked: String = arguments[option + 1]
        Task {
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification) {
                choose(asked == "day" ? nil : asked)
                return
            }
        }
    }

    /// The ages, what a day can ask of him and the layers, in the order the row lists them (WidgetCore's `DrawnFilmDoing` and
    /// `DrawnFilmPick.Layer`; DrawnFilmShownTests holds these to them).
    static let ages: [String] = ["child", "middle", "old"]
    static let doings: [String] = ["walk", "walkTired", "seat", "seatTired", "sleep", "run"]
    static let layers: [String] = ["off.ground", "off.coast", "off.strokes", "off.straightFace", "off.people", "off.ink"]

    /// From the widget extension's `drawn-film.json` (the app bundles none of its own); empty when it cannot be read.
    static func readPicks() -> [String] {
        let table: URL? = Bundle.main.builtInPlugInsURL?.appendingPathComponent("LongroadWidget.appex/drawn-film.json")
        guard let table, let data = try? Data(contentsOf: table) else { return [] }
        return picks(inTable: data)
    }

    /// The films the table has (`ages.<age>.channels.<what he does>`), in the row's order, whoever can leave for whom (both have a `passage`), and the
    /// layers.
    static func picks(inTable data: Data) -> [String] {
        let object: [String: Any]? = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let table: [String: Any] = object?["ages"] as? [String: Any] ?? [:]
        var found: [String] = []
        for age in ages {
            let person: [String: Any] = table[age] as? [String: Any] ?? [:]
            let films: [String: Any] = person["channels"] as? [String: Any] ?? [:]
            found += doings.filter { films[$0] != nil }.map { age + "." + $0 }
        }
        let goers: [String] = ages.filter { (table[$0] as? [String: Any])?["passage"] != nil }
        let changes: [String] = goers.flatMap { one in goers.filter { $0 != one }.map { one + "." + $0 } }
        return found.isEmpty ? [] : found + changes + layers
    }
}

/// "Widget clip (beta)": a tap steps through "Follow the day" and everything that can be picked; the value shows the choice.
struct DrawnFigureClipPreviewRow: View {
    var body: some View {
        let setting: DrawnFigureClipPreviewSetting = DrawnFigureClipPreviewSetting.shared
        let order: [String?] = [nil] + setting.picks.map { Optional($0) }
        let chosen: String? = setting.chosen
        let value: Text = Self.value(chosen)
        RuledRow(
            title: Text("settings.widgetClip.title"),
            action: {
                let index: Int = order.firstIndex(of: chosen) ?? 0
                setting.choose(order[(index + 1) % order.count])
            }
        ) {
            value
                .notebookText(.secondary)
        }
        .accessibilityValue(value)
        .accessibilityHint(Text("settings.widgetClip.hint"))
    }

    static func value(_ pick: String?) -> Text {
        guard let pick, let label = words(pick) else { return Text("settings.widgetClip.day") }
        return Text(verbatim: label)
    }

    /// A pick in words, "Grown-up · Walk", "Old-timer → Child" or "No coast": the row's value, and the stopwatch page's line; what has no words of its
    /// own by its name in the table; nil for a value with no dot.
    static func words(_ pick: String) -> String? {
        if let layer = layerWords(pick) { return layer }
        guard let dot = pick.firstIndex(of: ".") else { return nil }
        let age: String = String(pick[..<dot])
        let action: String = String(pick[pick.index(after: dot)...])
        if let next = ageWords(action) { return (ageWords(age) ?? age) + " → " + next }
        return (ageWords(age) ?? age) + " · " + (doingWords(action) ?? action)
    }

    static func layerWords(_ pick: String) -> String? {
        switch pick {
        case "off.ground": String(localized: "settings.widgetClip.noGround")
        case "off.coast": String(localized: "settings.widgetClip.noCoast")
        case "off.strokes": String(localized: "settings.widgetClip.noStrokes")
        case "off.straightFace": String(localized: "settings.widgetClip.slanted")
        case "off.people": String(localized: "settings.widgetClip.noPeople")
        case "off.ink": String(localized: "settings.widgetClip.noInk")
        default: nil
        }
    }

    static func ageWords(_ age: String) -> String? {
        switch age {
        case "child": String(localized: "settings.widgetClip.child")
        case "middle": String(localized: "settings.widgetClip.middle")
        case "old": String(localized: "settings.widgetClip.old")
        default: nil
        }
    }

    static func doingWords(_ doing: String) -> String? {
        switch doing {
        case "walk": String(localized: "settings.widgetClip.walk")
        case "walkTired": String(localized: "settings.widgetClip.walkTired")
        case "seat": String(localized: "settings.widgetClip.seat")
        case "seatTired": String(localized: "settings.widgetClip.seatTired")
        case "sleep": String(localized: "settings.widgetClip.sleep")
        case "run": String(localized: "settings.widgetClip.run")
        default: nil
        }
    }
}
#endif
