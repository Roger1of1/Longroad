import XCTest

/// The App Store screenshot set (`StoreScreenshots`; docs/release/app-store-submission.md, section 4). `tools/store-screenshots.sh`
/// runs only this test, once per App Store display size, with `TEST_RUNNER_DV_STORE_SCREENSHOTS=1` and the languages in
/// `TEST_RUNNER_DV_STORE_LANGUAGES`; in every other run it is skipped. It attaches a manifest of the shots it means to take,
/// then one screenshot per stop and language (`store_<stop>_<language>`); the script checks and files them.
final class StoreScreenshotTests: XCTestCase {

    @MainActor
    func testStoreSet() throws {
        try XCTSkipUnless(StoreScreenshots.isRequested, "App Store screenshots: run tools/store-screenshots.sh")
        continueAfterFailure = true
        let languages = StoreScreenshots.requestedLanguages
        guard languages.unknown.isEmpty else {
            XCTFail("DV_STORE_LANGUAGES names unknown languages: \(languages.unknown.joined(separator: ", "))")
            return
        }
        let manifest = XCTAttachment(string: StoreScreenshots.manifest(for: languages.known))
        manifest.name = StoreScreenshots.manifestName
        manifest.lifetime = .keepAlways
        add(manifest)
        for language in languages.known {
            for stop in StoreScreenshots.stops {
                let name: String = StoreScreenshots.attachmentName(stop, language)
                captureStop(stop, scenario: StoreScreenshots.scenario(for: stop, language: language), name: name) { app in
                    StoreScreenshots.assertStoreSafe(app, name)
                }
            }
        }
    }
}
