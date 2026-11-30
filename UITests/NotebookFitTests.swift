import XCTest

/// The Notebook fits the screen at every text size (30 November 2026). Roger, on Beta 2233.2: the "Last 7 days" tab and the
/// "You, today" page ran off the right edge of his phone, perhaps at his larger text size. Nothing in the accessibility audit
/// sees it, since nothing is clipped: the page is simply laid out wider than the screen (the "You, today" strip took 322 pt of a
/// 298-pt column at the default size on the round's own phone). This test is the guard.
///
/// - **Where:** Display Zoom's 320-pt layout (`LaunchScenario.zoomedLayout`), the narrowest an iOS 17 iPhone gives, laid out
///   centred on the round's simulator (an iPhone 17 Pro, 402 pt wide; no simulator is narrower than 375 pt). Home and, since
///   the same day, the Notebook hub and the detail sheets follow it (`DebugSheetLayoutWidth`). Every arrangement in these pages
///   is chosen by the width it has (`NotebookLayoutFit`), so what fits 320 pt fits every wider phone.
/// - **What:** at each scroll position, from the top of a page to its foot (measured drags, `scrollThrough`), every element of
///   the sheet whose frame is on screen lies within the 320-pt layout, 1 pt either side allowed; before scrolling, every
///   element of the sheet, on screen or not. A failure names the page, the language, the text size, the element (its
///   identifier, else its label) and how far it runs past which edge, with the screen attached (`failure_notebookFit_…`).
/// - **Sizes:** the default, xLarge, xxLarge, xxxLarge, AX1, AX3 and AX5 (`sizes`).
/// - **Pages:** the hub's Today and Last 7 days tabs on the old-timer's day (all four rows of the ledger, the heads on the
///   card), the "You, today" page, Energy, Day so far, Recovery, Body age veiled and then shown, and Body age calibrating.
/// - **Languages:** English on every page; Chinese too on the two pages Roger named (the hub's tabs and "You, today"), whose
///   weekday stamps and day letters are wider in Chinese. Roger's full check (`--full-audit`, `DV_FULL_AUDIT=1`) adds Chinese
///   on the other pages. About 63 launches by default, about 98 in the full check.
final class NotebookFitTests: XCTestCase {

    /// The text sizes, with the names the failures use.
    private static let sizes: [(name: String, category: String)] = [
        ("default", LaunchScenario.ContentSize.large),
        ("xLarge", LaunchScenario.ContentSize.extraLarge),
        ("xxLarge", LaunchScenario.ContentSize.extraExtraLarge),
        ("xxxLarge", LaunchScenario.ContentSize.extraExtraExtraLarge),
        ("AX1", LaunchScenario.ContentSize.accessibility1),
        ("AX3", LaunchScenario.ContentSize.accessibility3),
        ("AX5", LaunchScenario.ContentSize.accessibility5),
    ]

    /// The layout's width (`LaunchScenario.zoomedLayout`'s 320).
    private static let layoutWidth: CGFloat = 320
    /// How far past the layout's edge an element may reach (frames are fractional; a card's drawn edge is not an element).
    private static let tolerance: CGFloat = 1
    /// The most drags down one page (an AX5 page runs to about ten).
    private static let maximumDrags = 24

    /// Chinese on every page, in Roger's full check only (`tools/mac-close-out.sh --full-audit`).
    private static var runsFullCheck: Bool {
        ProcessInfo.processInfo.environment["DV_FULL_AUDIT"] == "1"
    }

    // MARK: - The pages

    /// The hub's two tabs: Today (the cards, the heads on "You, today"), then Last 7 days (the ledger: its columns, its rows'
    /// names over the columns, or a list, by the width).
    @MainActor
    func testNotebookTabsFit() {
        continueAfterFailure = true
        for language in ["en", "zh-Hans"] {
            for size in Self.sizes {
                let name = "\(language), \(size.name)"
                let app = launch(.homeOldTimer, screen: "notebook", language: language, size: size.category)
                let today = AppLaunch.element(AccessibilityID.Notebook.card("figureAge"), in: app)
                if today.waitForExistence(timeout: AppLaunch.timeout) {
                    check(app, sheet: AccessibilityID.Notebook.sheet, page: "Notebook, Today", name: name)
                    let tab = AppLaunch.element(AccessibilityID.Notebook.tab("week"), in: app)
                    tab.tap()
                    if AppLaunch.element(AccessibilityID.Notebook.week, in: app).waitForExistence(timeout: AppLaunch.timeout) {
                        check(app, sheet: AccessibilityID.Notebook.sheet, page: "Notebook, Last 7 days", name: name)
                    } else {
                        XCTFail("\(name): the Last 7 days tab did not open")
                    }
                } else {
                    XCTFail("\(name): the Notebook did not open on Today with the \"You, today\" card")
                }
                app.terminate()
            }
        }
    }

    /// "You, today": the last seven days' heads in one row while their columns hold them, else four over three.
    @MainActor
    func testYouTodayPageFits() {
        continueAfterFailure = true
        for language in ["en", "zh-Hans"] {
            for size in Self.sizes {
                checkPage(
                    .homeOldTimer, screen: "detailFigureAge", anchor: AccessibilityID.Detail.figureAgeWeek, page: "You, today",
                    language: language, size: size
                )
            }
        }
    }

    /// Energy, Day so far and Recovery (the tier cells two by two, or one a line when two do not fit).
    @MainActor
    func testMetricPagesFit() {
        continueAfterFailure = true
        let pages: [(screen: String, anchor: String, page: String)] = [
            ("detailWeather", AccessibilityID.Detail.page("weather"), "Energy"),
            ("detailRoad", AccessibilityID.Detail.page("road"), "Day so far"),
            ("detailSlope", AccessibilityID.Detail.page("slope"), "Recovery"),
        ]
        for language in otherPagesLanguages {
            for size in Self.sizes {
                for page in pages {
                    checkPage(.homeOldTimer, screen: page.screen, anchor: page.anchor, page: page.page, language: language, size: size)
                }
            }
        }
    }

    /// Body age, veiled (the veil before its words, or over them) and then shown; and while it calibrates (each check's count
    /// at the line's end, or under its words).
    @MainActor
    func testBodyAgePagesFit() {
        continueAfterFailure = true
        for language in otherPagesLanguages {
            for size in Self.sizes {
                let name = "\(language), \(size.name)"
                let app = launch(.homeOldTimer, screen: "detailBodyAge", language: language, size: size.category)
                if AppLaunch.element(AccessibilityID.Detail.page("bodyAge"), in: app).waitForExistence(timeout: AppLaunch.timeout) {
                    AppLaunch.settle(1)
                    checkWhole(app, sheet: AccessibilityID.Detail.sheet, page: "Body age, veiled", name: name)
                    let show = AppLaunch.reveal(AccessibilityID.Detail.bodyAgeShow, in: app)
                    if show.exists, show.isHittable {
                        show.tap()
                        if AppLaunch.element(AccessibilityID.Detail.bodyAgeHide, in: app).waitForExistence(timeout: AppLaunch.timeout) {
                            check(app, sheet: AccessibilityID.Detail.sheet, page: "Body age, shown", name: name)
                        } else {
                            XCTFail("\(name): Body age did not show after Show")
                        }
                    } else {
                        XCTFail("\(name): no Show on the veiled Body age page")
                    }
                } else {
                    XCTFail("\(name): the Body age page did not open")
                }
                app.terminate()
                checkPage(
                    .homeBodyAgeCalibrating, screen: "detailBodyAge", anchor: AccessibilityID.Detail.calibrationGate("scoredNights"),
                    page: "Body age, calibrating", language: language, size: size
                )
            }
        }
    }

    /// English, and Chinese too in Roger's full check.
    private var otherPagesLanguages: [String] {
        Self.runsFullCheck ? ["en", "zh-Hans"] : ["en"]
    }

    // MARK: - Launching

    @MainActor
    private func launch(_ scenario: LaunchScenario.Scenario, screen: String, language: String, size: String) -> XCUIApplication {
        var zoomed = LaunchScenario(scenario, language: language, contentSize: size, appearance: .light, screen: screen)
        zoomed.extraArguments = LaunchScenario.zoomedLayout
        return AppLaunch.launch(zoomed)
    }

    /// One detail page: launched straight onto it, then checked from its top to its foot.
    @MainActor
    private func checkPage(
        _ scenario: LaunchScenario.Scenario, screen: String, anchor: String, page: String, language: String,
        size: (name: String, category: String)
    ) {
        let name = "\(language), \(size.name)"
        let app = launch(scenario, screen: screen, language: language, size: size.category)
        if AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout) {
            check(app, sheet: AccessibilityID.Detail.sheet, page: page, name: name)
        } else {
            XCTFail("\(name): the \(page) page did not open")
        }
        app.terminate()
    }

    // MARK: - Checking

    /// One element as the snapshot gives it.
    private struct Seen {
        let type: XCUIElement.ElementType
        let identifier: String
        let label: String
        let frame: CGRect
    }

    /// The sheet's every element, then each scroll position's on-screen elements, from where the page stands to its foot.
    @MainActor
    private func check(_ app: XCUIApplication, sheet identifier: String, page: String, name: String) {
        AppLaunch.settle(1)
        var reported: Set<String> = []
        checkWhole(app, sheet: identifier, page: page, name: name, reported: &reported)
        scrollThrough(app, sheet: identifier, page: page, name: name, reported: &reported)
    }

    /// Every element of the sheet, on screen or not: a page that is not lazy keeps all of its elements, with their frames.
    @MainActor
    private func checkWhole(_ app: XCUIApplication, sheet identifier: String, page: String, name: String) {
        var reported: Set<String> = []
        checkWhole(app, sheet: identifier, page: page, name: name, reported: &reported)
    }

    @MainActor
    private func checkWhole(
        _ app: XCUIApplication, sheet identifier: String, page: String, name: String, reported: inout Set<String>
    ) {
        guard let elements = elements(of: identifier, in: app, page: page, name: name) else { return }
        report(elements, in: app, page: page, name: name, onScreenOnly: false, reported: &reported)
    }

    /// Drags the page up a little over half a screen at a time, checking what is on screen at each stop, until a drag no longer
    /// moves it (less than `stillDistance`: at its foot the page only springs back). The drags run near the layout's right
    /// edge, in the gutter past the cards where no control sits, and end with a short hold so the page does not coast on; a drag
    /// is shorter than the sheet's visible part, so every stretch of the page is on screen at one stop or another.
    @MainActor
    private func scrollThrough(
        _ app: XCUIApplication, sheet identifier: String, page: String, name: String, reported: inout Set<String>
    ) {
        let window: CGRect = app.frame
        let box: ClosedRange<CGFloat> = layoutBox(in: window)
        let origin: XCUICoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let x: CGFloat = box.upperBound - 6
        let startY: CGFloat = window.maxY - 90
        let distance: CGFloat = window.height * 0.55
        var previous: [CGFloat]?
        for _ in 0...Self.maximumDrags {
            guard let elements = elements(of: identifier, in: app, page: page, name: name) else { return }
            report(elements, in: app, page: page, name: name, onScreenOnly: true, reported: &reported)
            let positions: [CGFloat] = elements.map { element in element.frame.minY }
            if let previous, Self.largestMove(from: previous, to: positions) < Self.stillDistance { return }
            previous = positions
            let start: XCUICoordinate = origin.withOffset(CGVector(dx: x, dy: startY))
            let end: XCUICoordinate = origin.withOffset(CGVector(dx: x, dy: startY - distance))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.15)
            AppLaunch.settle(0.5)
        }
        XCTFail("\(name): \(page) still moved after \(Self.maximumDrags) drags; its foot was not reached")
    }

    /// A drag that moved the page less than this reached its foot.
    private static let stillDistance: CGFloat = 40

    /// How far the elements moved between two snapshots, the farthest of them (unbounded when the elements changed).
    private static func largestMove(from previous: [CGFloat], to current: [CGFloat]) -> CGFloat {
        guard previous.count == current.count else { return .infinity }
        var largest: CGFloat = 0
        for index in current.indices {
            largest = max(largest, abs(current[index] - previous[index]))
        }
        return largest
    }

    /// The sheet's elements below its own container, from one snapshot; nil (and a failure) when there is none.
    @MainActor
    private func elements(of identifier: String, in app: XCUIApplication, page: String, name: String) -> [Seen]? {
        let sheet = AppLaunch.element(identifier, in: app)
        let root: any XCUIElementSnapshot
        do {
            root = try sheet.snapshot()
        } catch {
            XCTFail("\(name): no snapshot of \(page): \(error)")
            return nil
        }
        var found: [Seen] = []
        var pending: [any XCUIElementSnapshot] = root.children.reversed()
        while let next = pending.popLast() {
            found.append(Seen(type: next.elementType, identifier: next.identifier, label: next.label, frame: next.frame))
            pending.append(contentsOf: next.children.reversed())
        }
        return found
    }

    /// The window's middle 320 points, or the whole window when it is narrower.
    private func layoutBox(in window: CGRect) -> ClosedRange<CGFloat> {
        let width: CGFloat = min(Self.layoutWidth, window.width)
        let left: CGFloat = window.midX - width / 2
        return left...(left + width)
    }

    /// A failure for each element past the layout's left or right edge (each element once per page: `reported`), with the
    /// screen attached when there is a new one.
    @MainActor
    private func report(
        _ elements: [Seen], in app: XCUIApplication, page: String, name: String, onScreenOnly: Bool, reported: inout Set<String>
    ) {
        let window: CGRect = app.frame
        let box: ClosedRange<CGFloat> = layoutBox(in: window)
        var failed: Bool = false
        for element in elements {
            let frame: CGRect = element.frame
            guard frame.width > 0, frame.height > 0 else { continue }
            if onScreenOnly, frame.maxY <= window.minY || frame.minY >= window.maxY { continue }
            let left: CGFloat = box.lowerBound - frame.minX
            let right: CGFloat = frame.maxX - box.upperBound
            guard left > Self.tolerance || right > Self.tolerance else { continue }
            let key: String = "\(page)|\(describe(element))|\(left > Self.tolerance)"
            guard reported.insert(key).inserted else { continue }
            failed = true
            let past: String = right > Self.tolerance
                ? "\(points(right)) pt past the layout's right edge"
                : "\(points(left)) pt past the layout's left edge"
            XCTFail(
                "\(name): \(page): \(describe(element)) spans x \(points(frame.minX))–\(points(frame.maxX)), \(past) "
                    + "(layout x \(points(box.lowerBound))–\(points(box.upperBound)) in a \(points(window.width))-pt window)"
            )
        }
        if failed {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "failure_notebookFit_" + [page, name].joined(separator: "_")
                .replacingOccurrences(of: ", ", with: "_").replacingOccurrences(of: " ", with: "-")
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    /// "button 'detail.close'", "text 'Recovery'": the element's kind and its identifier, else its label (shortened).
    private func describe(_ element: Seen) -> String {
        let kind: String
        switch element.type {
        case .button: kind = "button"
        case .staticText: kind = "text"
        case .image: kind = "image"
        case .other: kind = "element"
        default: kind = "element (type \(element.type.rawValue))"
        }
        let words: String = element.label.count > 60 ? String(element.label.prefix(57)) + "..." : element.label
        let name: String = element.identifier.isEmpty ? words : element.identifier
        return "\(kind) '\(name)'"
    }

    /// A length in points, to a tenth.
    private func points(_ value: CGFloat) -> String {
        let tenths: Double = (Double(value) * 10).rounded()
        return String(tenths / 10)
    }
}
