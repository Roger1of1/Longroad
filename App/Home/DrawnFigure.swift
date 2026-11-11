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
#endif
