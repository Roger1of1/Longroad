import XCTest

/// The sample day (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.1, 3.2 and 3.9, with 3.10 f and 3.12; one
/// day without choices since D-UI-29, `docs/plans/2026-12-25-coast-and-pages.md`, 8.2): the first screen of a fresh install, Home until the
/// person's own first picture, and "How it works" in Settings. In the clothes of the build new people get (`LaunchScenario.sampleHome()`:
/// no WHOOP, no purchase, the scene Home).
///
/// "Look around first" asks the system for nothing, now and at every later launch: a test cannot see a sheet that did not come, so it
/// reads how often the app asked (`-DVRequestMark YES`, `AccessibilityID.Root.requests`). Every launch of a UI test begins with a store of
/// its own, so a later launch is a scenario of its own too (`homeLookingAround`).
final class SampleDayTests: XCTestCase {

    // MARK: - The first screen

    /// One painted day, one line that says what can be touched and two ways on. A touch on the road, the sky or the person opens that
    /// reading's page, stamped as the sample, and closing it leads back here; the line has gone with the first touch. Nothing to choose,
    /// and nothing to press that would lead away: no Settings, no Details, no grabber, no tour.
    @MainActor
    func testAFreshInstallOpensOnASampleDay() {
        continueAfterFailure = false
        let app = Self.open(.fresh, arguments: LaunchScenario.touchHintArguments + LaunchScenario.sceneMarksArguments)
        XCTAssertTrue(AppLaunch.element(AccessibilityID.Scene.canvas, in: app).waitForExistence(timeout: AppLaunch.timeout), "the picture")
        XCTAssertTrue(Self.element(AccessibilityID.Sample.stamp, in: app).exists, "the stamp that says whose day it is")
        XCTAssertTrue(Self.element(AccessibilityID.Sample.line, in: app).exists, "what Longroad is, in two lines")
        let line = Self.element(AccessibilityID.Scene.touchCaption, in: app)
        XCTAssertTrue(line.waitForExistence(timeout: AppLaunch.timeout), "what can be touched")
        for identifier in [
            AccessibilityID.Scene.settingsButton, AccessibilityID.Scene.notebookButton, AccessibilityID.Scene.handleMark,
            AccessibilityID.Sample.choice("rested"), AccessibilityID.Onboarding.step("tour"), AccessibilityID.Sample.status,
        ] {
            XCTAssertFalse(Self.element(identifier, in: app).exists, "no \(identifier) on the first screen")
        }

        Self.expectPages(in: app)
        XCTAssertFalse(line.exists, "the line has done its work")
        XCTAssertTrue(Self.element(AccessibilityID.Sample.lookAround, in: app).isHittable, "the first screen again")
        Self.expectRequests("health 0, notifications 0", in: app)
    }

    /// "Look around first" ends the first run on the same picture, now with the day's own sentence, Details and one button. The
    /// system is asked for nothing: not then, not when the app comes back to the front, not at the next launch.
    @MainActor
    func testLookingAroundAsksTheSystemForNothing() {
        continueAfterFailure = false
        let app = Self.open(.fresh, arguments: LaunchScenario.sceneMarksArguments)
        Self.element(AccessibilityID.Sample.lookAround, in: app).tap()
        Self.expectLooking(in: app)
        XCTAssertFalse(Self.element(AccessibilityID.Onboarding.screen, in: app).exists, "the first run is over")

        Self.expectPages(in: app)
        Self.element(AccessibilityID.Scene.notebookButton, in: app).tap()
        let details = Self.element(AccessibilityID.Notebook.sheet, in: app)
        XCTAssertTrue(details.waitForExistence(timeout: AppLaunch.timeout), "Details over the sample")
        XCTAssertTrue(Self.element(AccessibilityID.Sample.detailsStamp, in: app).exists, "which says whose day it is")
        Self.element(AccessibilityID.Notebook.close, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: details))

        Self.leaveAndReturn(to: app)
        Self.expectLooking(in: app)
        Self.expectRequests("health 0, notifications 0", in: app)
        app.terminate()

        let next = Self.open(.homeLookingAround)
        Self.expectLooking(in: next)
        Self.leaveAndReturn(to: next)
        Self.expectRequests("health 0, notifications 0", in: next)
    }

    /// "Use my data" on the first screen: one page, the way back to the sample, then the system is asked for Health once, and Home shows
    /// the sample with a sentence on where the person's own day is. The quick note is their own; it shows no reading.
    @MainActor
    func testUsingMyDataAsksForHealthOnce() {
        continueAfterFailure = false
        let app = Self.open(.fresh)
        Self.element(AccessibilityID.Sample.useMyData, in: app).tap()
        Self.expectHealthPage(in: app)
        Self.expectRequests("health 0, notifications 0", in: app)
        Self.element(AccessibilityID.Onboarding.backButton, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: Self.element(AccessibilityID.Onboarding.healthContinue, in: app)))
        XCTAssertTrue(Self.element(AccessibilityID.Sample.lookAround, in: app).isHittable, "the first screen again")

        Self.element(AccessibilityID.Sample.useMyData, in: app).tap()
        Self.expectHealthPage(in: app)
        Self.element(AccessibilityID.Onboarding.healthContinue, in: app).tap()
        Self.expectWaiting(in: app)
        Self.expectRequests("health 1, notifications 0", in: app)
    }

    /// The same page from the sample on Home, for someone who looked around first: back changes nothing, "Continue" asks once.
    @MainActor
    func testUsingMyDataAfterLookingAround() {
        continueAfterFailure = false
        let app = Self.open(.homeLookingAround)
        Self.expectLooking(in: app)
        Self.element(AccessibilityID.Sample.useMyData, in: app).tap()
        Self.expectHealthPage(in: app)
        Self.element(AccessibilityID.Onboarding.backButton, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: Self.element(AccessibilityID.Onboarding.healthContinue, in: app)))
        Self.expectLooking(in: app)
        Self.expectRequests("health 0, notifications 0", in: app)

        Self.element(AccessibilityID.Sample.useMyData, in: app).tap()
        Self.expectHealthPage(in: app)
        Self.element(AccessibilityID.Onboarding.healthContinue, in: app).tap()
        Self.expectWaiting(in: app)
        Self.expectRequests("health 1, notifications 0", in: app)
    }

    /// Apple's sheet swiped away: nobody has answered, so nothing is on its way, and Home stands as after "Look around first". The app does not
    /// put the sheet up again by itself, not even on a return to it; the button does, and that time the answer counts.
    @MainActor
    func testASheetWithoutAnAnswerComesBackByTheButton() {
        continueAfterFailure = false
        let app = Self.open(.fresh, arguments: LaunchScenario.dismissedSheetArguments)
        Self.element(AccessibilityID.Sample.useMyData, in: app).tap()
        Self.expectHealthPage(in: app)
        Self.element(AccessibilityID.Onboarding.healthContinue, in: app).tap()
        Self.expectLooking(in: app)
        XCTAssertFalse(Self.element(AccessibilityID.Onboarding.screen, in: app).exists, "the first run is over")
        Self.leaveAndReturn(to: app)
        Self.expectLooking(in: app)
        Self.expectRequests("health 1, notifications 0", in: app)

        Self.element(AccessibilityID.Sample.useMyData, in: app).tap()
        Self.expectHealthPage(in: app)
        Self.element(AccessibilityID.Onboarding.healthContinue, in: app).tap()
        Self.expectWaiting(in: app)
        Self.expectRequests("health 2, notifications 0", in: app)
    }

    /// Settings, You, while looking around: nothing has been read, so there is nothing to read again; the sample's own button stands there,
    /// with the same page behind it. Once Health is asked for, the page reads as ever. The way there is the sample's Details, whose Settings
    /// are the person's own (D-UI-30, 26 December 2026).
    @MainActor
    func testTheYouPageOffersMyDataWhileLookingAround() {
        continueAfterFailure = false
        let app = Self.open(.homeLookingAround)
        Self.openDetails(in: app)
        Self.element(AccessibilityID.Notebook.settings, in: app).tap()
        XCTAssertTrue(Self.element(AccessibilityID.Settings.screen, in: app).waitForExistence(timeout: AppLaunch.timeout), "Settings over Details")
        AppLaunch.reveal(AccessibilityID.Settings.profilePage, in: app).tap()
        let useMyData = Self.element(AccessibilityID.Settings.useMyData, in: app)
        XCTAssertTrue(useMyData.waitForExistence(timeout: AppLaunch.timeout), "the way to one's own data")
        useMyData.tap()
        Self.expectHealthPage(in: app)
        Self.element(AccessibilityID.Onboarding.healthContinue, in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: useMyData), "asked for, and answered")
        XCTAssertTrue(Self.element(AccessibilityID.Settings.profileFacts, in: app).exists, "still on the page")
        Self.expectRequests("health 1, notifications 0", in: app)
    }

    // MARK: - While the person's own day is on its way

    /// Every outlook of the first day (`-DVFirstPicture`) keeps the sample on Home under a sentence of its own; only "No nights found yet"
    /// offers "What do I need?", which leads to Apple Health in Settings. In this scenario the history is still being read, half way
    /// (`ExampleDay.Script.firstRun`), so a night on record does not change the sentence; what each says is `SampleStatusTests`'.
    @MainActor
    func testTheSampleSaysWhereMyOwnDayIs() {
        continueAfterFailure = false
        var sentences: [String: String] = [:]
        for outlook in ["checking", "own", "stale", "incomplete", "none"] {
            let app = Self.open(.homeFirstRun, arguments: ["-DVFirstPicture", outlook])
            Self.expectWaiting(in: app)
            sentences[outlook] = Self.element(AccessibilityID.Sample.status, in: app).label
            let needs = Self.element(AccessibilityID.Sample.needs, in: app)
            XCTAssertEqual(needs.exists, outlook == "none", "\(outlook): \"What do I need?\"")
            if outlook == "none" {
                needs.tap()
                let check = Self.element(AccessibilityID.Sample.checkHealth, in: app)
                XCTAssertTrue(check.waitForExistence(timeout: AppLaunch.timeout) && check.isHittable, "its one button")
                check.tap()
                XCTAssertTrue(
                    Self.element(AccessibilityID.Settings.healthScreen, in: app).waitForExistence(timeout: AppLaunch.timeout),
                    "Apple Health in Settings"
                )
            }
            app.terminate()
        }
        XCTAssertEqual(sentences["checking"], sentences["own"], "their own day is being drawn: \(sentences)")
        XCTAssertEqual(sentences["stale"], sentences["incomplete"], "last night is missing: \(sentences)")
        XCTAssertEqual(Set(sentences.values).count, 3, "\(sentences)")
    }

    /// While waiting the picture opens the sample's pages, and what can be done is the person's own: the quick note, and a focus session, which
    /// starts from the sample's Details and runs on the person's own page.
    @MainActor
    func testWhileWaitingThePagesAreTheSamplesAndTheRestOnesOwn() {
        continueAfterFailure = false
        let app = Self.open(.homeFirstRun, arguments: ["-DVFirstPicture", "stale"] + LaunchScenario.sceneMarksArguments)
        Self.expectWaiting(in: app)
        Self.expectPages(in: app)
        XCTAssertTrue(Self.element(AccessibilityID.Sample.status, in: app).exists, "the sentence stays the person's own")

        Self.element(AccessibilityID.Scene.checkInLink, in: app).tap()
        let note = Self.element(AccessibilityID.CheckIn.quickNote, in: app)
        XCTAssertTrue(note.waitForExistence(timeout: AppLaunch.timeout), "How do you feel?")
        Self.element(AccessibilityID.CheckIn.feel + ".4", in: app).tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: note), "one touch keeps it")

        Self.openDetails(in: app)
        AppLaunch.reveal(AccessibilityID.Notebook.focusTimer, in: app).tap()
        XCTAssertTrue(Self.element(AccessibilityID.Focus.endButton, in: app).waitForExistence(timeout: AppLaunch.timeout), "the session runs")
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: Self.element(AccessibilityID.Sample.screen, in: app)), "on the person's own page")
    }

    // MARK: - From Settings, and never over a picture of one's own

    /// "How it works" is the first row of Settings: three days to try, Rested first, each with a sentence and a line of its own, and "Close"
    /// alone. A touch on the person takes the next day; no page opens. Behind it Home keeps the person's own picture.
    @MainActor
    func testHowItWorksOpensFromSettings() {
        continueAfterFailure = false
        var settings: LaunchScenario = LaunchScenario(.homeCalibrated, screen: "settings").sampleHome()
        settings.extraArguments += LaunchScenario.sceneMarksArguments + LaunchScenario.touchHintArguments
        let app = AppLaunch.launch(settings)
        let row = Self.element(AccessibilityID.Settings.howItWorks, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: AppLaunch.timeout) && row.isHittable, "the row")
        XCTAssertFalse(Self.element(AccessibilityID.Sample.screen, in: app).exists, "someone with a picture sees no sample")
        row.tap()
        let close = Self.element(AccessibilityID.Sample.close, in: app)
        XCTAssertTrue(close.waitForExistence(timeout: AppLaunch.timeout), "the way out")
        Self.expectMarked("rested", in: app)
        for identifier in [AccessibilityID.Sample.useMyData, AccessibilityID.Sample.lookAround, AccessibilityID.Sample.status] {
            XCTAssertFalse(Self.element(identifier, in: app).exists, "no \(identifier) here")
        }
        let page = Self.element(AccessibilityID.Sample.screen, in: app)
        var lines: Set<String> = [Self.element(AccessibilityID.Sample.line, in: page).label]
        for day in ["wornOut", "usual", "rested"] {
            Self.element(AccessibilityID.Sample.choice(day), in: app).tap()
            Self.expectMarked(day, in: app)
            lines.insert(Self.element(AccessibilityID.Sample.line, in: page).label)
        }
        XCTAssertEqual(lines.count, 4, "the opening line, then one for each day: \(lines)")

        Self.middle(of: Self.element(AccessibilityID.Scene.figure, in: page), in: app).tap()
        Self.expectMarked("usual", in: app)
        XCTAssertFalse(Self.element(AccessibilityID.Detail.sheet, in: app).exists, "no page opens here")
        close.tap()
        XCTAssertTrue(AppLaunch.waitForDisappearance(of: Self.element(AccessibilityID.Sample.screen, in: app)))
        XCTAssertTrue(Self.element(AccessibilityID.Settings.screen, in: app).exists, "back in Settings")
    }

    // MARK: - The smallest phone

    /// On the smallest phone (375 x 667), in both languages: everything there is to touch is on the screen, the line that says what can be
    /// touched stands over the foot card, or over the grabber where there is none, and no word meets the figure, with the longest sentence
    /// over a person's own day too.
    @MainActor
    func testTheSampleFitsTheSmallestPhone() {
        let start: [String] = [AccessibilityID.Sample.useMyData, AccessibilityID.Sample.lookAround]
        let looking: [String] = [AccessibilityID.Sample.useMyData, AccessibilityID.Scene.notebookButton]
        let waiting: [String] = [AccessibilityID.Scene.checkInLink, AccessibilityID.Scene.notebookButton]
        for language in ["en", "zh-Hans"] {
            expectFit(.fresh, [], start, language)
            expectFit(.homeLookingAround, [], looking, language)
            expectFit(.homeFirstRun, ["-DVFirstPicture", "stale"], waiting, language)
            expectFit(.homeFirstRun, ["-DVFirstPicture", "none"], waiting + [AccessibilityID.Sample.needs], language)
        }
    }

    /// The same for "How it works" on each of its three days, whose row stands over "Close".
    @MainActor
    func testHowItWorksFitsTheSmallestPhone() {
        let days: [String] = ["rested", "usual", "wornOut"]
        for language in ["en", "zh-Hans"] {
            var scenario: LaunchScenario = LaunchScenario(.homeCalibrated, language: language, screen: "howItWorks").sampleHome()
            scenario.extraArguments += LaunchScenario.smallestPhoneLayout + LaunchScenario.sceneMarksArguments
            let app = AppLaunch.launch(scenario)
            let close = Self.element(AccessibilityID.Sample.close, in: app)
            XCTAssertTrue(close.waitForExistence(timeout: AppLaunch.timeout) && close.isHittable, "\(language): the way out")
            // Home, with a picture of its own, lies under it: only what is on this page counts.
            let page = Self.element(AccessibilityID.Sample.screen, in: app)
            for day in days {
                let name: String = language + " " + day
                let choice = Self.element(AccessibilityID.Sample.choice(day), in: app)
                XCTAssertTrue(choice.isHittable, name)
                choice.tap()
                Self.expectMarked(day, in: app)
                AppLaunch.expectWords(
                    [AccessibilityID.Scene.chromeLine, AccessibilityID.Sample.line], offTheFigure: AppLaunch.figureZones(in: page, name), name,
                    in: page
                )
            }
            app.terminate()
        }
    }

    @MainActor
    private func expectFit(_ scenario: LaunchScenario.Scenario, _ arguments: [String], _ controls: [String], _ language: String) {
        let name: String = ([scenario.rawValue, language] + arguments).joined(separator: " ")
        let layout: [String] = LaunchScenario.smallestPhoneLayout + LaunchScenario.sceneMarksArguments + LaunchScenario.touchHintArguments
        let app = Self.open(scenario, language: language, arguments: arguments + layout)
        for identifier in controls {
            let control = Self.element(identifier, in: app)
            XCTAssertTrue(control.waitForExistence(timeout: AppLaunch.timeout) && control.isHittable, "\(name): \(identifier)")
        }
        let line = Self.element(AccessibilityID.Scene.touchCaption, in: app)
        XCTAssertTrue(line.waitForExistence(timeout: AppLaunch.timeout), "\(name): what can be touched")
        let card = Self.element(AccessibilityID.Scene.bottomLinks, in: app)
        let under: XCUIElement = card.exists ? card : Self.element(AccessibilityID.Scene.handleMark, in: app)
        XCTAssertLessThanOrEqual(line.frame.maxY, under.frame.minY + 1, "\(name): over the foot card, or over the grabber")
        AppLaunch.expectWords(
            [
                AccessibilityID.Scene.chromeLine, AccessibilityID.Sample.line, AccessibilityID.Sample.needs, AccessibilityID.Scene.touchCaption,
            ],
            offTheFigure: AppLaunch.figureZones(in: app, name), name, in: app
        )
        app.terminate()
    }

    // MARK: - Reaching and checking

    @MainActor
    private static func element(_ identifier: String, in page: XCUIElement) -> XCUIElement {
        AppLaunch.element(identifier, in: page)
    }

    /// The sample, open, with the count of what the system was asked for.
    @MainActor
    private static func open(
        _ scenario: LaunchScenario.Scenario, language: String? = nil, arguments: [String] = [], line: UInt = #line
    ) -> XCUIApplication {
        var launch: LaunchScenario = LaunchScenario(scenario, language: language).sampleHome()
        launch.extraArguments += LaunchScenario.requestMarkArguments + arguments
        let app = AppLaunch.launch(launch)
        XCTAssertTrue(
            element(AccessibilityID.Sample.screen, in: app).waitForExistence(timeout: AppLaunch.timeout), "\(scenario): the sample day",
            line: line
        )
        return app
    }

    /// The middle of an element, on the screen: a tap there lands on what it marks.
    @MainActor
    private static func middle(of mark: XCUIElement, in app: XCUIApplication, line: UInt = #line) -> XCUICoordinate {
        XCTAssertTrue(mark.waitForExistence(timeout: AppLaunch.timeout), "marked", line: line)
        let place = CGVector(dx: mark.frame.midX, dy: mark.frame.midY)
        return app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(place)
    }

    /// Each part of the sample's picture opens its page, whose header says whose day it is; closing it leads back.
    @MainActor
    private static func expectPages(in app: XCUIApplication, line: UInt = #line) {
        let stamp: String = element(AccessibilityID.Sample.stamp, in: app).label
        let isStamped = NSPredicate(format: "label CONTAINS[c] %@", stamp)
        for (mark, page) in [
            (AccessibilityID.Scene.hill, "slope"), (AccessibilityID.Scene.skyPiece, "weather"), (AccessibilityID.Scene.figure, "figureAge"),
        ] {
            middle(of: element(mark, in: app), in: app, line: line).tap()
            let sheet = element(AccessibilityID.Detail.sheet, in: app)
            XCTAssertTrue(sheet.waitForExistence(timeout: AppLaunch.timeout), "\(mark) opens a page", line: line)
            XCTAssertTrue(element(AccessibilityID.Detail.page(page), in: app).waitForExistence(timeout: AppLaunch.timeout), page, line: line)
            XCTAssertTrue(sheet.staticTexts.matching(isStamped).firstMatch.exists, "\(page) says it is a sample", line: line)
            element(AccessibilityID.Detail.close, in: app).tap()
            XCTAssertTrue(AppLaunch.waitForDisappearance(of: sheet), "\(page) closes", line: line)
        }
    }

    /// Opens the sample's Details by Home's mark.
    @MainActor
    private static func openDetails(in app: XCUIApplication, line: UInt = #line) {
        element(AccessibilityID.Scene.notebookButton, in: app).tap()
        XCTAssertTrue(element(AccessibilityID.Notebook.sheet, in: app).waitForExistence(timeout: AppLaunch.timeout), "Details", line: line)
    }

    /// The three days to try are there and `day` alone is marked.
    @MainActor
    private static func expectMarked(_ day: String, in app: XCUIApplication, line: UInt = #line) {
        for one in ["rested", "usual", "wornOut"] {
            let choice = element(AccessibilityID.Sample.choice(one), in: app)
            XCTAssertTrue(choice.waitForExistence(timeout: AppLaunch.timeout), "the choice \(one)", line: line)
            let isMarked = NSPredicate(format: "isSelected == %@", NSNumber(value: one == day))
            let marked = XCTNSPredicateExpectation(predicate: isMarked, object: choice)
            XCTAssertEqual(XCTWaiter().wait(for: [marked], timeout: changeTimeout), .completed, "\(one), where \(day) is marked", line: line)
        }
    }

    /// The sample as Home after "Look around first": the day's own sentence, Details, and the way to one's own data, the one button of the
    /// foot card and as wide as it.
    @MainActor
    private static func expectLooking(in app: XCUIApplication, line: UInt = #line) {
        for identifier in [AccessibilityID.Scene.dayVerdict, AccessibilityID.Sample.useMyData, AccessibilityID.Scene.notebookButton] {
            XCTAssertTrue(element(identifier, in: app).waitForExistence(timeout: AppLaunch.timeout), identifier, line: line)
        }
        for identifier in [AccessibilityID.Sample.choice("rested"), AccessibilityID.Sample.lookAround, AccessibilityID.Scene.checkInLink] {
            XCTAssertFalse(element(identifier, in: app).exists, "no \(identifier): one day, and one button", line: line)
        }
        let button: CGRect = element(AccessibilityID.Sample.useMyData, in: app).frame
        XCTAssertGreaterThanOrEqual(button.width, app.frame.width * 0.8, "across the card: \(button)", line: line)
        XCTAssertFalse(element(AccessibilityID.Sample.status, in: app).exists, "nothing was asked, so nothing is on its way", line: line)
    }

    /// The sample while one's own day is on its way: the sentence, Details and the quick note; no card, and nothing to choose.
    @MainActor
    private static func expectWaiting(in app: XCUIApplication, line: UInt = #line) {
        let status = element(AccessibilityID.Sample.status, in: app)
        XCTAssertTrue(status.waitForExistence(timeout: AppLaunch.timeout), "where the person's own day is", line: line)
        XCTAssertFalse(status.label.isEmpty, "in words", line: line)
        for identifier in [AccessibilityID.Scene.checkInLink, AccessibilityID.Scene.notebookButton] {
            XCTAssertTrue(element(identifier, in: app).waitForExistence(timeout: AppLaunch.timeout), identifier, line: line)
        }
        for identifier in [
            AccessibilityID.Sample.choice("rested"), AccessibilityID.Sample.useMyData, AccessibilityID.Sample.lookAround,
            AccessibilityID.Onboarding.screen, AccessibilityID.Scene.bottomLinks,
        ] {
            XCTAssertFalse(element(identifier, in: app).exists, "no \(identifier) while waiting", line: line)
        }
    }

    /// The page before Apple's sheet: one button, a way back, no "Not now".
    @MainActor
    private static func expectHealthPage(in app: XCUIApplication, line: UInt = #line) {
        let goOn = element(AccessibilityID.Onboarding.healthContinue, in: app)
        XCTAssertTrue(goOn.waitForExistence(timeout: AppLaunch.timeout), "Continue", line: line)
        let isReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: goOn)
        XCTAssertEqual(XCTWaiter().wait(for: [isReady], timeout: changeTimeout), .completed, "the page is in place", line: line)
        XCTAssertTrue(element(AccessibilityID.Onboarding.backButton, in: app).exists, "the way back", line: line)
        for identifier in [AccessibilityID.Onboarding.notNowButton, AccessibilityID.Onboarding.healthAllowButton] {
            XCTAssertFalse(element(identifier, in: app).exists, "no \(identifier)", line: line)
        }
    }

    /// The app goes to the background and comes back, which does all a return to it does.
    @MainActor
    private static func leaveAndReturn(to app: XCUIApplication) {
        XCUIDevice.shared.press(.home)
        AppLaunch.settle()
        app.activate()
        AppLaunch.settle(2)
    }

    /// How often the system was asked, once the app has had the time to ask.
    @MainActor
    private static func expectRequests(_ count: String, in app: XCUIApplication, line: UInt = #line) {
        AppLaunch.settle(2)
        XCTAssertEqual(element(AccessibilityID.Root.requests, in: app).value as? String, count, "what the system was asked for", line: line)
    }

    /// How long a change on the page may take. It is there within a second; the rest is for a slow simulator.
    private static let changeTimeout: TimeInterval = 8
}
