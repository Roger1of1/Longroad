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
/// - **The preview (beta)**: in builds compiled with `LONGROAD_FREE` (the Beta and Internal configurations, never the public
///   Release one) Settings offers "Figure preview (beta)", an age drawn instead of today's for the rest of the day
///   (`FigureAgePreviewSetting`, below). It changes the drawing only: no snapshot, record or report, and Home's words keep the
///   recorded age. The public Release build compiles none of it (`tools/check-release-harness.sh` looks for its name there).
///   This file and `BuildVariant` are the app's only readers of `LONGROAD_FREE` (`BuildVariantGuardTests`).
/// - **The drawn widget's kill switch (beta)** (20 November 2026, the outside review's W-4): "Moving widget figure (beta)" turns
///   the drawn-figure widgets' moving figure off and on (`DrawnFigureMotionSetting`, below); compiled only with `LONGROAD_FREE`.
/// - **The drawn widgets' stopwatch (beta)** (27 November 2026): "Widget start times (beta)" opens a page with each drawn widget's
///   latest start, every step in milliseconds (`DrawnFigureStopwatchPage`, below; the widget extension writes the file); Delete
///   All Data removes the file (`clearWidgetStopwatch`). Compiled only with `LONGROAD_FREE`.
enum DrawnFigure {

    /// The body for `parameters` at `date`; nil draws the reference figure. `previews`: a beta build's preview may apply (Home's
    /// own picture; not the example, which keeps the reference).
    @MainActor
    static func body(for parameters: SceneParameters, family: String, at date: Date, previews: Bool) -> SceneFigureBody? {
        let sketched: Bool = parameters.sketch.contains(.figureSketch)
        let recorded: FigureAgeLevel? = sketched ? nil : parameters.figureAge
        #if LONGROAD_FREE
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

    /// Settings' "Figure preview (beta)" row in a beta build; nothing in any other build.
    @MainActor @ViewBuilder
    static var settingsRow: some View {
        #if LONGROAD_FREE
        FigureAgePreviewRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Moving widget figure (beta)" row in a beta build (the drawn-figure widgets' kill switch); nothing in any other
    /// build.
    @MainActor @ViewBuilder
    static var widgetMotionRow: some View {
        #if LONGROAD_FREE
        DrawnFigureMotionRow()
        #else
        EmptyView()
        #endif
    }

    /// Settings' "Widget start times (beta)" row in a beta build (the drawn widgets' stopwatch); nothing in any other build.
    @MainActor @ViewBuilder
    static var widgetStopwatchRow: some View {
        #if LONGROAD_FREE
        DrawnFigureStopwatchRow()
        #else
        EmptyView()
        #endif
    }

    /// Removes the drawn widgets' stopwatch, the file the beta builds' widget extension writes in the App Group container (Delete
    /// All Data, `AppEnvironment.deleteAllData`); nothing in any other build, which neither writes nor names it. Its only content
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

    /// Draws Home's picture again when the preview changes (a beta build); nothing in any other build.
    struct Refresh: ViewModifier {
        func body(content: Content) -> some View {
            #if LONGROAD_FREE
            content.modifier(FigureAgePreviewRefresh())
            #else
            content
            #endif
        }
    }
}

#if LONGROAD_FREE
/// The beta builds' figure preview (11 November 2026, Roger's prototype of the daily age): Today (the default: the recorded age),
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

    /// Chooses `level` for the rest of today (nil: Today) and asks the widgets to draw again (a person's tap in a beta build; the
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

/// The drawn-figure widgets' kill switch (20 November 2026, the outside review's W-4; the widget animation plan's "if review or
/// iOS breaks it, turn the switch off"): on, the beta builds' "drawn figure (prototype)" and motion test widgets draw their
/// stills instead of the moving figure, and say so on their line. Stored in the App Group, where the widget reads it first
/// (`DrawnFigureMotionSwitch` in Widget/DrawnFigure/DrawnFigureWidget.swift, the same key); absent, the figure moves. Never in a
/// backup (it is not an `AppPreferences` field); Delete All Data clears it with the App Group's other defaults.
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

    /// Turns the moving figure on or off and asks the widgets to draw again (a person's tap in a beta build); nothing when it is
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

/// "Moving widget figure (beta)": ticked, the drawn widgets' figure moves (the default); unticked, they draw their stills. The
/// tick box shows the stored value when the row appears and stores each change.
struct DrawnFigureMotionRow: View {
    @State private var moving: Bool = true

    var body: some View {
        TickBoxRow(title: Text("settings.widgetMotion.title"), subtitle: Text("settings.widgetMotion.footer"), isOn: $moving)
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
/// writes in the App Group container (`DrawnFigureStopwatchLog` in Widget/DrawnFigure/DrawnFigureWidget.swift, the same name),
/// SceneRendering's `DrawnFigureStopwatch` its model. Read when the page opens; removed by Delete All Data
/// (`DrawnFigure.clearWidgetStopwatch`). Only event kinds, widget kinds and sizes, the build and times: nothing of the person's.
/// The file's name is a Release-only needle of tools/check-release-harness.sh.
enum DrawnFigureStopwatchFile {
    /// The record's file name (the widget's `DrawnFigureStopwatchLog.fileName` is the same).
    static let fileName = "drawn-figure-stopwatch.json"

    /// The drawn widgets' kinds (the widget target's `DrawnFigureWidget.kind` and `MotionTestWidget.kind`), in the page's order.
    static let prototypeKind = "com.longroad.app.widget.drawn-prototype"
    static let motionTestKind = "com.longroad.app.widget.motion-test"

    /// `Library/Caches/drawn-figure-stopwatch.json` in the App Group container; nil without one.
    static var url: URL? {
        guard let container = try? VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier) else {
            return nil
        }
        let caches: URL = container.appendingPathComponent("Library/Caches", isDirectory: true)
        return caches.appendingPathComponent(fileName, isDirectory: false)
    }

    /// The record; empty when there is none or it cannot be read.
    static func read() -> DrawnFigureStopwatch.Record {
        DrawnFigureStopwatch.Record.decoded(url.flatMap { try? Data(contentsOf: $0) })
    }

    /// Removes the file (Delete All Data); nothing when there is none.
    static func remove() {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return }
        try? FileManager.default.removeItem(at: url)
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
/// its first frame, a still or moving) with its size and its numbers, and the build. Plain on purpose: a look tells how long the
/// figure stood still and where the time went. Read when it opens; it does not follow the file while open.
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
#endif
