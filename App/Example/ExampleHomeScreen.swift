import AppPresentation
import Ingestion
import SwiftUI

/// "See an example" (Roger, 31 October 2026): Home on sample data, full screen over the page it was opened from (the onboarding
/// night-data page, or Home before its first settled picture; `ExampleEntry`). App Review's reviewers usually have no Apple Watch
/// with sleep history; this shows them, and anyone else without nights yet, what Longroad does with them. It is visible and
/// named in the review notes (guideline 2.5.19), and the same in Release, Beta and Internal.
///
/// - **What it shows:** Home itself (`HomePage`): the painted picture with the walking figure, the date, the verdict, the summary
///   line, Notes with the four readout entries (body age veiled until tapped, as on Home) and their four detail pages with the
///   charts (`HomeDetailSheet`). A calm day by default (`ExampleHome.Day.calm`), a steep, rainy one a tap away.
/// - **How it is marked:** "Example" in the header's margin, where Settings sits on Home (`ExampleHomeHeader`), and as the stamp
///   of every detail sheet (`marksExample`); the footer's first button says how to leave: "Back to my data" from Home, "Close
///   example" from onboarding (`ExampleHomeFooter`). VoiceOver's escape closes it too.
/// - **Read-only:** the models read `ExampleHome`, which holds only the sample (no store, HealthKit, notifications, widget reloads,
///   Live Activity or App Store) and refuses any write. Home's own actions are not here: no Settings, no Start focus, no "How do
///   you feel?", no paywall; the footer holds only the way out and the day switch. Nothing the example does reaches the
///   composition root, and closing it leaves the app as it was.
/// - **One moment of a day:** the calm day stands at 10:30 today and the steep, rainy one at 15:00 (`ExampleHome.instant`), the
///   same whenever the example is opened, so its times read as an ordinary day's (woken at 7:00, to bed about 23:30). Home's
///   views draw it at that moment (`HomeExampleChrome.time`, the detail sheets' `fixedTime`); only the figure walks. Switching
///   the day builds a new `ExampleHome` and the two models over it, and starts the page over (Notes closed, body age veiled).
/// - **Built once:** the day and its models (`ExampleSession`: the sample day, its reports, a 28-night series) are made when the
///   page first appears, not in `init`. SwiftUI makes this view again on every update of the page that presents it (Home
///   redraws every second in a session), and a `State` initial value would be built each time and thrown away.
struct ExampleHomeScreen: View {
    let origin: ExampleEntry.Origin
    let onClose: () -> Void

    /// The day shown; nil until the page first appears (`onAppear`).
    @State private var shown: ExampleSession?
    @State private var detail: HomeDetailRoute?
    @State private var notesExpanded = false
    @State private var bodyAgeRevealed = false
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(origin: ExampleEntry.Origin, onClose: @escaping () -> Void) {
        self.origin = origin
        self.onClose = onClose
    }

    /// The calm day; DEBUG's `-DVScreen exampleRain` starts on the steep, rainy one (screenshot tour).
    private static var firstDay: ExampleHome.Day {
        #if DEBUG
        if DebugLaunchScreen.current == .exampleRain { return .steepRain }
        #endif
        return .calm
    }

    var body: some View {
        content
            .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Example.screen)
            .accessibilityAction(.escape) {
                onClose()
            }
            .sheet(item: $detail) { route in
                if let shown {
                    detailSheet(route, of: shown)
                }
            }
            .onAppear {
                if shown == nil { shown = ExampleSession(day: Self.firstDay) }
            }
    }

    /// Home on the example's day; the bare page until the day is built (`onAppear`, before the first frame at the latest).
    @ViewBuilder
    private var content: some View {
        if let shown {
            page(shown)
        } else {
            Color.clear
        }
    }

    /// The page reads its day once it is up, and again for each day switched to (`task(id:)` runs the latest `shown`).
    private func page(_ shown: ExampleSession) -> some View {
        let chrome = HomeExampleChrome(
            day: shown.home.day, time: shown.home.now, origin: origin, switchDay: switchDay, close: onClose
        )
        return HomePage(
            model: shown.scene, homeFrame: { date in frame(at: date, of: shown) }, homeLayout: { date in layout(at: date, of: shown) },
            refreshInterval: SceneScreenModel.reloadInterval, notesExpanded: notesExpanded, bodyAgeRevealed: bodyAgeRevealed,
            mentionsWhoop: false, noted: nil, actions: actions, example: chrome
        )
        .modifier(HomePictureCover(hidesPicture: detail != nil))
        .task(id: shown.home.day) {
            await shown.scene.load()
            await shown.readouts.load()
        }
    }

    // MARK: - The frame

    /// What the example's Home draws: at the example's moment whatever the schedule says (`scheduled` is not read), always
    /// open, never in a session, and it never offers itself.
    private func frame(at scheduled: Date, of shown: ExampleSession) -> HomeFrame {
        HomeFrame.make(
            scene: shown.scene, readouts: shown.readouts, chrome: shown.scene.chrome, access: .open, panel: nil, calendar: calendar,
            at: shown.home.now, offersExample: false
        )
    }

    /// A detail page of the example: at the example's moment, its stamp saying "Example".
    private func detailSheet(_ route: HomeDetailRoute, of shown: ExampleSession) -> some View {
        let instant: Date = shown.home.now
        return HomeDetailSheet(
            page: route.page, scene: shown.scene, readouts: shown.readouts, bodyAgeRevealed: $bodyAgeRevealed, now: { instant },
            fixedTime: instant
        ) {
            detail = nil
        }
        .environment(\.marksExample, true)
    }

    private func layout(at scheduled: Date, of shown: ExampleSession) -> HomeLayout.Layout {
        HomeFrame.layout(readouts: shown.readouts, access: .open, panel: nil)
    }

    // MARK: - Actions

    /// Only what reads: the Notes toggle, body age's "Tap to show" and the entries' detail pages. The rest are not on the page
    /// (the example's header and footer replace Settings, Start focus and "How do you feel?") and do nothing.
    private var actions: HomeActions {
        HomeActions(
            openSettings: {}, openSetup: {}, openTrialPaywall: {}, startFocus: {}, endFocus: {}, checkIn: {},
            revealBodyAge: { bodyAgeRevealed = true },
            toggleNotes: {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    notesExpanded.toggle()
                }
            },
            openDetail: { page in detail = HomeDetailRoute(page: page) },
            rateSegment: { _, _, _ in },
            seeExample: {}
        )
    }

    private func switchDay() {
        guard let current = shown else { return }
        notesExpanded = false
        bodyAgeRevealed = false
        shown = ExampleSession(day: current.home.day.other)
    }
}

/// One day of the example and Home's two models over it.
@MainActor
private struct ExampleSession {
    let home: ExampleHome
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel

    /// `day` at its moment today, on the device's civil calendar (as the composition root's), in the app's language.
    init(day: ExampleHome.Day) {
        let calendar: Calendar = CivilCalendar.gregorian(from: .current)
        let instant: Date = ExampleHome.instant(for: day, on: Date(), calendar: calendar)
        let home = ExampleHome(
            day: day, at: instant, calendar: calendar, language: AppLanguage.current, defaults: ExampleHome.appDefaults()
        )
        self.home = home
        scene = home.sceneModel()
        readouts = home.readoutsModel(calendar: calendar)
    }
}

// MARK: - Header and footer

/// What Home draws in place of its own header and footer when it shows the example (`HomePage.example`), and the moment its
/// picture stands at (`time`, `HomePicture.fixedTime`).
struct HomeExampleChrome {
    let day: ExampleHome.Day
    let time: Date
    let origin: ExampleEntry.Origin
    let switchDay: () -> Void
    let close: () -> Void
}

/// The example's header: "Example" in the margin, where Settings sits on Home, right-aligned to end where the verdict card's
/// "Today" ends (54 pt), then the date at the text column, as on Home (`HomeHeader`): the example's own day (`time`), which is
/// today. Home's upright type (`homeLabel`, the "Today" label's style, and `homeDate`), no small caps (D-UI-14). At the
/// accessibility sizes the mark goes above the date in the text column, as "Today" does in `TodayLine`. Identifier
/// `example.marker`.
struct ExampleHomeHeader: View {
    let time: Date

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Where the mark ends, short of the margin rule (as `TodayLine`'s label).
    private static var markEnd: CGFloat { NotebookMetrics.marginRuleX - 5 }

    var body: some View {
        let stacks: Bool = dynamicTypeSize.isAccessibilitySize
        let layout: AnyLayout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 0))
        layout {
            // One word, never narrowed beside the date (the date wraps instead).
            Text("scene.example.marker")
                .notebookText(.homeLabel)
                .fixedSize()
                .frame(minWidth: stacks ? nil : Self.markEnd, alignment: stacks ? .leading : .trailing)
                .padding(.leading, stacks ? NotebookMetrics.textLeading : 0)
                .accessibilityIdentifier(AccessibilityID.Example.marker)
            Text(time, format: .dateTime.weekday(.wide).month(.wide).day())
                .notebookText(.homeDate)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, stacks ? NotebookMetrics.textLeading : NotebookMetrics.textLeading - Self.markEnd)
        }
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
    }
}

/// The example's footer, on Home's actions strip (`HomeActionStrip`, identifier `example.actions`): the way out as the pen-outlined
/// primary, where Start focus sits on Home ("Back to my data" from Home, "Close example" from onboarding; `example.close`), and
/// the day switch as the secondary, where "How do you feel?" sits ("Steep, rainy day" with the rain mark, then "Calm day" with
/// the clear one; `example.dayToggle`).
struct ExampleHomeFooter: View {
    let chrome: HomeExampleChrome

    var body: some View {
        HomeActionStrip(identifier: AccessibilityID.Example.actions) {
            Button(action: chrome.close) {
                Label {
                    Text(closeKey)
                } icon: {
                    MarkImage(.back)
                }
            }
            .buttonStyle(NotebookPrimaryButtonStyle())
            .accessibilityIdentifier(AccessibilityID.Example.close)
            Button(action: chrome.switchDay) {
                Label {
                    Text(dayKey)
                } icon: {
                    MarkImage(dayMark)
                }
            }
            .buttonStyle(.notebookSecondary)
            .accessibilityHint(Text("scene.example.day.hint"))
            .accessibilityIdentifier(AccessibilityID.Example.dayToggle)
        }
    }

    private var closeKey: LocalizedStringKey {
        switch chrome.origin {
        case .home: "scene.example.close.home"
        case .onboarding: "scene.example.close.onboarding"
        }
    }

    /// The day the switch goes to.
    private var dayKey: LocalizedStringKey {
        switch chrome.day.other {
        case .steepRain: "scene.example.day.steepRain"
        case .calm: "scene.example.day.calm"
        }
    }

    private var dayMark: NotebookMark {
        switch chrome.day.other {
        case .steepRain: .weatherRain
        case .calm: .weatherClear
        }
    }
}

// MARK: - The detail sheets' mark

private struct MarksExampleKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The sheet shows the example's sample data: its header's stamp says "Example" (`DetailSheetFrame`) instead of the page's
    /// own (a recorded time, "Since …"). Set on the example's detail sheets (`ExampleHomeScreen`); false everywhere else.
    var marksExample: Bool {
        get { self[MarksExampleKey.self] }
        set { self[MarksExampleKey.self] = newValue }
    }
}
