import AppPresentation
import SwiftUI

/// The scene Home on a sample day (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.1, 3.2, 3.9 and, where they
/// differ, 3.10 f and 3.12): the first screen of a fresh install, Home until the person's own first picture, and "How it works" in
/// Settings. It is Home's own page (`HomeScenePage`) in the sample's clothes (`SceneSampleChrome`), so what is learned here is found
/// again on the real one, in the same places.
///
/// - **What stands on it** in each place and mode is decided in one pure function (`SampleHomePlan`), and what it says about the person's
///   own day in another (`SampleStatus`); this view gives them words and connects the buttons.
/// - **Two worlds, never mixed.** The picture, its answers and its readings come from the sample's own models (`SampleDays`), which hold no
///   store, no Health and no App Group and refuse every write (`ExampleHome`). The person's own come in as `status` and `homeLayout`
///   alone, and the buttons that are really theirs act on theirs, through `actions`.
/// - **The page itself never changes identity between days:** that is what lets one picture dissolve into the next in place. Until the
///   first day is built only the notebook's paper is there; a first run never sees it (`AppRootView` awaits `SampleDays.loadFirst()`).
/// - Its sheets are the caller's, over the whole of its page (`SampleSheets`): only the sample on Home opens any.
struct SampleHomeScreen: View {

    /// What the page's buttons do; each place fills in those it shows.
    struct Actions {
        var useMyData: () -> Void = {}
        /// After "Look around first" has put the day's readings in the card.
        var lookAround: () -> Void = {}
        var openNeeds: () -> Void = {}
        /// A touch on a status sentence that asks for something (`SampleStatus.destination`).
        var openDestination: (SampleStatus.Destination) -> Void = { _ in }
        var openSettings: () -> Void = {}
        var openDetail: (HomeLayout.Entry) -> Void = { _ in }
        var openDetails: () -> Void = {}
        /// Home's own two, while the person's own day is on its way.
        var startFocus: () -> Void = {}
        var checkIn: () -> Void = {}
        var close: () -> Void = {}
    }

    let place: SampleHomePlan.Place
    let days: SampleDays
    /// Where the person's own day is; nil until Health is asked for.
    var status: SampleStatus? = nil
    /// The person's own Home's buttons at this moment; only shown while their own day is on its way.
    var homeLayout: HomeLayout.Layout? = nil
    let actions: Actions

    @Environment(\.calendar) private var calendar
    @Environment(\.notebookMotion) private var motion

    var body: some View {
        ZStack {
            Color.clear
                .accessibilityHidden(true)
                .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
            if let shown = days.shown {
                page(of: shown)
                    .transition(.opacity)
            }
        }
        // Only where nobody could know in time that a sample would be needed (a launch while the person's own day is on its way).
        .animation(motion.movement(NotebookMotion.Sample.pageChange.animation), value: days.shown == nil)
        .environment(\.sceneFigurePicture, days.figurePicture)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Sample.screen)
        .task { await days.load() }
    }

    private func page(of shown: SampleDays.Shown) -> some View {
        let session: ExampleSession = shown.session
        let plan: SampleHomePlan = SampleHomePlan.make(place: place, choice: days.choice, status: status)
        return HomeScenePage(
            model: session.scene, homeFrame: { _ in session.frame(calendar: calendar) }, homeLayout: { _ in homeLayout ?? session.layout },
            mentionsWhoop: false, noted: nil, actions: homeActions, fixedTime: session.home.now, sample: chrome(of: shown.day, plan)
        )
    }

    // MARK: - The plan's words and buttons

    private func chrome(of day: SampleDay, _ plan: SampleHomePlan) -> SceneSampleChrome {
        SceneSampleChrome(
            day: day.rawValue, stamp: SampleMark.sampleDay.key, headline: headline(plan.headline), line: line(under: plan.headline),
            progress: status?.progress, link: link(under: plan.headline), row: row(plan), buttons: buttons(plan.buttons),
            showsDetails: plan.showsDetails, showsSettings: plan.showsSettings
        )
    }

    /// Nil: the day's own sentence, which the page draws by itself.
    private func headline(_ headline: SampleHomePlan.Headline) -> SceneSampleChrome.Headline? {
        switch headline {
        case .opening:
            return SceneSampleChrome.Headline(text: String(localized: "scene.sample.opening"))
        case .meaning(let day):
            return SceneSampleChrome.Headline(text: Self.words(day.meaningKey))
        case .sentence:
            return nil
        case .status(let status):
            return SceneSampleChrome.Headline(
                text: Self.words(status.key), identifier: AccessibilityID.Sample.status, open: opening(status.destination)
            )
        }
    }

    /// What a touch on the status sentence does; nil: it is only words.
    private func opening(_ destination: SampleStatus.Destination?) -> (() -> Void)? {
        guard let destination else { return nil }
        return { actions.openDestination(destination) }
    }

    private func line(under headline: SampleHomePlan.Headline) -> LocalizedStringKey? {
        switch headline {
        case .opening: LocalizedStringKey("scene.sample.opening.line")
        case .meaning(let day): LocalizedStringKey(day.personKey)
        case .sentence, .status: nil
        }
    }

    private func link(under headline: SampleHomePlan.Headline) -> SceneSampleChrome.Link? {
        guard case .status(let status) = headline, status.offersNeeds else { return nil }
        return SceneSampleChrome.Link(
            title: LocalizedStringKey("detail.firstRun.needs"), identifier: AccessibilityID.Sample.needs, open: actions.openNeeds
        )
    }

    private func row(_ plan: SampleHomePlan) -> SceneSampleChrome.Row {
        guard case .choices(let marked, let prompt) = plan.row else { return .readings }
        let choices: [SceneSampleChrome.Choice] = SampleDay.allCases.map { day in
            SceneSampleChrome.Choice(
                id: day.rawValue, title: LocalizedStringKey(day.titleKey), identifier: AccessibilityID.Sample.choice(day.rawValue)
            )
        }
        let isWaiting: Bool = plan.isWaiting
        return .choices(
            SceneSampleChrome.Choices(days: choices, chosen: marked?.rawValue, prompt: LocalizedStringKey(prompt.key)) { id in
                guard let day = SampleDay(rawValue: id) else { return }
                days.take(day, whileWaiting: isWaiting)
            }
        )
    }

    private func buttons(_ buttons: SampleHomePlan.Buttons) -> SceneSampleChrome.Buttons {
        switch buttons {
        case .home:
            return .home
        case .start(let quiet):
            let start = SceneSampleChrome.FootButton(
                title: LocalizedStringKey("onboarding.start.useMyData"), identifier: AccessibilityID.Sample.useMyData,
                action: actions.useMyData
            )
            return .own(start, quietButton(quiet))
        case .close:
            let close = SceneSampleChrome.FootButton(
                title: LocalizedStringKey("common.close"), identifier: AccessibilityID.Sample.close, action: actions.close
            )
            return .own(close, nil)
        }
    }

    private func quietButton(_ quiet: SampleHomePlan.Quiet) -> SceneSampleChrome.FootButton {
        switch quiet {
        case .lookAround:
            return SceneSampleChrome.FootButton(
                title: LocalizedStringKey("onboarding.start.lookAround"), identifier: AccessibilityID.Sample.lookAround,
                action: {
                    days.lookAround()
                    actions.lookAround()
                }
            )
        case .tryAnotherDay:
            return SceneSampleChrome.FootButton(
                title: LocalizedStringKey("onboarding.start.anotherDay"), identifier: AccessibilityID.Sample.changeDay,
                action: { days.tryAnotherDay() }
            )
        }
    }

    /// What the page itself calls: the header's buttons, a reading's second touch, and Home's own buttons.
    private var homeActions: HomeActions {
        HomeActions(
            openSettings: actions.openSettings, openSetup: {}, openTrialPaywall: {}, startFocus: actions.startFocus, endFocus: {},
            checkIn: actions.checkIn, toggleNotes: {}, openDetail: actions.openDetail, rateSegment: { _, _, _ in }, seeExample: {},
            openNotebook: actions.openDetails
        )
    }

    /// A key's words in the app's language: the page breaks its headline at a clause, so it needs them as they read.
    private static func words(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }
}

/// "How it works", from Settings (the plan's 3.9): the first screen once more, with "Close" alone. Its days are its own: what is tried
/// here changes nothing on Home.
struct HowItWorksScreen: View {
    let onClose: () -> Void

    @State private var days = SampleDays()

    var body: some View {
        SampleHomeScreen(place: .settings, days: days, actions: SampleHomeScreen.Actions(close: onClose))
            .accessibilityAction(.escape, onClose)
    }
}

/// The sheets the sample on Home opens: Details, and a reading's page. They are Home's own two over the sample's models, at the sample's
/// one moment, and every stamp in them reads "Sample day" (`SampleMark`).
struct SampleSheets: ViewModifier {
    /// The day that is drawn; it cannot change while a sheet covers it.
    let session: ExampleSession?
    @Binding var detail: HomeDetailRoute?
    @Binding var showsDetails: Bool
    let onDismiss: () -> Void

    @Environment(\.calendar) private var calendar

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showsDetails, onDismiss: onDismiss) {
                if let session {
                    let instant: Date = session.home.now
                    NotebookHubSheet(
                        scene: session.scene, readouts: session.readouts, now: { instant },
                        homeFrame: { _ in session.frame(calendar: calendar) }, fixedTime: instant
                    ) {
                        showsDetails = false
                    }
                    .marksSample(.sampleDay)
                }
            }
            .sheet(item: $detail, onDismiss: onDismiss) { route in
                if let session {
                    let instant: Date = session.home.now
                    HomeDetailSheet(
                        page: route.page, scene: session.scene, readouts: session.readouts, now: { instant }, fixedTime: instant
                    ) {
                        detail = nil
                    }
                    .marksSample(.sampleDay)
                }
            }
    }
}
