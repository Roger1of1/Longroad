#if DEBUG
import AppCore
import FocusSession
import Foundation

/// UI 测试的 Live Activity（裁定 R-P6-17）：不起真活动（XCUITest 里看不到也用不着），会话照常开、结束。
struct NoopLiveActivityPresenter: LiveActivityPresenting {
    func start(sessionID: UUID, content: LiveActivityContent) async throws {}
    func update(sessionID: UUID, content: LiveActivityContent) async {}
    func end(sessionID: UUID, content: LiveActivityContent, retention: TimeInterval) async {}
    func endAll(except sessionID: UUID?) async {}
}
#endif
