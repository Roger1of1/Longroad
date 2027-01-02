import CoreGraphics
import Foundation
import UIKit
import XCTest

/// The simulator check of the drawn widget (the night of 18 November 2026; Roger, after TestFlight 1953.2: it did not move on his
/// phone): puts "Longroad — touch test (MVP)", the drawn widget over a made-up morning, and the drawn widget itself, "Hillside Walker"
/// (its tag here stays `prototype`, as its kind does), both small, on the simulator's Home Screen by driving SpringBoard as a person
/// would (long-press, Edit, Add Widget, search "Longroad", find the widget, Add Widget, Done), then reports where each landed. A fresh
/// simulator has had no night, so its Hillside Walker is out walking and waits for his first day. tools/widget-sim-check.sh runs
/// it on the Internal configuration (the `Longroad Widget Check` scheme: Internal alone registers the test, `LONGROAD_MOTION_TEST`) and
/// then films the Home Screen with `xcrun simctl io screenshot` to count how many different pictures each widget shows; `testTouchHim`
/// touches him afterwards, and `testFilmTheScenes` has the drawn widget show what a day seldom has. In that build the Home Screen gallery has one page
/// named "Hillside Walker" per size, the drawn widget's: the painted scene's widget keeps only its Lock Screen sizes there (`SceneWidget.families`).
///
/// While the last two run the script records the screen as a movie (tools/widget-sim-check/record.py). Every look at SpringBoard's tree holds the Home
/// Screen still for a moment, so where the movie counts they look away.
///
/// Skipped unless the script asks for it (`TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK=1`, which reaches the test as
/// `LONGROAD_WIDGET_SIM_CHECK`): the close-out's UI tests run in Debug, which has neither widget, and must leave the simulator's
/// Home Screen alone. SpringBoard's labels change between iOS versions, so every step is logged (`[widget-sim]` lines on stdout,
/// which the script reads from xcodebuild's log, and the attachment `widget_sim_log`) with a screenshot after it (attachments
/// `widget_sim_<nn>_<step>`, kept), every lookup tries the labels known for iOS 17 to 26, and a step that cannot be done fails
/// with the labels SpringBoard showed. Elements are found in one snapshot of SpringBoard's tree (`XCUIElement.snapshot()`) and
/// tapped at their centre, so a lookup is one query, not one per element. Each step waits for what the next one needs (an icon,
/// edit mode, a menu item, the widget's page, its words on the Home Screen), polling up to a limit, instead of sleeping a fixed
/// time (review B-40, 20 November 2026): a slow simulator gets the time it needs and a fast one does not wait.
final class WidgetSimCheckTests: XCTestCase {

    /// The widgets to place, in order: the gallery name (the widget's `TouchTestCopy.name` and WidgetCore's
    /// `WidgetCopy.displayName`, which the drawn widget shows, in English, the simulator's language; this target cannot import
    /// either) and the tag the script reports the rectangle under (tools/widget-sim-check.sh's `WIDGETS`).
    /// tools/widget-sim-check/tests/test_names.py fails on Linux when either list moves without this one.
    static let widgets: [(name: String, tag: String)] = [
        ("Longroad — touch test (MVP)", "touch-test"),
        ("Hillside Walker", "prototype"),
    ]
    /// How the touch test's picture begins for VoiceOver, which is how it is told from the other: `WidgetFacts`' line for `TouchTestDay`.
    /// WidgetFactsTests holds it to that.
    static let touchTestLabel = "Slept 5h 50m, so you look old"
    /// What the tester's line in a picture's label says while its timeline answers a touch, before the number of the touch in a row
    /// (`DrawnFilmDiagnostic`).
    static let answers = "answers touch "
    /// Where `testTouchHim` touches the touch test's picture, as shares of it: on him, and clear of him. SceneTouchPlaceTests holds the two
    /// to where he stands that morning.
    static let him = CGPoint(x: 0.36, y: 0.6)
    static let beside = CGPoint(x: 0.8, y: 0.6)
    static let springboardIdentifier = "com.apple.springboard"
    static let timeout: TimeInterval = 10
    /// How often a wait looks again.
    static let poll: TimeInterval = 0.25
    /// How long the first seconds after Add Widget are filmed, and the least time from one screenshot's start to the next
    /// (`filmFirstSeconds`): long enough to see him moving once the gallery has closed.
    static let firstSeconds: TimeInterval = 10
    static let firstInterval: TimeInterval = 0.25
    /// How long a picture stands before it is touched again: a touch while the system brings another one may go through to the app.
    static let rest: TimeInterval = 1.6
    /// What the app's launch argument names, and what the picture's label says of it ("picked: old.child"): the Internal build's pick of a clip
    /// (`DrawnFigureClipPreviewSetting`, `DrawnFilmDiagnostic`). `day`: the day as it is.
    static let pick = "-LongroadDrawnFigureClip"
    static let picked = "picked: "
    /// A medium widget is at least this wide, a small one never is.
    static let mediumWidth: CGFloat = 250

    /// One element of a SpringBoard snapshot.
    struct Seen {
        let type: XCUIElement.ElementType
        let frame: CGRect
        let label: String
    }

    private var step = 0
    private var transcript: [String] = []

    @MainActor
    func testPlaceTheDrawnFigureWidgets() throws {
        try skipUnlessAsked()
        continueAfterFailure = false
        defer { attachTranscript() }

        let app = XCUIApplication()
        let springboard: XCUIApplication = try homeScreen(after: app)
        let screen: CGRect = springboard.frame
        let image: UIImage = XCUIScreen.main.screenshot().image
        let pixelWidth: Int = Int(image.size.width * image.scale)
        let pixelHeight: Int = Int(image.size.height * image.scale)
        log("SCREEN \(Int(screen.width)) \(Int(screen.height)) \(image.scale) \(pixelWidth) \(pixelHeight)")

        for widget in Self.widgets {
            try enterEditMode(springboard)
            try openGallery(springboard)
            try addWidget(named: widget.name, tag: widget.tag, in: springboard)
        }
        leaveEditMode(springboard)
        // Placed when both pictures' labels (the tester's line in them has a ▶ or a ■) are in SpringBoard's tree.
        let drawn: Bool = waitUntil(Self.timeout * 2) { self.widgetWords(springboard) >= Self.widgets.count }
        if !drawn {
            log("fewer than \(Self.widgets.count) widgets' labels on the Home Screen after \(Int(Self.timeout * 2)) s")
        }
        snap("placed")
        reportRectangles(springboard)
        // A widget's first timeline is a short one (`DrawnFigureReceipt.Next.Pace`). What is filmed and weighed from here on is a whole day's.
        show("day", with: app)
        log("the app has asked for the widgets' next timelines")
    }

    /// The touches (26 December 2026, D-UI-31; docs/handoffs/living-widget.md), on the touch test the first test placed. On him: the app
    /// stays away and he answers, which the tester's line in the picture's label says ("answers touch 1") when the new timeline is there.
    /// Again: the second answer. Beside him: the app opens.
    ///
    /// Each is a line `TOUCHED <what> ok …` or `TOUCHED <what> FAILED …`, which the script counts; the test fails when one did not hold. The
    /// first moments after a touch on him are filmed (attachments `widget_sim_touch_<what>_<nn>_<ms>ms`): the three pencil strokes stand over
    /// his head before the new timeline is there, and only a picture tells that.
    ///
    /// Once he answers the second one nobody looks for `LONGROAD_WIDGET_QUIET` seconds (a line `QUIET`): in the movie he goes through with it, sits down,
    /// and his day takes over in the seat.
    ///
    /// Last, and for information, two taps at once, as an impatient finger has them: a line `TWICE ...` with what came of them.
    @MainActor
    func testTouchHim() throws {
        try skipUnlessAsked()
        continueAfterFailure = false
        defer { attachTranscript() }

        let app = XCUIApplication()
        let springboard: XCUIApplication = try homeScreen(after: app)
        guard waitUntil(Self.timeout * 3, { self.touchTest(springboard) != nil }), let placed = touchTest(springboard) else {
            throw stop("no picture on the Home Screen begins with \"\(Self.touchTestLabel)\"", springboard)
        }
        let picture: CGRect = placed.picture
        log("TOUCHTEST \(describe(picture)) \(placed.label)")
        snap("before-the-touches")

        func point(_ share: CGPoint) -> CGPoint {
            CGPoint(x: picture.minX + share.x * picture.width, y: picture.minY + share.y * picture.height)
        }
        var failed: [String] = []
        for (row, what) in [(1, "him"), (2, "again")] {
            Thread.sleep(forTimeInterval: Self.rest)
            if let milliseconds = answer(row, toTouchAt: point(Self.him), named: what, in: springboard) {
                log("TOUCHED \(what) ok: he answers after \(milliseconds) ms")
            } else if app.state == .runningForeground {
                log("TOUCHED \(what) FAILED: the app opened")
                failed.append(what)
                XCUIDevice.shared.press(.home)
                waitUntil { self.touchTest(springboard) != nil }
            } else {
                log("TOUCHED \(what) FAILED: no \"\(Self.answers)\(row)\" within \(Int(Self.timeout)) s")
                failed.append(what)
            }
        }
        if failed.isEmpty, let seconds = TimeInterval(asked("LONGROAD_WIDGET_QUIET")) { lookAway(for: seconds) { log("QUIET \($0) \($1)") } }
        if !opensTheApp(app, touching: point(Self.beside), named: "beside", from: springboard) { failed.append("beside") }
        if failed.isEmpty { log("TWICE \(whatTwoTaps(at: point(Self.him), bring: app, from: springboard))") }
        if !failed.isEmpty {
            throw stop("touches that did not do what they should: \(failed.joined(separator: ", "))", springboard)
        }
    }

    /// What a day seldom has, on demand and one after another (2 January 2027, D-UI-35): one leaves and another comes, each for each; whoever is in the
    /// largest font; the road with nobody on it, and letters of a clear colour. The script says what and for how long (`LONGROAD_WIDGET_SCENES`,
    /// "off.people:6 old.child:32 / old.middle:35", from tools/widget-sim-check/recording.py): first on the small widget the first test placed, after the
    /// stroke on a medium one, which is placed here and then reported with the others (`RECT medium`).
    ///
    /// The app is launched with each as its argument, once more each time, and the Home Screen is left alone. What is seen there is the movie's to say.
    /// Here a line says when it was (milliseconds since 1970) and whether the widget showed it: `SCENE <tag> <pick> <from> <until> ok`, or what it
    /// showed.
    @MainActor
    func testFilmTheScenes() throws {
        try skipUnlessAsked()
        continueAfterFailure = false
        defer { attachTranscript() }

        let app = XCUIApplication()
        let springboard = XCUIApplication(bundleIdentifier: Self.springboardIdentifier)
        var tag = "prototype"
        for scene in asked("LONGROAD_WIDGET_SCENES").split(separator: " ") {
            let words: [Substring] = scene.split(separator: ":")
            if let pick = words.first, words.count == 2, let seconds = TimeInterval(words[1]) {
                show(String(pick), with: app)
                // (The app shrinks away.)
                Thread.sleep(forTimeInterval: 0.8)
                lookAway(for: seconds) { from, until in
                    let labels: [String] = seen(springboard).map(\.label).filter { $0.contains(Self.picked) }
                    let isThere: Bool = labels.contains { $0.contains(Self.picked + pick) }
                    log("SCENE \(tag) \(pick) \(from) \(until) \(isThere ? "ok" : "NOT SHOWN: \(labels.first ?? "no pick")")")
                }
            } else if let last = Self.widgets.last {
                try enterEditMode(springboard)
                try openGallery(springboard)
                try addWidget(named: last.name, tag: "medium", in: springboard, isMedium: true)
                leaveEditMode(springboard)
                waitUntil { self.widgetWords(springboard) > Self.widgets.count }
                snap("placed-the-medium")
                reportRectangles(springboard)
                tag = "medium"
            }
        }
        show("day", with: app)
    }

    /// Has the widgets show `pick`, and the Home Screen.
    @MainActor
    private func show(_ pick: String, with app: XCUIApplication) {
        app.launchArguments = [Self.pick, pick]
        app.launch()
        XCUIDevice.shared.press(.home)
    }

    /// Leaves the Home Screen alone for so many seconds; `then` is told from when to when (milliseconds since 1970).
    @MainActor
    private func lookAway(for seconds: TimeInterval, _ then: @MainActor (Int, Int) -> Void) {
        let from = Date()
        Thread.sleep(forTimeInterval: seconds)
        then(Self.milliseconds(from), Self.milliseconds(Date()))
    }

    private static func milliseconds(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 1000).rounded()) }

    // MARK: - Steps

    /// What the script asks for under this name (`TEST_RUNNER_<name>` to xcodebuild).
    private func asked(_ name: String) -> String { ProcessInfo.processInfo.environment[name] ?? "" }

    private func skipUnlessAsked() throws {
        try XCTSkipUnless(
            asked("LONGROAD_WIDGET_SIM_CHECK") == "1",
            "tools/widget-sim-check.sh runs this on the Internal configuration (TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK=1)"
        )
    }

    /// Launches `app` once, so the system knows its widgets (until its first window shows), then shows the Home Screen (until an icon does).
    @MainActor
    private func homeScreen(after app: XCUIApplication) throws -> XCUIApplication {
        app.launch()
        let launched: Bool = app.windows.firstMatch.waitForExistence(timeout: Self.timeout * 3)
        log(launched ? "launched the app" : "launched the app (no window seen within \(Int(Self.timeout * 3)) s)")
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: Self.springboardIdentifier)
        springboard.activate()
        guard waitUntil(Self.timeout, { self.find(springboard, labels: nil, types: [.icon]) != nil }) else {
            throw stop("no Home Screen icon after pressing home", springboard)
        }
        snap("home")
        return springboard
    }

    /// Long-press empty space (or an icon, then "Edit Home Screen") until the Home Screen jiggles.
    @MainActor
    private func enterEditMode(_ springboard: XCUIApplication) throws {
        if isEditing(springboard) {
            log("already in edit mode")
            return
        }
        let spots: [CGVector] = [CGVector(dx: 0.5, dy: 0.78), CGVector(dx: 0.5, dy: 0.6), CGVector(dx: 0.15, dy: 0.86)]
        let menuLabels: [String] = ["Edit Home Screen", "Edit home screen"]
        let menuTypes: [XCUIElement.ElementType] = [.button, .menuItem, .any]
        for spot in spots {
            springboard.coordinate(withNormalizedOffset: spot).press(forDuration: 2.0)
            // Edit mode, or the menu with "Edit Home Screen", whichever comes.
            var menu: Seen?
            waitUntil(3) {
                if self.isEditing(springboard) { return true }
                menu = self.find(springboard, labels: menuLabels, types: menuTypes)
                return menu != nil
            }
            if isEditing(springboard) {
                snap("edit-mode")
                log("edit mode after a long press at \(spot.dx), \(spot.dy)")
                return
            }
            if let menu {
                tap(menu, in: springboard)
                if waitUntil(3, { self.isEditing(springboard) }) {
                    snap("edit-mode")
                    log("edit mode through \"\(menu.label)\" after a long press at \(spot.dx), \(spot.dy)")
                    return
                }
            }
            // A context menu left open by the press: a tap at the top closes it.
            springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.04)).tap()
            waitUntil(1.5) { self.find(springboard, labels: menuLabels, types: menuTypes) == nil }
        }
        if let icon = find(springboard, labels: nil, types: [.icon]) {
            press(icon, in: springboard, for: 1.5)
            var menu: Seen?
            waitUntil(3) {
                menu = self.find(springboard, labels: menuLabels, types: menuTypes)
                return menu != nil
            }
            if let menu {
                tap(menu, in: springboard)
                waitUntil(3) { self.isEditing(springboard) }
            }
        }
        guard isEditing(springboard) else {
            throw stop("the Home Screen did not enter edit mode (no Edit, Done or Add Widget button after long presses)", springboard)
        }
        snap("edit-mode")
        log("edit mode through an icon's menu")
    }

    /// Edit (top left) and its "Add Widget", or the older "+" / "Add Widget" button, until the gallery's search field shows; then
    /// the search for Longroad and its row.
    @MainActor
    private func openGallery(_ springboard: XCUIApplication) throws {
        if let add = find(springboard, labels: ["Add Widget", "Add widget", "Add"], types: [.button]) {
            tap(add, in: springboard)
            log("tapped \"\(add.label)\"")
        } else if let edit = find(springboard, labels: ["Edit"], types: [.button]) {
            tap(edit, in: springboard)
            var item: Seen?
            waitUntil {
                item = self.find(springboard, labels: ["Add Widget", "Add widget"], types: [.button, .menuItem, .any])
                return item != nil
            }
            snap("edit-menu")
            guard let add = item else {
                throw stop("the Edit menu has no Add Widget item", springboard)
            }
            tap(add, in: springboard)
            log("tapped Edit, then \"\(add.label)\"")
        } else {
            throw stop("edit mode shows neither Edit nor Add Widget", springboard)
        }
        let search: XCUIElement = springboard.searchFields.firstMatch
        guard search.waitForExistence(timeout: Self.timeout) else {
            throw stop("the widget gallery opened no search field", springboard)
        }
        snap("gallery")
        // The gallery may keep the last search (the second widget): type it only when it is not there yet.
        let typed: String = (search.value as? String) ?? ""
        if typed.contains("Longroad") {
            log("the gallery still searches for \"\(typed)\"")
        } else {
            search.tap()
            search.typeText("Longroad")
            log("searched the gallery for Longroad")
        }
        // The result row, when SpringBoard's tree has it (3 s: iOS 26.2's never does, below).
        let resultTypes: [XCUIElement.ElementType] = [.cell, .button, .staticText, .other, .any]
        let searchBottom: CGFloat = search.frame.maxY
        var found: Seen?
        waitUntil(3) {
            found = self.find(springboard, labels: ["Longroad"], types: resultTypes, excluding: .searchField, below: searchBottom)
            return found != nil
        }
        snap("gallery-search")
        if let result = found {
            tap(result, in: springboard)
        } else {
            // iOS 26.2's gallery draws its search results outside SpringBoard's accessibility tree (only the search field and the
            // keyboard are seen), so tap the first result row by its place: about 57 points under the search field, on the left
            // third where its name is (the 18 November 2026 run's step screenshot `widget_sim_05_gallery-search`).
            let row = Seen(
                type: .other,
                frame: CGRect(x: springboard.frame.width * 0.3 - 1, y: search.frame.maxY + 56, width: 2, height: 2),
                label: "the first search result (by its place)"
            )
            log("no Longroad in SpringBoard's tree: tapping the first result row at \(describe(row.frame))")
            tap(row, in: springboard)
        }
        // Longroad's widgets are open when one of their names shows (addWidget says so when none does).
        let names: [String] = Self.widgets.map(\.name)
        let opened: Bool = waitUntil { self.find(springboard, labels: names, types: [.staticText, .any]) != nil }
        snap("gallery-longroad")
        log(opened ? "opened Longroad's widgets" : "tapped Longroad's row; none of its widgets' names shows yet")
    }

    /// Swipes through Longroad's widgets until `name` is the page on screen (its first page is its small size, the next one its medium), then Add Widget,
    /// and films the first seconds after it (of a small one).
    @MainActor
    private func addWidget(named name: String, tag: String, in springboard: XCUIApplication, isMedium: Bool = false) throws {
        let screen: CGRect = springboard.frame
        // The page of `name` is on screen when its title sits in the middle third (a swipe's page settles within the wait).
        let centred: @MainActor () -> Bool = {
            guard let title = self.find(springboard, labels: [name], types: [.staticText, .any]) else { return false }
            return title.frame.midX > screen.width / 3 && title.frame.midX < screen.width * 2 / 3
        }
        var found: Bool = false
        for swipe in 0..<14 {
            if waitUntil(1.5, centred) {
                found = true
                log("\"\(name)\" on screen after \(swipe) swipe(s)")
                break
            }
            turnPage(springboard)
        }
        if found, isMedium {
            turnPage(springboard)
            Thread.sleep(forTimeInterval: 1)
            found = waitUntil(3, centred)
        }
        guard found else {
            throw stop("Longroad's widgets have no page named \"\(name)\" (is this the Internal build?)", springboard)
        }
        snap("widget-\(tag)")
        guard let add = find(springboard, labels: ["Add Widget", "Add widget"], types: [.button]) else {
            throw stop("the page of \"\(name)\" has no Add Widget button", springboard)
        }
        tap(add, in: springboard)
        if !isMedium { filmFirstSeconds(tag: tag, in: springboard) }
        // Added when the gallery has closed: the page's title is gone.
        if !waitUntil(Self.timeout, { self.find(springboard, labels: [name], types: [.staticText]) == nil }) {
            log("the page of \"\(name)\" still shows \(Int(Self.timeout)) s after Add Widget")
        }
        snap("added-\(tag)")
        log("added \"\(name)\"")
    }

    /// The gallery's next page.
    @MainActor
    private func turnPage(_ springboard: XCUIApplication) {
        let from: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.42))
        let to: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.42))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// The whole screen from the tap on Add Widget for `firstSeconds`, a screenshot at most every `firstInterval` (each takes a
    /// while itself), kept as `widget_sim_first_<tag>_<nn>_<ms>ms` (ms from the tap to the screenshot's middle) and logged as
    /// `FIRST <tag> <nn> <ms>`; then where the new widget stands, `FIRSTRECT <tag> x y w h` (points): the topmost, then leftmost,
    /// large icon, the first slot of the page, where a widget added from the gallery lands (26 November 2026; Roger, TestFlight
    /// 2153.2: right after adding it, the drawn widget showed black, then a box, and only seconds later the picture).
    /// tools/widget-sim-check/first_frames.py says what the widget showed in each screenshot and when its picture settled.
    @MainActor
    private func filmFirstSeconds(tag: String, in springboard: XCUIApplication) {
        let tapped = Date()
        log("TAPPED \(tag) \(Int((tapped.timeIntervalSince1970 * 1000).rounded()))")
        var number = 0
        while Date().timeIntervalSince(tapped) < Self.firstSeconds {
            let before = Date()
            let screenshot: XCUIScreenshot = XCUIScreen.main.screenshot()
            let after = Date()
            let middle: TimeInterval = before.timeIntervalSince(tapped) + after.timeIntervalSince(before) / 2
            let milliseconds = Int((middle * 1000).rounded())
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = "widget_sim_first_\(tag)_\(number < 10 ? "0" : "")\(number)_\(milliseconds)ms"
            attachment.lifetime = .keepAlways
            add(attachment)
            log("FIRST \(tag) \(number) \(milliseconds)")
            number += 1
            let rest: TimeInterval = Self.firstInterval - Date().timeIntervalSince(before)
            if rest > 0 { Thread.sleep(forTimeInterval: rest) }
        }
        let icons: [Seen] = seen(springboard).filter { $0.type == .icon && $0.frame.width >= 100 && $0.frame.height >= 100 }
        let first: Seen? = icons.min { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
        if let first {
            log("FIRSTRECT \(tag) \(describe(first.frame))")
        } else {
            log("FIRSTRECT \(tag) unknown")
        }
    }

    @MainActor
    private func leaveEditMode(_ springboard: XCUIApplication) {
        if let done = find(springboard, labels: ["Done"], types: [.button]) {
            tap(done, in: springboard)
            log("tapped Done")
        } else {
            XCUIDevice.shared.press(.home)
            log("no Done button: pressed home to leave edit mode")
        }
        if !waitUntil(Self.timeout, { !self.isEditing(springboard) }) {
            log("the Home Screen still shows its edit buttons \(Int(Self.timeout)) s later")
        }
    }

    // MARK: - The touch test

    /// The touch test in SpringBoard's tree: where its picture is, and its label. nil while it is not there.
    @MainActor
    private func touchTest(_ springboard: XCUIApplication) -> (picture: CGRect, label: String)? {
        widget(whoseLabelBegins: Self.touchTestLabel, in: springboard)
    }

    /// The first widget on the Home Screen with an element whose label begins with `words`: where its picture is, and that label.
    @MainActor
    private func widget(whoseLabelBegins words: String, in springboard: XCUIApplication) -> (picture: CGRect, label: String)? {
        let elements: [Seen] = seen(springboard)
        var icon: CGRect?
        for element in elements {
            if element.type == .icon, element.frame.width >= 100, element.frame.height >= 100 { icon = element.frame }
            guard let icon, element.label.hasPrefix(words) else { continue }
            return (picture(in: icon, of: elements), element.label)
        }
        return nil
    }

    /// Touches `point`, films the first moments, and waits until the picture's label says that he answers the touch `row`: the milliseconds
    /// until then; nil when it does not come.
    @MainActor
    private func answer(_ row: Int, toTouchAt point: CGPoint, named name: String, in springboard: XCUIApplication) -> Int? {
        let touched = Date()
        log("TOUCH \(name) \(Self.milliseconds(touched))")
        touch(point, in: springboard)
        func milliseconds() -> Int { Int((Date().timeIntervalSince(touched) * 1000).rounded()) }
        for number in 0..<4 {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "widget_sim_touch_\(name)_0\(number)_\(milliseconds())ms"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let came: Bool = waitUntil { self.touchTest(springboard)?.label.contains(Self.answers + "\(row)") == true }
        return came ? milliseconds() : nil
    }

    /// Whether a touch at `point` brings the app to the front (logged as `TOUCHED <name>`); the Home Screen is in front again afterwards.
    @MainActor
    private func opensTheApp(
        _ app: XCUIApplication, touching point: CGPoint, named name: String, from springboard: XCUIApplication
    ) -> Bool {
        touch(point, in: springboard)
        let opened: Bool = app.wait(for: .runningForeground, timeout: Self.timeout)
        snap("touched-\(name)")
        log("TOUCHED \(name) \(opened ? "ok: the app opened" : "FAILED: the app did not open")")
        XCUIDevice.shared.press(.home)
        waitUntil { self.touchTest(springboard) != nil }
        return opened
    }

    /// Two taps at once on him, the third and the fourth touch in the row: what the picture's label says when both have had their time, or that
    /// the app opened. The Home Screen is in front again afterwards.
    @MainActor
    private func whatTwoTaps(at point: CGPoint, bring app: XCUIApplication, from springboard: XCUIApplication) -> String {
        Thread.sleep(forTimeInterval: Self.rest)
        place(point, in: springboard).doubleTap()
        if app.wait(for: .runningForeground, timeout: 4) {
            XCUIDevice.shared.press(.home)
            waitUntil { self.touchTest(springboard) != nil }
            return "the app opened"
        }
        let label: String = touchTest(springboard)?.label ?? ""
        guard let found = label.range(of: Self.answers) else { return "nothing came of them" }
        let row = String(label[found.upperBound...].prefix(while: { $0.isNumber }))
        return "he \(Self.answers)\(row)"
    }

    @MainActor
    private func touch(_ point: CGPoint, in springboard: XCUIApplication) {
        place(point, in: springboard).tap()
    }

    @MainActor
    private func place(_ point: CGPoint, in springboard: XCUIApplication) -> XCUICoordinate {
        let origin: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        return origin.withOffset(CGVector(dx: point.x, dy: point.y))
    }

    // MARK: - Waiting

    /// Looks at `condition` every `poll` seconds until it holds or `timeout` seconds have passed; whether it held (review
    /// B-40: the steps wait for what they need instead of sleeping a fixed time).
    @MainActor
    @discardableResult
    private func waitUntil(_ timeout: TimeInterval = WidgetSimCheckTests.timeout, _ condition: @MainActor () -> Bool) -> Bool {
        let deadline: Date = Date().addingTimeInterval(timeout)
        while true {
            if condition() { return true }
            if Date() >= deadline { return false }
            Thread.sleep(forTimeInterval: Self.poll)
        }
    }

    /// How many elements of SpringBoard's tree are a drawn widget's picture (the tester's line in its label has a ▶ or a ■).
    @MainActor
    private func widgetWords(_ springboard: XCUIApplication) -> Int {
        seen(springboard).filter { $0.label.contains("▶") || $0.label.contains("■") }.count
    }

    /// Where each widget landed, as `[widget-sim] RECT <tag> x y w h` (points), found by its picture's accessibility label, which has the
    /// tester's ▶ or ■ and begins, for the touch test, with what its made-up morning says.
    /// The rectangle is the smallest element of at least 100 points round it; `unknown` when none is found (the script
    /// then reports the regions that move by itself). A medium widget, where there is one, is `medium`. Every large element and every such label is
    /// logged too.
    @MainActor
    private func reportRectangles(_ springboard: XCUIApplication) {
        let screen: CGRect = springboard.frame
        let elements: [Seen] = seen(springboard)
        var boxes: [CGRect] = []
        // iOS 26.2 reports the elements inside a widget in the widget's own coordinates ((0, 0) at its corner), so the words
        // are tied to the widget icon (a large .icon in SpringBoard's tree) that comes before them, depth first, and the
        // rectangle is the smallest on-screen box inside that icon (its picture, without the name under it).
        var icon: CGRect?
        var words: [(seen: Seen, icon: CGRect?)] = []
        for element in elements {
            let frame: CGRect = element.frame
            if element.type == .icon, frame.width >= 100, frame.height >= 100 { icon = frame }
            if frame.width >= 100, frame.height >= 100, frame.width < screen.width * 0.95 {
                boxes.append(frame)
                log("ELEMENT \(element.type.rawValue) \(describe(frame)) \(element.label.prefix(80))")
            }
            if element.label.contains("▶") || element.label.contains("■") {
                words.append((element, icon))
                log("WORDS \(describe(frame)) \(element.label.prefix(120))")
            }
        }
        let wide = words.first { $0.icon.map { $0.width >= Self.mediumWidth } == true }
        if let home = wide?.icon { log("RECT medium \(describe(picture(in: home, of: elements)))") }
        for widget in Self.widgets {
            let isTest: Bool = widget.tag == "touch-test"
            let match = words.first { one in
                one.seen.label.hasPrefix(Self.touchTestLabel) == isTest && one.icon.map { $0.width >= Self.mediumWidth } != true
            }
            guard let match else {
                log("RECT \(widget.tag) unknown")
                continue
            }
            let rect: CGRect
            if let home = match.icon {
                rect = picture(in: home, of: elements)
            } else {
                let centre = CGPoint(x: match.seen.frame.midX, y: match.seen.frame.midY)
                let around: [CGRect] = boxes.filter { $0.contains(centre) }
                rect = around.min { $0.width * $0.height < $1.width * $1.height } ?? match.seen.frame
            }
            log("RECT \(widget.tag) \(describe(rect))")
        }
    }

    /// The picture of the widget whose icon is `icon`: the smallest box of at least 100 points inside it (without the name under it).
    @MainActor
    private func picture(in icon: CGRect, of elements: [Seen]) -> CGRect {
        let inside: [CGRect] = elements.map(\.frame).filter { frame in
            frame.width >= 100 && frame.height >= 100 && frame != icon && icon.contains(frame)
        }
        return inside.min { $0.width * $0.height < $1.width * $1.height } ?? icon
    }

    // MARK: - Finding and touching

    /// Every element in one snapshot of SpringBoard's tree, depth first; none when the snapshot fails (logged).
    @MainActor
    private func seen(_ springboard: XCUIApplication) -> [Seen] {
        let root: any XCUIElementSnapshot
        do {
            root = try springboard.snapshot()
        } catch {
            log("no snapshot of SpringBoard: \(error)")
            return []
        }
        var found: [Seen] = []
        var pending: [any XCUIElementSnapshot] = [root]
        while let next = pending.popLast() {
            found.append(Seen(type: next.elementType, frame: next.frame, label: next.label))
            pending.append(contentsOf: next.children.reversed())
        }
        return found
    }

    /// The first element on screen of one of `types` (`.any`: any type) whose label is one of `labels` (nil: any label), types and
    /// labels tried in that order; `excluding` a type, and only below `below` points when given.
    @MainActor
    private func find(
        _ springboard: XCUIApplication, labels: [String]?, types: [XCUIElement.ElementType],
        excluding: XCUIElement.ElementType? = nil, below: CGFloat? = nil
    ) -> Seen? {
        let screen: CGRect = springboard.frame
        let onScreen: [Seen] = seen(springboard).filter { element in
            let frame: CGRect = element.frame
            guard frame.width > 0, frame.height > 0, screen.contains(CGPoint(x: frame.midX, y: frame.midY)) else { return false }
            if let excluding, element.type == excluding { return false }
            if let below, frame.midY <= below { return false }
            return true
        }
        for type in types {
            let ofType: [Seen] = type == .any ? onScreen : onScreen.filter { $0.type == type }
            guard let labels else {
                if let first = ofType.first { return first }
                continue
            }
            for label in labels {
                // Trimmed: iOS 26.2 labels the gallery's button " Add Widget", a space where its "+" glyph is.
                if let match = ofType.first(where: { $0.label.trimmingCharacters(in: .whitespaces) == label }) { return match }
            }
        }
        return nil
    }

    @MainActor
    private func isEditing(_ springboard: XCUIApplication) -> Bool {
        find(springboard, labels: ["Done", "Edit", "Add Widget", "Add widget"], types: [.button]) != nil
    }

    /// The point at an element's centre.
    @MainActor
    private func centre(of element: Seen, in springboard: XCUIApplication) -> XCUICoordinate {
        let origin: XCUICoordinate = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        return origin.withOffset(CGVector(dx: element.frame.midX, dy: element.frame.midY))
    }

    @MainActor
    private func tap(_ element: Seen, in springboard: XCUIApplication) {
        centre(of: element, in: springboard).tap()
    }

    @MainActor
    private func press(_ element: Seen, in springboard: XCUIApplication, for duration: TimeInterval) {
        centre(of: element, in: springboard).press(forDuration: duration)
    }

    // MARK: - The record

    private func describe(_ frame: CGRect) -> String {
        "\(Int(frame.minX)) \(Int(frame.minY)) \(Int(frame.width)) \(Int(frame.height))"
    }

    private func log(_ message: String) {
        let line: String = "[widget-sim] \(message)"
        print(line)
        transcript.append(line)
    }

    /// A screenshot of the whole screen, kept with the step's number and name (`widget_sim_<nn>_<name>`).
    @MainActor
    private func snap(_ name: String) {
        step += 1
        let number: String = step < 10 ? "0\(step)" : "\(step)"
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "widget_sim_\(number)_\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        log("step \(number): \(name)")
    }

    /// Fails with `message`, the screen and the labels SpringBoard shows (the first 80 that are not empty), so the next try can
    /// use the right label.
    @MainActor
    private func stop(_ message: String, _ springboard: XCUIApplication) -> Error {
        snap("failed")
        let labels: [String] = seen(springboard).filter { !$0.label.isEmpty }.prefix(80).map { "\($0.type.rawValue):\($0.label)" }
        log("FAILED \(message); labels seen (type:label): \(labels.joined(separator: " | "))")
        XCTFail("widget-sim: \(message)")
        return WidgetSimCheckError(message: message)
    }

    private func attachTranscript() {
        let attachment = XCTAttachment(string: transcript.joined(separator: "\n"))
        attachment.name = "widget_sim_log"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// A step of the simulator check that could not be done (its message is in the log).
struct WidgetSimCheckError: Error {
    let message: String
}
