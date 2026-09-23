import Foundation
import Storage

/// 组件读库的两个入口（规格 11.6：`getTimeline` 只读场景快照最新一行与进行中的会话行）。
/// 生产是 `Storage.ReadOnlyVitalsStore`（下面的扩展）；测试注入假对象，断言「标记不符时根本不打开容器」。
public protocol SceneWidgetSource: Sendable {
    func latestSceneSnapshot() async throws -> SceneSnapshotSnapshot?
    func activeFocusSession() async throws -> FocusSessionSnapshot?
}

extension ReadOnlyVitalsStore: SceneWidgetSource {}
