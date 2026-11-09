import AppCore
import FocusSession
import Foundation
import os

/// 专注 intent 在主 app 进程里的唯一入口：组件按钮与 Live Activity（`Shared/Intents/` 的 `ToggleFocusIntent`、`RateFocusIntent`、
/// `RateSegmentIntent`，源文件编进两个 target、只在 app target 调这里，widget target 不编译本文件）与三条 App Shortcut
///（`StartReadingFocusIntent`、`StartExerciseFocusIntent`、`EndFocusIntent`）。
///
/// 逻辑都在 `AppCore.FocusIntentExecution`（有测试）：开始、结束、切换之前先 `prepareForIntent`（后台冷启动时补齐依赖 HealthKit
/// 的一半），组件按钮保留「按按钮上显示的动作执行」（`FocusToggle`），快捷指令按种类开始、回一句话。这里只剩三件事：
/// 经 `AppEnvironment.shared()` 拿组合根（与 BGTask 处理器同一入口，没有 UI 场景也能建）、记日志、把失败交给系统。
///
/// 失败的出口按调用方分：组件与 Live Activity 的按钮只记日志（intent 抛错时系统在组件上显示失败提示，而会话服务的失败——锁屏读不到、
/// 库忙——不是本人能处理的事）；快捷指令拿不到组合根时抛 `FocusIntentError.appUnavailable`，Siri 如实说一句，其余错误原样抛出。
///
/// Home in front (8 November 2026): a session started, ended or rated here (Siri, Shortcuts, the Action button, the widget, the
/// Live Activity) tells Home at once (`refreshHome()`), which otherwise read the session only at its next minute's reload: for up
/// to 60 s Home still said "Start focus" while the Live Activity showed the session, or the reverse after "End focus".
@MainActor
enum FocusIntentHandler {
    private static let logger = Logger(subsystem: "com.longroad.app", category: "focus-intent")

    // MARK: - 组件按钮与 Live Activity

    static func toggle(buttonShowsEnd: Bool) async {
        // 阶段 5 R-P5-B6：锁定（或删除进行中）时不开新的会话；结束照常。组件按钮不回话，原因只记不分。
        if !buttonShowsEnd, await startRefusal() != nil {
            logger.notice("权益锁定或删除进行中，组件的开始专注不执行")
            return
        }
        do {
            let action = try await execution().toggle(buttonShowsEnd: buttonShowsEnd)
            logger.info("组件专注按钮（显示\(buttonShowsEnd ? "结束" : "开始", privacy: .public)）：\(String(describing: action), privacy: .public)")
            await refreshHome()
        } catch {
            logger.error("组件专注按钮执行失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// Live Activity 收尾的自评（`RateFocusIntent`）：只写按钮上那一场。A missing session (a button from a build before the
    /// parameter) or one that does not parse reaches the execution as nil and is dropped, never guessed.
    static func rate(_ value: Int, sessionID: String?) async {
        do {
            switch try await execution().rate(value, sessionID: sessionID.flatMap(UUID.init(uuidString:))) {
            case .rated:
                await refreshHome()
            case .invalidValue:
                logger.error("自评取值越界，丢弃：\(value, privacy: .public)")
            case .noSession:
                logger.notice("No session to rate: the button names none or not the current one (a newer session, retention over), or it has not ended")
            case .noSegment:
                logger.error("会话结束的自评不该走到读段解析，忽略")
            }
        } catch {
            logger.error("自评写入失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// Live Activity 走动段的分段自评（`RateSegmentIntent`，阶段 6 裁定 R-P6-11）：会话号与刚结束读段的终点经
    /// `SegmentRatingTarget` 解析成读段序号，交实验单元服务（首击为准）。锁定时照样执行（R-P6-9：进行中的会话可自评）。
    /// 会话号解不开、会话已换、终点对不上都丢弃、只记日志——不猜读段（读段号错一位会把自评写进别的实验单元）。
    static func rateSegment(sessionID: String, readingEnd: Date, rating value: Int) async {
        guard let id = UUID(uuidString: sessionID) else {
            logger.error("分段自评的会话号解不开，丢弃")
            return
        }
        do {
            switch try await execution().rateSegment(sessionID: id, readingEnd: readingEnd, rating: value) {
            case .rated:
                break
            case .invalidValue:
                logger.error("分段自评取值越界，丢弃：\(value, privacy: .public)")
            case .noSession:
                logger.notice("分段自评的会话已不是当前会话（保留期已过或已换场），丢弃")
            case .noSegment:
                logger.notice("分段自评的读段终点对不上当前会话的任何读段，丢弃")
            }
        } catch {
            logger.error("分段自评写入失败：\(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - 快捷指令（返回给 Siri 的话）

    static func start(_ kind: FocusKind) async throws -> String {
        // 锁定时让 Siri 说「打开 Longroad 解锁」（打开就是锁定叠层与付费墙）；删除全部数据还没做完时说「现在打不开」。
        if let refusal = await startRefusal() { throw refusal }
        let reply: FocusIntentReply = try await execution(forShortcut: true).start(kind)
        await refreshHome()
        return reply.text(AppLanguage.current)
    }

    static func end() async throws -> String {
        let reply: FocusIntentReply = try await execution(forShortcut: true).end()
        await refreshHome()
        return reply.text(AppLanguage.current)
    }

    // MARK: - 私有

    /// With the app in front, Home re-reads the session and the snapshot now (`sceneRefreshed()`, type doc). In the background
    /// nothing is on screen: the next foreground load reads them.
    private static func refreshHome() async {
        guard let environment = try? await AppEnvironment.shared(), environment.foreground.isActive else { return }
        environment.sceneRefreshed()
    }

    /// 不许开新会话的原因：权益没放行 → `.locked`；放行了却还不许（删除在做）→ `.appUnavailable`；许开 → nil。
    /// 组合根拿不到时返回 nil，交给执行入口按原样报错。
    private static func startRefusal() async -> FocusIntentError? {
        guard let environment = try? await AppEnvironment.shared() else { return nil }
        if await environment.allowsNewFocusSessions() { return nil }
        return await environment.entitlementAdmitsPipelines() ? .appUnavailable : .locked
    }

    /// 组合根 → 执行入口。准备 = `prepareForIntent`（不申请权限、不结算、不刷新场景；前台正在等授权页时先等它）。
    private static func execution(forShortcut: Bool = false) async throws -> FocusIntentExecution<FocusSessionService> {
        let environment: AppEnvironment
        do {
            environment = try await AppEnvironment.shared()
        } catch {
            logger.error("专注 intent 拿不到组合根：\(String(describing: error), privacy: .public)")
            if forShortcut { throw FocusIntentError.appUnavailable }
            throw error
        }
        // 分段自评直达实验单元服务（actor，Sendable）：先取出来，闭包里不碰组合根的主线程成员。
        let experiments = environment.experiments
        return FocusIntentExecution(
            focus: environment.focus,
            prepare: { await environment.prepareForIntent() },
            now: environment.now,
            segmentRated: { sessionID, readingIndex, rating, at in
                await experiments.segmentRated(sessionID: sessionID, readingIndex: readingIndex, rating: rating, at: at)
            }
        )
    }
}
