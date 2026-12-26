import XCTest

/// The Notebook fits the screen at every text size (30 November 2026). Roger, on Beta 2233.2: the "Last 7 days" tab and the
/// "You today" page ran off the right edge of his phone, perhaps at his larger text size. Nothing in the accessibility audit
/// sees it, since nothing is clipped: the page is simply laid out wider than the screen (the "You today" strip took 322 pt of a
/// 298-pt column at the default size on the round's own phone). This test is the guard.
///
/// - **Where:** two widths (`widths`). Display Zoom's 320-pt layout (`LaunchScenario.zoomedLayout`), the narrowest an iOS 17
///   iPhone gives and Roger's iPhone 17 Pro under Display Zoom, laid out centred on the round's simulator (an iPhone 17 Pro,
///   402 pt wide; no simulator is narrower than 375 pt); Home and, since the same day, the Notebook hub and the detail sheets
///   follow it (`DebugSheetLayoutWidth`). And the simulator's own width: 402 pt in the round's main pass, 440 pt in its pass on
///   an iPhone 17 Pro Max (`tools/mac-close-out.sh`, `DV_FIT_WIDTHS=native`). Roger, 30 November 2026: other phones, the Pro
///   Max among them, and the normal, smaller and larger text sizes must all fit too. Every arrangement in these pages is
///   chosen by the width it has (`NotebookLayoutFit`), so the widest arrangements (the ledger's names beside its columns) are
///   the ones the wide passes check.
/// - **What:** at each scroll position, from the top of a page to its foot (measured drags, `scrollThrough`), every element of
///   the sheet whose frame is on screen lies within the 320-pt layout, 1 pt either side allowed; before scrolling, every
///   element of the sheet, on screen or not. A failure names the page, the language, the text size, the element (its
///   identifier, else its label) and how far it runs past which edge, with the screen attached (`failure_notebookFit_…`).
/// - **Not checked** (`isMeasured`): a grouping with no words of its own, whose frame is only the union of what it holds (each
///   of those is checked itself), and a picture with neither words nor an identifier, which is decoration. The snapshots keep
///   what VoiceOver skips, and a card's soft shadow reaches 19 pt past the card, 3 pt past the screen beside the cards that run
///   16 pt from its edges: the 8b45bab5 round found that shadow, and the page groupings it widened, on every page.
/// - **Sizes:** at 320 pt the smallest (xSmall), the default, xLarge, xxLarge, xxxLarge, AX1, AX3 and AX5 (`zoomedSizes`); at the
///   simulator's own width the smallest, the default, xxxLarge and AX5 (`nativeSizes`).
/// - **Pages:** the hub's Today and Last 7 days tabs on the old-timer's day (all four rows of the ledger), the "You today" page,
///   Energy, Steps, Recovery, Body age, and Body age while it is early; each page as it opens and then with "See the numbers" open,
///   where its charts, rows and ranges are (D-UI-28, 25 December 2026). They are the classic Home's sheets; the scene Home's, with their
///   own margins, are checked at two sizes (`testTheSceneHomesSheetsFit`).
/// - **Languages:** English on every page; Chinese too on the two pages Roger named (the hub's tabs and "You today"), whose
///   weekday stamps and day letters are wider in Chinese. Roger's full check (`--full-audit`, `DV_FULL_AUDIT=1`) adds Chinese
///   on the other pages. About 118 launches in the main pass (82 at 320 pt, 36 at 402), about 190 in the full check; 46 on the
///   Pro Max.
/// - **Pictures:** with `DV_FIT_SHOTS=1` (the Pro Max pass) each page's top at the default size and at AX5 is attached
///   (`fit_<page>_<language>_<size>_<width>pt`), so Roger sees the widest phone too.
final class NotebookFitTests: XCTestCase {

    /// A text size, with the name the failures use.
    private typealias Size = (name: String, category: String)

    private static let smallest: Size = ("xSmall", LaunchScenario.ContentSize.extraSmall)
    private static let standard: Size = ("default", LaunchScenario.ContentSize.large)
    private static let largestStandard: Size = ("xxxLarge", LaunchScenario.ContentSize.extraExtraExtraLarge)
    private static let largest: Size = ("AX5", LaunchScenario.ContentSize.accessibility5)

    /// Every size the 320-pt layout is checked at: its rules switch forms between them.
    private static let zoomedSizes: [Size] = [
        smallest, standard,
        ("xLarge", LaunchScenario.ContentSize.extraLarge),
        ("xxLarge", LaunchScenario.ContentSize.extraExtraLarge),
        largestStandard,
        ("AX1", LaunchScenario.ContentSize.accessibility1),
        ("AX3", LaunchScenario.ContentSize.accessibility3),
        largest,
    ]
    /// The simulator's own width: both ends and the two sizes where the wide forms are tightest.
    private static let nativeSizes: [Size] = [smallest, standard, largestStandard, largest]

    /// A width the pages are checked at: 320 pt centred on the simulator (`zoomed`), or the simulator's own.
    private struct Width {
        let name: String
        let zoomed: Bool
        let sizes: [Size]
    }

    /// The 320-pt layout and the simulator's own width; only the latter with `DV_FIT_WIDTHS=native` (the round's Pro Max pass).
    private static var widths: [Width] {
        let native = Width(name: "native", zoomed: false, sizes: nativeSizes)
        if ProcessInfo.processInfo.environment["DV_FIT_WIDTHS"] == "native" { return [native] }
        return [Width(name: "320pt", zoomed: true, sizes: zoomedSizes), native]
    }

    /// Each page's top attached as a picture at the default size and AX5 (`DV_FIT_SHOTS=1`, the round's Pro Max pass).
    private static var attachesPages: Bool {
        ProcessInfo.processInfo.environment["DV_FIT_SHOTS"] == "1"
    }

    /// The zoomed layout's width (`LaunchScenario.zoomedLayout`'s 320).
    private static let layoutWidth: CGFloat = 320
    /// What the app is launched with besides: the scene Home's, in the test of its sheets.
    private var arguments: [String] = []
    /// Whether the app now running is laid out 320 pt wide (set by `launch`); else the window is the layout.
    private var zoomed: Bool = true
    /// How far past the layout's edge an element may reach (frames are fractional; a card's drawn edge is not an element).
    private static let tolerance: CGFloat = 1
    /// The most drags down one page (an AX5 page runs to about ten).
    private static let maximumDrags = 24

    /// Chinese on every page, in Roger's full check only (`tools/mac-close-out.sh --full-audit`).
    private static var runsFullCheck: Bool {
        ProcessInfo.processInfo.environment["DV_FULL_AUDIT"] == "1"
    }

    // MARK: - The pages

    /// The hub's two tabs: Today (the cards), then Last 7 days (the ledger: its columns, its rows' names over the columns, or a list,
    /// by the width).
    @MainActor
    func testNotebookTabsFit() {
        continueAfterFailure = true
        for width in Self.widths {
            for language in ["en", "zh-Hans"] {
                for size in width.sizes {
                    checkTabs(language: language, size: size, width: width)
                }
            }
        }
    }

    /// "You today": the last seven nights, a bar each with the head of its morning.
    @MainActor
    func testYouTodayPageFits() {
        continueAfterFailure = true
        for width in Self.widths {
            for language in ["en", "zh-Hans"] {
                for size in width.sizes {
                    checkPage(
                        .homeOldTimer, screen: "detailFigureAge", anchor: AccessibilityID.Detail.figureAgeWeek,
                        page: "You today", language: language, size: size, width: width, picture: "detail-figureAge"
                    )
                }
            }
        }
    }

    /// Energy (the rest of the day over its skies, in rows at the accessibility sizes), Steps and Recovery.
    @MainActor
    func testMetricPagesFit() {
        continueAfterFailure = true
        let pages: [(screen: String, anchor: String, page: String)] = [
            ("detailWeather", AccessibilityID.Detail.page("weather"), "Energy"),
            ("detailRoad", AccessibilityID.Detail.page("road"), "Steps"),
            ("detailSlope", AccessibilityID.Detail.page("slope"), "Recovery"),
        ]
        for width in Self.widths {
            for language in otherPagesLanguages {
                for size in width.sizes {
                    for page in pages {
                        checkPage(
                            .homeOldTimer, screen: page.screen, anchor: page.anchor, page: page.page, language: language,
                            size: size, width: width
                        )
                    }
                }
            }
        }
    }

    /// Body age with its number (nothing to tap first since 25 December 2026, D-UI-25), and while it calibrates ("Early" beside the
    /// number, or under it).
    @MainActor
    func testBodyAgePagesFit() {
        continueAfterFailure = true
        for width in Self.widths {
            for language in otherPagesLanguages {
                for size in width.sizes {
                    checkPage(
                        .homeOldTimer, screen: "detailBodyAge", anchor: AccessibilityID.Detail.bodyAgeValue, page: "Body age",
                        language: language, size: size, width: width
                    )
                    checkPage(
                        .homeBodyAgeCalibrating, screen: "detailBodyAge", anchor: AccessibilityID.Detail.bodyAgeValue,
                        page: "Body age, early", language: language, size: size, width: width
                    )
                }
            }
        }
    }

    /// The same sheets as the scene Home opens them (D-UI-30, 26 December 2026): Details under the day's sentence, and the pages, with one margin
    /// on both sides and the row that names them. On the narrowest layout, at the default size and the largest; their pieces are the ones the
    /// tests above take through every size.
    @MainActor
    func testTheSceneHomesSheetsFit() {
        continueAfterFailure = true
        arguments = LaunchScenario.sceneHomeArguments
        let pages: [(screen: String, anchor: String, page: String)] = [
            ("detailFigureAge", AccessibilityID.Detail.figureAgeWeek, "You today"),
            ("detailWeather", AccessibilityID.Detail.page("weather"), "Energy"),
            ("detailSlope", AccessibilityID.Detail.page("slope"), "Recovery"),
            ("detailBodyAge", AccessibilityID.Detail.bodyAgeValue, "Body age"),
        ]
        for width in Self.widths.prefix(1) {
            for language in otherPagesLanguages {
                for size in [Self.standard, Self.largest] {
                    checkTabs(language: language, size: size, width: width)
                    for page in pages {
                        checkPage(
                            .homeOldTimer, screen: page.screen, anchor: page.anchor, page: "\(page.page), from the scene Home",
                            language: language, size: size, width: width
                        )
                    }
                }
            }
        }
    }

    /// English, and Chinese too in Roger's full check.
    private var otherPagesLanguages: [String] {
        Self.runsFullCheck ? ["en", "zh-Hans"] : ["en"]
    }

    // MARK: - Launching

    @MainActor
    private func launch(
        _ scenario: LaunchScenario.Scenario, screen: String, language: String, size: String, width: Width
    ) -> XCUIApplication {
        var launched = LaunchScenario(scenario, language: language, contentSize: size, appearance: .light, screen: screen)
        launched.extraArguments = arguments + (width.zoomed ? LaunchScenario.zoomedLayout : [])
        zoomed = width.zoomed
        return AppLaunch.launch(launched)
    }

    /// The hub's two tabs, launched straight onto Today.
    @MainActor
    private func checkTabs(language: String, size: Size, width: Width) {
        let name = "\(language), \(width.name), \(size.name)"
        let app = launch(.homeOldTimer, screen: "notebook", language: language, size: size.category, width: width)
        let today = AppLaunch.element(AccessibilityID.Notebook.card("figureAge"), in: app)
        if today.waitForExistence(timeout: AppLaunch.timeout) {
            picture(app, page: "notebook-today", language: language, size: size)
            check(app, sheet: AccessibilityID.Notebook.sheet, page: "Notebook, Today", name: name)
            let tab = AppLaunch.element(AccessibilityID.Notebook.tab("week"), in: app)
            if !tab.isHittable {
                // At the accessibility sizes the scene Home's tabs scroll with the page, which stands at its foot now: back up to them.
                let window: CGRect = app.frame
                let area = CGRect(x: window.minX, y: window.minY + window.height * 0.35, width: window.width, height: window.height * 0.6)
                ScrollIntoView.reveal(tab, in: app, area: area)
            }
            tab.tap()
            if AppLaunch.element(AccessibilityID.Notebook.week, in: app).waitForExistence(timeout: AppLaunch.timeout) {
                picture(app, page: "notebook-week", language: language, size: size)
                check(app, sheet: AccessibilityID.Notebook.sheet, page: "Notebook, Last 7 days", name: name)
            } else {
                XCTFail("\(name): the Last 7 days tab did not open")
            }
        } else {
            XCTFail("\(name): the Notebook did not open on Today with last night's card")
        }
        app.terminate()
    }

    /// One detail page: launched straight onto it and checked from its top to its foot, where "See the numbers" stands; then that is opened
    /// and what comes out of it is checked down to the new foot.
    @MainActor
    private func checkPage(
        _ scenario: LaunchScenario.Scenario, screen: String, anchor: String, page: String, language: String, size: Size,
        width: Width, picture pictureName: String? = nil
    ) {
        let name = "\(language), \(width.name), \(size.name)"
        let app = launch(scenario, screen: screen, language: language, size: size.category, width: width)
        if AppLaunch.element(anchor, in: app).waitForExistence(timeout: AppLaunch.timeout) {
            if let pictureName {
                picture(app, page: pictureName, language: language, size: size)
            }
            check(app, sheet: AccessibilityID.Detail.sheet, page: page, name: name)
            let numbers = AppLaunch.reveal(AccessibilityID.Detail.numbers, in: app)
            if numbers.exists, numbers.isHittable {
                numbers.tap()
                check(app, sheet: AccessibilityID.Detail.sheet, page: "\(page), the numbers", name: name)
            } else {
                XCTFail("\(name): the \(page) page does not end with \"See the numbers\"")
            }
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
        /// It holds other elements.
        let isGroup: Bool

        /// Whether its frame is checked: not a grouping with no words of its own (its frame is the union of what it holds, each
        /// part checked itself), and not a picture with neither words nor an identifier (decoration, such as a card's shadow,
        /// which reaches 19 pt past the card and so past the screen beside the cards that run 16 pt from its edges).
        var isMeasured: Bool {
            if isGroup, label.isEmpty { return false }
            if type == .image, label.isEmpty, identifier.isEmpty { return false }
            return true
        }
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
        var previous: [CGFloat]?
        for _ in 0...Self.maximumDrags {
            guard let elements = elements(of: identifier, in: app, page: page, name: name) else { return }
            report(elements, in: app, page: page, name: name, onScreenOnly: true, reported: &reported)
            let positions: [CGFloat] = elements.map { element in element.frame.minY }
            if let previous, Self.largestMove(from: previous, to: positions) < Self.stillDistance { return }
            previous = positions
            dragUp(app)
        }
        XCTFail("\(name): \(page) still moved after \(Self.maximumDrags) drags; its foot was not reached")
    }

    /// One measured drag: the page up a little over half the window, near the layout's right edge, held at the end so it does not
    /// coast on.
    @MainActor
    private func dragUp(_ app: XCUIApplication) {
        let window: CGRect = app.frame
        let box: ClosedRange<CGFloat> = layoutBox(in: window)
        let origin: XCUICoordinate = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let x: CGFloat = box.upperBound - 6
        let startY: CGFloat = window.maxY - 90
        let start: XCUICoordinate = origin.withOffset(CGVector(dx: x, dy: startY))
        let end: XCUICoordinate = origin.withOffset(CGVector(dx: x, dy: startY - window.height * 0.55))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.15)
        AppLaunch.settle(0.5)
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
            found.append(Seen(
                type: next.elementType, identifier: next.identifier, label: next.label, frame: next.frame,
                isGroup: !next.children.isEmpty
            ))
            pending.append(contentsOf: next.children.reversed())
        }
        return found
    }

    /// The page's top as a picture (`DV_FIT_SHOTS=1`), at the default size and AX5 only:
    /// `fit_<page>_<language>_<size>_<window width>pt`.
    @MainActor
    private func picture(_ app: XCUIApplication, page: String, language: String, size: Size) {
        guard Self.attachesPages, size.name == Self.standard.name || size.name == Self.largest.name else { return }
        AppLaunch.settle(1)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "fit_\(page)_\(language)_\(size.name)_\(Int(app.frame.width.rounded()))pt"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// The window's middle 320 points when the app is laid out 320 pt wide (or the whole window when it is narrower), else
    /// the whole window.
    private func layoutBox(in window: CGRect) -> ClosedRange<CGFloat> {
        guard zoomed else { return window.minX...window.maxX }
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
        for element in elements where element.isMeasured {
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
            // The window's width too: the main pass's and the Pro Max pass's "native" shots would share a name.
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "failure_notebookFit_" + [page, name, "\(Int(window.width.rounded()))pt"].joined(separator: "_")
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
