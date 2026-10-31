import XCTest

/// The App Store screenshot set (docs/release/app-store-submission.md, section 4), taken by `StoreScreenshotTests` when
/// `tools/store-screenshots.sh` asks for it: a few stops that sell the app, in the order they appear on the product page.
///
/// Every stop runs as the public App Store build (`-DVPublicBuild`: Apple Watch only, no WHOOP) in the light appearance at the
/// default text size, with the storefront's region formats (`-AppleLocale`). Home and its pages run in unlocked scenarios and
/// the onboarding page comes before any purchase step, so no paywall, trial or price is on screen (guideline 2.3.7);
/// `assertStoreSafe` checks every screen for them and for WHOOP before the shot. The data is the UI tests' synthetic sample
/// (`UITestReadouts`; guideline 2.3.9).
///
/// Not in the set: the Live Activity and the Home Screen widget. The UI-test composition draws no Live Activity
/// (`NoopLiveActivityPresenter`) and keeps its data out of the App Group the widget reads, and both live outside the app, where
/// these tests cannot place them reliably. The focus stop shows the session on Home instead.
enum StoreScreenshots {

    typealias Stop = ScreenshotTour.Stop

    /// A store language: the app's language for the launch (the raw value, as in `DV_STORE_LANGUAGES`), the storefront's region
    /// formats and the App Store Connect locale whose folder the shots go to (`docs/store-screenshots/<locale>/`).
    enum Language: String, CaseIterable {
        case en
        case zhHans = "zh-Hans"

        var storeLocale: String {
            switch self {
            case .en: "en-US"
            case .zhHans: "zh-Hans"
            }
        }

        var appleLocale: String {
            switch self {
            case .en: "en_US"
            case .zhHans: "zh_CN"
            }
        }
    }

    /// The set in product-page order (the first three can show in search results). Each name starts with its place, so the
    /// files sort in that order. Up to 10 per display size; keep it to stops the tour already covers.
    static let stops: [Stop] = [
        // A calm day: a gentle slope under the sun, and the verdict.
        Stop(name: "01-home", scenario: .homeCalibrated, anchor: AccessibilityID.Scene.summary),
        // A day to take it easy: a steep slope in the rain.
        Stop(name: "02-steep-rain", scenario: .homeSteepRain, anchor: AccessibilityID.Scene.summary),
        // The numbers behind the picture: Notes open under the verdict.
        Stop(name: "03-notes", scenario: .homeCalibrated, screen: "homeMore", anchor: AccessibilityID.Scene.bodyAgeReveal),
        // The slope's page: last night's heart rate variability against the usual range, and the last 28 nights.
        Stop(name: "04-slope", scenario: .homeCalibrated, screen: "detailSlope", anchor: AccessibilityID.Detail.page("slope")),
        // Body age, shown (it stays hidden until tapped), with its 12-week chart.
        Stop(
            name: "05-body-age", scenario: .homeCalibrated, screen: "detailBodyAge", taps: [AccessibilityID.Detail.bodyAgeShow],
            tapRoot: AccessibilityID.Detail.bodyAgeShow, anchor: AccessibilityID.Detail.bodyAgeHide
        ),
        // A focus session running on Home, with its walk breaks.
        Stop(name: "06-focus", scenario: .homeCalibrated, screen: "focus", anchor: AccessibilityID.Focus.panel),
        // The first onboarding page: the picture explained.
        Stop(
            name: "07-the-picture", scenario: .fresh, screen: "onboarding", step: "tour",
            anchor: AccessibilityID.Onboarding.step("tour")
        ),
        // Methods and disclaimer: how the app reads the data and what it cannot tell.
        Stop(name: "08-methods", scenario: .unlockedWithHistory, screen: "methods", anchor: AccessibilityID.Methods.screen),
    ]

    /// The default text size ("Large"), set on every launch so that a simulator left at another size cannot change the shots.
    static let defaultContentSize = "UICTContentSizeCategoryL"

    /// The name of the text attachment that lists every shot the test means to take (`manifest(for:)`).
    static let manifestName = "store-manifest"

    /// Set by `tools/store-screenshots.sh` (`TEST_RUNNER_DV_STORE_SCREENSHOTS=1`); without it the store test is skipped, so the
    /// close-out round, which runs every UI test, does not take the set.
    static var isRequested: Bool {
        ProcessInfo.processInfo.environment["DV_STORE_SCREENSHOTS"] == "1"
    }

    /// `DV_STORE_LANGUAGES` (comma-separated raw values such as `en,zh-Hans`; English when unset or empty) as languages in that
    /// order without repeats, and the names it does not know (the test fails on those rather than skipping them).
    static var requestedLanguages: (known: [Language], unknown: [String]) {
        let raw: String = ProcessInfo.processInfo.environment["DV_STORE_LANGUAGES"] ?? ""
        let names: [String] = raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !names.isEmpty else { return (known: [.en], unknown: []) }
        var known: [Language] = []
        var unknown: [String] = []
        for name in names {
            if let language = Language(rawValue: name) {
                if !known.contains(language) { known.append(language) }
            } else {
                unknown.append(name)
            }
        }
        return (known: known, unknown: unknown)
    }

    /// The attachment name of one shot: `store_<stop>_<language>`.
    static func attachmentName(_ stop: Stop, _ language: Language) -> String {
        "store_" + stop.name + "_" + language.rawValue
    }

    /// One line per shot, `<attachment name>\t<App Store locale>\t<stop>`, under a header line; `tools/store-screenshots.py collect`
    /// reads it, so a shot that never arrives fails the run.
    static func manifest(for languages: [Language]) -> String {
        var lines: [String] = ["# Longroad store screenshots v1"]
        for language in languages {
            for stop in stops {
                lines.append([attachmentName(stop, language), language.storeLocale, stop.name].joined(separator: "\t"))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The launch of one stop: the public build, light, the default text size, the language and its region formats.
    static func scenario(for stop: Stop, language: Language) -> LaunchScenario {
        var scenario = LaunchScenario(
            stop.scenario, language: language.rawValue, contentSize: defaultContentSize, appearance: .light,
            screen: stop.screen, step: stop.step, whoopConnect: stop.whoopConnect
        )
        scenario.extraArguments = LaunchScenario.publicBuildArguments + ["-AppleLocale", language.appleLocale] + stop.arguments
        return scenario
    }

    /// Fails when the screen names WHOOP (the public build must not; guideline 2.3.1(a)) or shows a trial or a price (guideline
    /// 2.3.7). Reads the whole accessibility tree once. In the string catalog the trial words appear only on the paywall, the
    /// lock card, the trial step, the purchase page and the trial-ending link (checked on 31 October 2026).
    @MainActor
    static func assertStoreSafe(_ app: XCUIApplication, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let tree: String = AppLaunch.accessibilityTree(of: app)
        AppLaunch.assertNoWords(["WHOOP"], in: tree, name, file: file, line: line)
        AppLaunch.assertNoWords(["trial", "试用"], in: tree.lowercased(), name, file: file, line: line)
        XCTAssertNil(tree.range(of: #"[$¥€£] ?[0-9]"#, options: .regularExpression), "\(name): a price on screen", file: file, line: line)
    }
}
