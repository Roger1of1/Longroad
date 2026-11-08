import XCTest

/// 截图巡览（阶段 6 Task 13）：每个组合（`ScreenshotTour.variants`）× 每一站（`ScreenshotTour.selectedStops`，缺省全部）启动一次、走到锚点、截一张图留作附件
///（`<屏>_<语言>_<深浅>_<字号>`，`.keepAlways`）。不判定画面，只在某一站打不开（锚点等不到、要点的行找不到）或点了没生效（`vanishes` 点完还在）时记失败，其余站照跑。
/// The attachments are in the result bundle: `tools/mac-close-out.sh --ui-tests` exports them to the round's log folder
/// (`~/longroad-close-out-logs/<round>/screenshots`).
/// Opening a stop and keeping its screenshot is `captureStop` (`Support/StopCapture.swift`), shared with the App Store set
/// (`StoreScreenshotTests`).
final class ScreenshotTourTests: XCTestCase {

    @MainActor
    func testTour() {
        continueAfterFailure = true
        // Over a hundred stops take far longer than the 10 minutes Xcode Cloud allows a test when it runs with test timeouts on
        // (Xcode Cloud build 6, 1 November 2026); a stop that hangs still fails at its own anchor wait.
        executionTimeAllowance = 60 * 60
        for variant in ScreenshotTour.variants {
            for stop in ScreenshotTour.selectedStops where variant.includes(stop) {
                capture(stop, variant: variant)
            }
        }
        for extra in ScreenshotTour.darkExtras {
            capture(extra.stop, variant: extra.variant)
        }
    }

    @MainActor
    private func capture(_ stop: ScreenshotTour.Stop, variant: ScreenshotTour.Variant) {
        captureStop(stop, scenario: variant.scenario(for: stop), name: stop.name + "_" + variant.suffix(for: stop))
    }
}
