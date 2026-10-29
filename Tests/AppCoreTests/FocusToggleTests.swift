import FocusSession
import Foundation
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 组件按钮 `ToggleFocusIntent` 在 app 进程的决策与执行（阶段 3 计划 Task 14 测试清单后两条）。
@Suite("组件专注按钮", .serialized)
struct FocusToggleTests {

    /// 记录调用的假会话服务。
    actor FakeFocus: FocusSessionControlling {
        enum Call: Equatable {
            case start(FocusKind?, WidgetReloadRoute)
            case end(EndReason, WidgetReloadRoute)
            case rate(Int, UUID?)
            case refresh
        }

        var session: FocusSessionState?
        var startError: AppCoreError?
        private(set) var calls: [Call] = []

        init(session: FocusSessionState? = nil, startError: AppCoreError? = nil) {
            self.session = session
            self.startError = startError
        }

        func currentSession() async throws -> FocusSessionState? { session }

        func start(kind: FocusKind?, rhythm: Rhythm?, route: WidgetReloadRoute) async throws -> FocusSessionState {
            calls.append(.start(kind, route))
            if let startError { throw startError }
            let started = FocusToggleTests.session(start: Fixture.at(day: 0, hour: 10))
            session = started
            return started
        }

        func end(reason: EndReason, route: WidgetReloadRoute) async throws -> (state: FocusSessionState, cost: FocusCost)? {
            calls.append(.end(reason, route))
            return nil
        }

        func rate(_ rating: SelfRating, sessionID: UUID?) async throws {
            calls.append(.rate(rating.rawValue, sessionID))
        }

        func refreshWidgetForButton() async {
            calls.append(.refresh)
        }
    }

    static func session(start: Date, ended: Bool = false) -> FocusSessionState {
        var state = FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .steady, rhythm: Rhythm.standard(for: .steady), id: UUID()
        )
        if ended { state.end = start.addingTimeInterval(1_800); state.endReason = .user }
        return state
    }

    // MARK: - 决策表

    @Test("决策表：按钮显示什么就做什么，状态已变则只刷新")
    func decisionTable() {
        let start = Fixture.at(day: 0, hour: 10)
        let active = Self.session(start: start)
        let ended = Self.session(start: start, ended: true)
        let now = start.addingTimeInterval(600)
        let pastTimeout = active.timeoutDate.addingTimeInterval(60)

        // 按钮显示「开始」
        #expect(FocusToggle.action(buttonShowsEnd: false, current: nil, now: now) == .start)
        #expect(FocusToggle.action(buttonShowsEnd: false, current: ended, now: now) == .start)
        #expect(FocusToggle.action(buttonShowsEnd: false, current: active, now: pastTimeout) == .start, "过兜底的旧会话由 start 先收尾")
        #expect(FocusToggle.action(buttonShowsEnd: false, current: active, now: now) == .none)
        // 按钮显示「结束」
        #expect(FocusToggle.action(buttonShowsEnd: true, current: active, now: now) == .end)
        #expect(FocusToggle.action(buttonShowsEnd: true, current: active, now: pastTimeout) == .end)
        #expect(FocusToggle.action(buttonShowsEnd: true, current: ended, now: now) == .none, "运动会话已被自动收尾：不替本人开新会话")
        #expect(FocusToggle.action(buttonShowsEnd: true, current: nil, now: now) == .none)
    }

    @Test("ToggleFocusIntent 在无会话时开始、有会话时结束（假会话服务；reload 走组件按钮路径）")
    func toggleStartsThenEnds() async throws {
        let focus = FakeFocus()
        let now = Fixture.at(day: 0, hour: 10)

        #expect(try await FocusToggle.perform(buttonShowsEnd: false, on: focus, now: now) == .start)
        #expect(await focus.calls == [.start(nil, .widgetButton)], "kind nil：识别为运动则运动会话，否则读书（规格 10.5）")

        #expect(try await FocusToggle.perform(buttonShowsEnd: true, on: focus, now: now.addingTimeInterval(600)) == .end)
        #expect(await focus.calls.last == .end(.user, .widgetButton))
    }

    @Test("状态已变：只刷新组件，不开不关；并发开始撞上已有会话同样只刷新")
    func staleButtonOnlyRefreshes() async throws {
        let now = Fixture.at(day: 0, hour: 10)
        let idle = FakeFocus()
        #expect(try await FocusToggle.perform(buttonShowsEnd: true, on: idle, now: now) == .none)
        #expect(await idle.calls == [.refresh])

        let racing = FakeFocus(startError: .sessionAlreadyActive)
        #expect(try await FocusToggle.perform(buttonShowsEnd: false, on: racing, now: now) == .none)
        #expect(await racing.calls == [.start(nil, .widgetButton), .refresh])
    }

    // MARK: - 真服务：预算

    @Test("intent 触发的 reload 不进预算计数：开始、结束都显式 reload，但 ReloadBudget 当日计数不变")
    func intentReloadsBypassBudget() async throws {
        let harness = try await FocusSessionServiceTests.Harness()
        let budget = harness.scene.budget

        #expect(try await FocusToggle.perform(buttonShowsEnd: false, on: harness.service, now: harness.scene.clock.now) == .start)
        #expect(await harness.scene.reloader.reloadCount == 1, "显式 reload 一次，组件立刻换成会话画面")
        #expect(await budget.totalToday() == 0, "按钮 intent 的刷新不计预算（规格 10.6）")

        harness.scene.clock.advance(by: 20 * 60)
        #expect(try await FocusToggle.perform(buttonShowsEnd: true, on: harness.service, now: harness.scene.clock.now) == .end)
        #expect(await harness.scene.reloader.reloadCount == 2)
        #expect(await budget.totalToday() == 0)

        let reasons = try await harness.scene.store.events(kind: AppCoreConstants.Events.sceneReloadKind)
            .map { try JSONDecoder().decode(SceneReloadEvent.self, from: $0.detail).reason }
        #expect(reasons == ["sessionStart.widgetButton", "sessionEnd.widgetButton"])

        // 对照：app 屏 / 快捷指令的开始照常计数。
        harness.scene.clock.advance(by: 60)
        _ = try await harness.service.start(kind: .reading)
        #expect(await budget.countsToday()[.sessionStart] == 1)
    }

    @Test("按钮落后于真实状态：按真实会话重写快照并不计预算地 reload")
    func staleButtonRewritesSnapshot() async throws {
        let harness = try await FocusSessionServiceTests.Harness()
        _ = try await harness.service.start(kind: .reading)
        let countedBefore = await harness.scene.budget.totalToday()
        let reloadsBefore = await harness.scene.reloader.reloadCount

        #expect(try await FocusToggle.perform(buttonShowsEnd: false, on: harness.service, now: harness.scene.clock.now) == .none)

        #expect(await harness.scene.reloader.reloadCount == reloadsBefore + 1)
        #expect(await harness.scene.budget.totalToday() == countedBefore)
        let (row, snapshot) = try await harness.scene.latestSnapshot()
        #expect(row.reason == "session")
        #expect(!snapshot.postureTimeline.isEmpty, "会话进行中：快照带姿态时刻表")
        #expect(try await harness.service.currentSession()?.isEnded == false, "没有开第二场、也没有结束")
    }
}
