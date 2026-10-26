import XCTest

/// 截图巡览（阶段 6 Task 13）：每个组合（`ScreenshotTour.variants`）× 每一站（`ScreenshotTour.selectedStops`，缺省全部）启动一次、走到锚点、截一张图留作附件
///（`<屏>_<语言>_<深浅>_<字号>`，`.keepAlways`）。不判定画面，只在某一站打不开（锚点等不到、要点的行找不到）或点了没生效（`vanishes` 点完还在）时记失败，其余站照跑。
/// 附件在结果包里：`tools/mac-close-out.sh --ui-tests` 导出到 `/tmp/longroad-close-out/screenshots`。
final class ScreenshotTourTests: XCTestCase {

    @MainActor
    func testTour() {
        continueAfterFailure = true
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
        let name = stop.name + "_" + variant.suffix(for: stop)
        let app = AppLaunch.launch(variant.scenario(for: stop))
        defer { app.terminate() }
        if !stop.taps.isEmpty || stop.reveal != nil, !AppLaunch.element(stop.tapRoot, in: app).waitForExistence(timeout: AppLaunch.timeout) {
            XCTFail("\(name)：没打开（等不到 \(stop.tapRoot)）")
            return
        }
        for identifier in stop.taps {
            let row = AppLaunch.reveal(identifier, in: app)
            guard row.exists, row.isHittable else {
                XCTFail("\(name)：找不到要点的行 \(identifier)")
                return
            }
            row.tap()
        }
        if let vanishes = stop.vanishes, !AppLaunch.waitForDisappearance(of: AppLaunch.element(vanishes, in: app)) {
            XCTFail("\(name)：点了没生效（\(vanishes) 还在）")
            return
        }
        if let reveal = stop.reveal, !AppLaunch.reveal(reveal, in: app).exists {
            XCTFail("\(name)：滑不到 \(reveal)")
            return
        }
        guard AppLaunch.element(stop.anchor, in: app).waitForExistence(timeout: AppLaunch.timeout) else {
            XCTFail("\(name)：没打开（等不到 \(stop.anchor)）")
            return
        }
        AppLaunch.settle()
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
