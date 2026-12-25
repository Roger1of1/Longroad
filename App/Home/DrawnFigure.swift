import SceneEngine
import SceneRendering
import Storage
import SwiftUI
import VitalsCore
#if LONGROAD_FREE
import WidgetKit
#endif

/// The body Home's picture draws (the figure's daily age, phase 2, 11 November 2026; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §10): the day's age from the drawn parameters (`SceneParameters.figureAge`,
/// the morning's record, fixed for the day) in the person's figure family (`SceneScreenModel.figureFamily`), resolved by
/// `SceneFigureBody.resolved(family:level:)`: with only the reference painted, every age draws the reference. A sketched figure
/// (the no-data sketch) keeps the reference. The widgets resolve the same way in their own process (`WidgetStoreAccess`).
///
/// - **DEBUG** adds the TEST-ONLY bodies of the app's bundle (`App/Debug/FigureBodies`: the elder at `old`, the child at `child`)
///   to the catalog, so the UI tests and the screenshot tour show the path from a record to a painted body.
/// - **The drawn widget's emergency stop** (20 November 2026, the outside review's W-4): "Moving widget" (until 25 December 2026
///   "Moving widget figure (beta)") turns the drawn widget's moving figure off and on (`DrawnFigureMotionSetting`, below); in the builds
///   that have that widget, compiled with `LONGROAD_FREE` (the Beta and Internal configurations, never the public Release one).
///
/// The rest is a tester's, in the Internal build alone (`LONGROAD_MOTION_TEST`) since 25 December 2026 (D-UI-25, plan 3.9): the Beta
/// had these rows until then, and reads none of the values they left.
///
/// - **The preview (beta)**: "Figure preview (beta)", an age drawn instead of today's for the rest of the day
///   (`FigureAgePreviewSetting`, below). It changes the drawing only: no snapshot, record or report, and Home's words keep the
///   recorded age.
/// - **The drawn widgets' stopwatch (beta)** (27 November 2026): "Widget start times (beta)" opens a page with each drawn widget's
///   latest start, every step in milliseconds (`DrawnFigureStopwatchPage`, below; the widget extension writes the file), and
///   since 28 November 2026 the pack an entry showed where it was picked in "Widget clip (beta)"; Delete All Data removes the
///   file (`clearWidgetStopwatch`), in the Beta too, whose older builds wrote it.
/// - **The drawn widget's clip preview (beta)** (28 November 2026): "Widget clip (beta)" picks one of the drawn packs the widget's
///   table holds (seven on 28 November 2026) for the drawn-figure prototype to play whatever the day
///   (`DrawnFigureClipPreviewSetting`, below), or follows the day (the default). The app itself plays no drawn clip: Home draws the
///   rig's figure.
enum DrawnFigure {

    /// The body for `parameters` at `date`; nil draws the reference figure. `previews`: the Internal build's preview may apply (Home's
    /// own picture; not the example, which keeps the reference).
    @MainActor
    static func body(for parameters: SceneParameters, family: String, at date: Date, previews: Bool) -> SceneFigureBody? {
        let sketched: Bool = parameters.sketch.contains(.figureSketch)
        let recorded: FigureAgeLevel? = sketched ? nil : parameters.figureAge
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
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

    /// The body of a day's head on the "Today's age" page's week strip: the family's body at that day's recorded age (no preview).
    @MainActor
    static func headBody(level: FigureAgeLevel, family: String) -> SceneFigureBody? {
        #if DEBUG
        return SceneFigureBody.resolved(family: family, level: level, includingBodiesIn: .main)
        #else
        return SceneFigureBody.resolved(family: family, level: level)
        #endif
    }

    /// Settings' "Figure preview (beta)" row in the Internal build; nothing in any other build.
    @MainActor @ViewBuilder
    static var settingsRow: some View {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        FigureAgePreviewRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Moving widget" row, the drawn widget's emergency stop, in the builds that have that widget; nothing in the public
    /// build, nor in one whose widget never moves (`LONGROAD_STILL_WIDGET`: docs/handoffs/widget-animation.md).
    @MainActor @ViewBuilder
    static var widgetMotionRow: some View {
        #if LONGROAD_FREE && !LONGROAD_STILL_WIDGET
        DrawnFigureMotionRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Widget start times (beta)" row in the Internal build (the drawn widgets' stopwatch); nothing in any other build.
    @MainActor @ViewBuilder
    static var widgetStopwatchRow: some View {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        DrawnFigureStopwatchRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Widget clip (beta)" row in the Internal build (the drawn widget's clip preview); nothing in any other build.
    @MainActor @ViewBuilder
    static var widgetClipRow: some View {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        DrawnFigureClipPreviewRow()
        #else
        EmptyView()
        #endif
    }

    /// Removes the drawn widgets' stopwatch, the file the Internal build's widget extension writes in the App Group container, and the
    /// Beta's did until 25 December 2026 (Delete All Data, `AppEnvironment.deleteAllData`); nothing in any other build, which neither
    /// wrote nor names it. Its only content
    /// is event kinds, widget kinds and sizes, the build and times; it goes with everything else Longroad stored.
    static func clearWidgetStopwatch() {
        #if LONGROAD_FREE
        DrawnFigureStopwatchFile.remove()
        #endif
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
            #if LONGROAD_FREE && LONGROAD_MOTION_TEST
            content.modifier(FigureAgePreviewRefresh())
            #else
            content
            #endif
        }
    }
}

#if LONGROAD_FREE
/// The drawn-figure widgets' emergency stop (20 November 2026, the outside review's W-4; the widget animation plan's "if review or
/// iOS breaks it, turn the switch off"): on, the beta builds' drawn-figure widget (their Hillside Walker on the Home Screen
/// since 18 December 2026) and the Internal build's motion test (in Beta too until 17 December 2026) hold him still (in the Internal
/// build their line says so). Stored in the App Group, where the widget reads it first (`DrawnFigureMotionSwitch` in
/// Widget/DrawnFigure/DrawnFigureWidget.swift, the same key); absent, he moves. Never in a backup (it is not an `AppPreferences`
/// field); Delete All Data clears it with the App Group's other defaults.
@Observable @MainActor
final class DrawnFigureMotionSetting {
    /// The App Group key (the widget reads the same one). `tools/check-release-harness.sh` fails a Release build that contains it.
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
/// (`DrawnFigure.clearWidgetStopwatch`). The Internal build writes it and shows it; the Beta, which did both until 25 December 2026, only
/// removes it. Only event kinds, widget kinds and sizes, the build and times, and the drawn pack an
/// entry showed where it was picked in "Widget clip (beta)" (28 November 2026; never the day's own choice): nothing else of the
/// person's. The file's name is a Release-only needle of tools/check-release-harness.sh.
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
#endif

#if LONGROAD_FREE && LONGROAD_MOTION_TEST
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

/// "Figure preview (beta)": a tap steps through Today, Child, Grown-up and Old-timer; the value shows the choice.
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
    /// The drawn widgets' kinds (the widget target's `DrawnFigureWidget.kind` and `MotionTestWidget.kind`), in the page's order.
    static let prototypeKind = "com.longroad.app.widget.drawn-prototype"
    static let motionTestKind = "com.longroad.app.widget.motion-test"

    /// The record; empty when there is none or it cannot be read.
    static func read() -> DrawnFigureStopwatch.Record {
        DrawnFigureStopwatch.Record.decoded(url.flatMap { try? Data(contentsOf: $0) })
    }

    /// The widgets to show: the two drawn widgets first, then any other kind the record names.
    static func widgets(in record: DrawnFigureStopwatch.Record) -> [String] {
        let named: [String] = DrawnFigureStopwatch.widgets(in: record.events)
        let known: [String] = [prototypeKind, motionTestKind].filter { named.contains($0) }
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

/// The stopwatch's page: for each drawn widget its latest start (`DrawnFigureStopwatch.latestStart(of:in:)`), every step's time
/// in milliseconds since the first, what it was (the extension starting, a placeholder, a snapshot, a timeline, an entry drawn:
/// its first frame, a still or moving, and the pack where it was picked in "Widget clip (beta)") with its size and its numbers,
/// and the build. Plain on purpose: a look tells how long the figure stood still and where the time went. Read when it opens; it
/// does not follow the file while open.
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
                        DrawnFigureStopwatchSequenceView(sequence: start)
                    }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// One widget's latest start: its name and build, then a line a step.
private struct DrawnFigureStopwatchSequenceView: View {
    let sequence: DrawnFigureStopwatch.Sequence

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Self.name(sequence.widget)
                .notebookText(.sectionTitle)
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
        case DrawnFigureStopwatchFile.motionTestKind: Text("settings.widgetStopwatch.motionTest")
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
                // The pack, where the entry showed one picked in "Widget clip (beta)" (28 November 2026; the day's own choice is
                // never recorded): "Picked in Settings: Grown-up · Walk".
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
        case .launch:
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

/// The drawn-figure prototype's clip preview (28 November 2026; Roger asked to look at every new drawn loop on his phone, and
/// that the packs stay open to more): nil follows the day (the default: the day's age and state choose the pack), or one of the
/// packs the widget's table holds (`packs`: every age and action under its `ages`, and since 2 December 2026 its `cycles`, the
/// minutes that rest and act, read from the widget extension's own copy of `drawn-loops.json`, so a pack or cycle baked later is
/// offered with no change here), which the widget then plays whatever the day.
/// Stored in the App Group as the pack's raw value, `<age>.<action>` (`middle.walk`: WidgetCore's `DrawnFigurePack.rawValue`;
/// the app does not link WidgetCore), where the widget reads it (`DrawnFigureClipPreviewSwitch` in
/// Widget/DrawnFigure/DrawnFigureWidget.swift, the same key). Never in a backup (it is not an `AppPreferences` field); Delete All
/// Data clears it with the App Group's other defaults. Unlike the figure preview it does not lapse at the day's end: it is for
/// looking at the packs, and the widget's line says when one is picked.
@Observable @MainActor
final class DrawnFigureClipPreviewSetting {
    /// The App Group key (the widget reads the same one). `tools/check-release-harness.sh` fails a Release build that contains it.
    static let key = "LongroadDrawnFigureClip"

    static let shared = DrawnFigureClipPreviewSetting()

    /// The packs the widget's table holds, youngest age first, the known actions first within an age (WidgetCore's
    /// `DrawnFigureAction.known`), then any other by name; empty when the table cannot be read.
    let packs: [String]

    /// The picked pack's raw value; nil follows the day.
    private(set) var chosen: String?

    private init() {
        packs = Self.readPacks()
        chosen = Self.defaults?.string(forKey: Self.key)
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) }

    /// Picks `pack` (nil: follow the day) and asks the widgets to draw again (a person's tap in the Internal build).
    func choose(_ pack: String?) {
        if let pack {
            Self.defaults?.set(pack, forKey: Self.key)
        } else {
            Self.defaults?.removeObject(forKey: Self.key)
        }
        chosen = pack
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The ages in the order the row lists them, and the actions listed first (WidgetCore's `DrawnFigureAction.known`).
    static let ageOrder: [String] = ["child", "middle", "old"]
    static let actionOrder: [String] = [
        "walk", "stand", "seat", "run", "tell", "tiredSeat", "recover", "idleSeat", "idleStand", "idleTiredSeat", "idleTiredStand",
    ]

    /// The packs under `ages` and the cycles under `cycles` in the widget extension's `drawn-loops.json` (the app bundles none
    /// of its own).
    static func readPacks() -> [String] {
        let table: URL? = Bundle.main.builtInPlugInsURL?.appendingPathComponent("LongroadWidget.appex/drawn-loops.json")
        guard let table, let data = try? Data(contentsOf: table) else { return [] }
        return packs(inTable: data)
    }

    /// The packs a table's JSON holds under `ages` and the cycles under `cycles` (an age it knows, an action whose entry is an
    /// object; a pack's and a cycle's names never meet), in the row's order: each age's, the known actions first.
    static func packs(inTable data: Data) -> [String] {
        let object: [String: Any]? = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let ages: [String: Any] = object?["ages"] as? [String: Any] ?? [:]
        let cycles: [String: Any] = object?["cycles"] as? [String: Any] ?? [:]
        var found: [String] = []
        for age in ageOrder {
            let packs: [String: Any] = ages[age] as? [String: Any] ?? [:]
            let minutes: [String: Any] = cycles[age] as? [String: Any] ?? [:]
            var names: [String] = packs.keys.filter { !$0.isEmpty && packs[$0] is [String: Any] }
            names += minutes.keys.filter { !$0.isEmpty && minutes[$0] is [String: Any] && !names.contains($0) }
            let known: [String] = actionOrder.filter { names.contains($0) }
            let others: [String] = names.filter { !actionOrder.contains($0) }.sorted()
            found += (known + others).map { age + "." + $0 }
        }
        return found
    }
}

/// "Widget clip (beta)": a tap steps through "Follow the day" and every pack the widget's table holds; the value shows the choice.
struct DrawnFigureClipPreviewRow: View {
    var body: some View {
        let setting: DrawnFigureClipPreviewSetting = DrawnFigureClipPreviewSetting.shared
        let order: [String?] = [nil] + setting.packs.map { Optional($0) }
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

    /// The value's words: "Follow the day", or the pack's age and action ("Grown-up · Walk"); an age or an action without words
    /// in the catalog by its name in the table (actions are open).
    static func value(_ pack: String?) -> Text {
        guard let pack, let label = words(pack) else { return Text("settings.widgetClip.day") }
        return Text(verbatim: label)
    }

    /// A pack's age and action in words ("Grown-up · Walk"): the row's value, and since 28 November 2026 the stopwatch page's
    /// line for a picked pack; nil for a value with no dot.
    static func words(_ pack: String) -> String? {
        guard let dot = pack.firstIndex(of: ".") else { return nil }
        let age: String = String(pack[..<dot])
        let action: String = String(pack[pack.index(after: dot)...])
        return (ageWords(age) ?? age) + " · " + (actionWords(action) ?? action)
    }

    static func ageWords(_ age: String) -> String? {
        switch age {
        case "child": String(localized: "settings.widgetClip.child")
        case "middle": String(localized: "settings.widgetClip.middle")
        case "old": String(localized: "settings.widgetClip.old")
        default: nil
        }
    }

    static func actionWords(_ action: String) -> String? {
        switch action {
        case "walk": String(localized: "settings.widgetClip.walk")
        case "stand": String(localized: "settings.widgetClip.stand")
        case "seat": String(localized: "settings.widgetClip.seat")
        case "run": String(localized: "settings.widgetClip.run")
        case "tell": String(localized: "settings.widgetClip.tell")
        case "tiredSeat": String(localized: "settings.widgetClip.tiredSeat")
        case "recover": String(localized: "settings.widgetClip.recover")
        case "idleSeat": String(localized: "settings.widgetClip.idleSeat")
        case "idleStand": String(localized: "settings.widgetClip.idleStand")
        case "idleTiredSeat": String(localized: "settings.widgetClip.idleTiredSeat")
        case "idleTiredStand": String(localized: "settings.widgetClip.idleTiredStand")
        default: nil
        }
    }
}
#endif
