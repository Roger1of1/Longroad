import Foundation
import os
import SceneEngine
import Storage

/// `getTimeline` 的读库编排（阶段 3 计划 Task 14 核心规则「标记比对 → 只读 → entries → policy」）。依赖全部注入，测试不碰 App Group。
///
/// 顺序与分支：
/// 0. 权益（阶段 5 B 线 R-P5-B6，`EntitlementAccess`）：锁定 → 一条锁定条目（`isLocked`），不打开库；a plan that does not renew → 下面算出的时间线截到它结束（`EntitlementAccess.until`）。
/// 1. 标记比对（`SceneWidgetStoreGate`）。不是 `.ready` 就**不打开容器**——SwiftData 打开旧库会自行推断迁移（承接清单第 10 条），
///    标记缺失给「打开 Longroad」，版本不符给「打开 Longroad 完成更新」. A marker that is there but cannot be read (before the first
///    unlock after a restart; 23 November 2026) is the store not readable yet: asked again in 30 minutes.
/// 2. 只读打开；打开时仍抛 `needsMigrationByApp`（标记在比对后被改）同样按版本不符，其它错误按暂时打不开、30 分钟后再要。
/// 3. 读最新快照与进行中的会话行。会话行读失败不影响画面（按没有会话；按钮显示「开始」，本人点了由 app 侧按真实状态处理）。
/// 4. 没有快照 → 「打开 Longroad」（有进行中的会话时改为线稿 + 会话姿态，`SceneWidgetPlanner.sessionWithoutSceneTimeline`）；载荷经 `SceneSnapshotCodec` 解不开（app 已更新、还没打开过）→ 「完成更新」。
///    **只用 `SceneSnapshotCodec` 解**：日期口径 secondsSince1970、键序 sortedKeys，自己 `JSONDecoder()` 会静默解错。
/// 5. `SceneWidgetPlanner.timeline` 展开（带上设置里的「隐藏年龄行」，`AgeLinePreference`）。
/// 6. WG-1 (1 November 2026): the snapshot row's cycle gives the fresh-picture window (`freshPictureSince`, `FreshPictureMark`),
///    which sets the entries' Smart Stack relevance only (`SceneWidgetTimeline.relevances`); the entries are those of step 5.
///
/// 内存（规格 11.6 < 15 MB）：只读一行快照、一行会话，不缓存、不解码历史行；容器随本次调用释放。
public struct SceneWidgetLoader: Sendable {
    private let gate: @Sendable () -> SceneWidgetStoreGate
    private let open: @Sendable () async throws -> any SceneWidgetSource
    private let ageLineFlag: @Sendable () -> Date?
    private let hidesAgeLine: @Sendable () -> Bool
    private let access: @Sendable () -> EntitlementAccess?
    private let freshPictureSince: @Sendable (_ cycleID: String, _ now: Date) -> Date?
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app.widget", category: "timeline")

    /// - `access`：主 app 最近一次判定的权益（阶段 5 B 线 R-P5-B6，`EntitlementAccess.load`）；nil = 没判定过，按没锁。
    /// - `freshPictureSince` (WG-1): when the widget first drew the snapshot row's cycle (`FreshPictureMark.since(cycleID:now:in:)`
    ///   on the App Group); nil = no fresh-picture window. Only the entries' Smart Stack relevance reads it. Default: never.
    public init(
        gate: @escaping @Sendable () -> SceneWidgetStoreGate,
        open: @escaping @Sendable () async throws -> any SceneWidgetSource,
        ageLineFlag: @escaping @Sendable () -> Date?,
        hidesAgeLine: @escaping @Sendable () -> Bool = { false },
        access: @escaping @Sendable () -> EntitlementAccess? = { nil },
        freshPictureSince: @escaping @Sendable (_ cycleID: String, _ now: Date) -> Date? = { _, _ in nil },
        now: @escaping @Sendable () -> Date,
        calendar: Calendar
    ) {
        self.gate = gate
        self.open = open
        self.ageLineFlag = ageLineFlag
        self.hidesAgeLine = hidesAgeLine
        self.access = access
        self.freshPictureSince = freshPictureSince
        self.now = now
        self.calendar = calendar
    }

    /// 权益锁定时不打开库，只给锁定条目；a plan that does not renew cuts the timeline at its end（阶段 5 B 线 R-P5-B6）。
    /// Within a `widgetTimeline` signpost interval (research BG-1, `WidgetSignposts`).
    public func timeline() async -> SceneWidgetTimeline {
        let signposter = WidgetSignposts.widget
        let interval = signposter.beginInterval("widgetTimeline", id: signposter.makeSignpostID())
        defer { signposter.endInterval("widgetTimeline", interval) }
        let at = now()
        let access = self.access()
        if access?.isLocked(at: at) == true {
            return .locked(at: at)
        }
        return await unlockedTimeline(at: at).capped(by: access)
    }

    private func unlockedTimeline(at: Date) async -> SceneWidgetTimeline {
        switch gate() {
        case .ready:
            break
        case .missing:
            return .placeholder(.noScene, at: at)
        case .mismatch:
            return .placeholder(.needsAppUpdate, at: at)
        case .unreadable:
            logger.notice("schema marker not readable yet (before the first unlock?): asking again later")
            return unavailable(at: at)
        }

        let source: any SceneWidgetSource
        do {
            source = try await open()
        } catch VitalsSchemaError.needsMigrationByApp {
            return .placeholder(.needsAppUpdate, at: at)
        } catch {
            logger.error("只读容器打不开，稍后再试：\(String(describing: error), privacy: .public)")
            return unavailable(at: at)
        }

        let row: SceneSnapshotSnapshot?
        do {
            row = try await source.latestSceneSnapshot()
        } catch {
            logger.error("场景快照读取失败，稍后再试：\(String(describing: error), privacy: .public)")
            return unavailable(at: at)
        }
        guard let row else {
            // 还没结算过就开了专注：线稿，但小人跟着会话坐下读书 / 起跑，按钮给「结束」。
            if let focus = await activeFocus(in: source) {
                return SceneWidgetPlanner.sessionWithoutSceneTimeline(focus: focus, now: at)
            }
            return .placeholder(.noScene, at: at)
        }
        let snapshot: SceneSnapshot
        do {
            snapshot = try SceneSnapshotCodec.decode(row.payload)
        } catch {
            logger.notice("场景快照解不开（多半是 app 已更新、还没打开过）：\(String(describing: error), privacy: .public)")
            return .placeholder(.needsAppUpdate, at: at)
        }

        let timeline = SceneWidgetPlanner.timeline(
            snapshot: snapshot,
            focus: await activeFocus(in: source),
            ageLineFlagUntil: ageLineFlag(),
            hidesAgeLine: hidesAgeLine(),
            now: at,
            calendar: calendar
        )
        return timeline.withFreshPicture(freshPictureSince(row.cycleID, at).map(FreshPictureMark.window(since:)))
    }

    private func activeFocus(in source: any SceneWidgetSource) async -> SceneWidgetFocus? {
        do {
            return try await source.activeFocusSession().flatMap(SceneWidgetFocus.init)
        } catch {
            logger.error("会话行读取失败，按没有会话画按钮：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private func unavailable(at date: Date) -> SceneWidgetTimeline {
        .placeholder(.unavailable, at: date, policy: .after(date.addingTimeInterval(WidgetCoreConstants.unavailableRetryInterval)))
    }
}
