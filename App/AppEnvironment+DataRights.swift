import AppCore
import Foundation

/// 阶段 5 B 线：删除全部数据（设置页「删除全部数据」；裁定 R-P5-B11、B12）。断开 WHOOP 的两种方式在 `disconnectWhoop(mode:)`。
extension AppEnvironment {

    /// 删除这台手机上 Longroad 存的一切：库、App Group、Keychain、导出过的备份文件、通知、Live Activity、BG 请求，组件 reload；
    /// 然后内存状态回到首启（引导）。苹果健康、WHOOP 账户、App Store 的购买记录不动。某一步失败（Keychain 锁着）时已删的照样生效、
    /// 内存照样复位，错误抛给设置页；墓碑留着，下次启动续做。加密导出是另一个显式动作，这里不自动导出。
    func deleteAllData() async throws {
        // The beta builds' drawn-widget stopwatch, a file in the App Group container outside the erasure's steps (event kinds and
        // times only); nothing in the public build, which never writes it.
        DrawnFigure.clearWidgetStopwatch()
        // The widget card's close mark is in this app's own user defaults, which the erasure's steps do not reach. Forgotten before the
        // first of them, so that a deletion that fails or stops half way has forgotten it already; and once more where a deletion ends,
        // here or at a later launch (`resetAfterErasure`).
        WidgetOffer.isClosed = false
        do {
            try await erasure.perform(.deleteAllData)
        } catch {
            logger.error("删除全部数据没做完（下次启动续做）：\(String(describing: error), privacy: .public)")
            await resetAfterErasure()
            // 同一进程已回到引导：根视图据此告诉本人没删完（数据页的「没做完」提示会随设置页一起拆掉，看不到）。
            markErasureIncomplete()
            throw error
        }
        await resetAfterErasure()
    }
}
