import AppCore
import FocusSession
import Foundation
import os

/// 组件按钮与 Live Activity 按钮的 intent 在主 app 进程的执行体（`Shared/Intents/` 的 `ToggleFocusIntent`、`RateFocusIntent`
/// 在 app target 里调这里；widget target 不编译本文件）。
///
/// intent 可能把 app 从后台冷启动起来：组合根经 `AppEnvironment.shared()` 拿（与 BGTask 处理器同一入口，没有 UI 场景也能建），
/// 开始 / 结束会话前先补齐依赖 HealthKit 的一半（`prepareForIntent`）——会话快照要读日内桶、收尾成本要读心率桶。
/// 失败只记日志：intent 返回错误时系统会在组件上显示失败提示，而会话服务的失败（锁屏读不到、库忙）不是本人能处理的事。
@MainActor
enum FocusIntentHandler {
    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "focus-intent")

    static func toggle(buttonShowsEnd: Bool) async {
        do {
            let environment = try AppEnvironment.shared()
            await environment.prepareForIntent()
            let action = try await FocusToggle.perform(buttonShowsEnd: buttonShowsEnd, on: environment.focus, now: Date())
            logger.info("组件专注按钮（显示\(buttonShowsEnd ? "结束" : "开始", privacy: .public)）：\(String(describing: action), privacy: .public)")
        } catch {
            logger.error("组件专注按钮执行失败：\(String(describing: error), privacy: .public)")
        }
    }

    static func rate(_ value: Int) async {
        guard let rating = SelfRating(rawValue: value) else {
            logger.error("自评取值越界，丢弃：\(value, privacy: .public)")
            return
        }
        do {
            try await AppEnvironment.shared().focus.rate(rating)
        } catch AppCoreError.noSession {
            logger.notice("没有可评的会话（保留期已过，或会话还没结束）")
        } catch {
            logger.error("自评写入失败：\(String(describing: error), privacy: .public)")
        }
    }
}
