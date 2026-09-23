import AppCore
import FocusSession
import Foundation
import os

/// 三条专注快捷指令共用的执行（规格 10.5「开始」表第四行：App Shortcut「开始读书专注」「开始运动专注」「结束专注」）。
/// intent 在主 app 进程里执行，经组合根拿会话服务——与 app 屏、组件按钮走同一个 `FocusSessionService`（会话操作在那里串行）。
@MainActor
enum FocusIntentRunner {
    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "intents")

    /// 开始；已在专注中不再开第二场，只如实说一句。返回给 Siri 的话。
    static func start(_ kind: FocusKind) async throws -> String {
        let environment = try environmentOrThrow()
        do {
            _ = try await environment.focus.start(kind: kind)
            return kind == .reading ? "开始读书专注" : "开始运动专注"
        } catch AppCoreError.sessionAlreadyActive {
            return "已经在专注中"
        }
    }

    /// 结束；返回成本句（规格 10.5：一次性出现的那句话），没有进行中的会话如实说。
    static func end() async throws -> String {
        let environment = try environmentOrThrow()
        guard let ended = try await environment.focus.end(reason: .user) else {
            return "现在没有在专注"
        }
        let sentence = FocusCostCalculator.sentence(ended.cost)
        return sentence.isEmpty ? "专注结束" : "专注结束。\(sentence)"
    }

    private static func environmentOrThrow() throws -> AppEnvironment {
        do {
            return try AppEnvironment.shared()
        } catch {
            logger.error("快捷指令拿不到组合根：\(String(describing: error), privacy: .public)")
            throw FocusIntentError.appUnavailable
        }
    }
}
