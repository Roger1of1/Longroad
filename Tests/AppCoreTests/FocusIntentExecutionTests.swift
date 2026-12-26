import Experiment
import FocusSession
import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// 专注 intent 的唯一执行入口：组件按钮 / Live Activity 的切换与自评、Live Activity 走动段的分段自评，三条快捷指令的开始与结束。
@Suite("专注 intent 的执行入口", .serialized)
struct FocusIntentExecutionTests {

    /// 冷启动准备与会话服务调用记在同一条流水里，看先后。
    actor Log {
        private(set) var entries: [String] = []
        func append(_ entry: String) { entries.append(entry) }
    }

    /// 包一层 FocusToggleTests 的假会话服务，把每次调用也记进流水。
    struct LoggingFocus: FocusSessionControlling {
        let inner: FocusToggleTests.FakeFocus
        let log: Log

        func currentSession() async throws -> FocusSessionState? {
            await log.append("currentSession")
            return try await inner.currentSession()
        }
        func start(kind: FocusKind?, rhythm: Rhythm?, route: WidgetReloadRoute) async throws -> FocusSessionState {
            await log.append("start")
            return try await inner.start(kind: kind, rhythm: rhythm, route: route)
        }
        func end(reason: EndReason, route: WidgetReloadRoute) async throws -> (state: FocusSessionState, cost: FocusCost)? {
            await log.append("end")
            return try await inner.end(reason: reason, route: route)
        }
        func rate(_ rating: SelfRating, sessionID: UUID) async throws {
            await log.append("rate")
            try await inner.rate(rating, sessionID: sessionID)
        }
        func refreshWidgetForButton() async {
            await log.append("refresh")
            await inner.refreshWidgetForButton()
        }
    }

    private static let now = Fixture.at(day: 0, hour: 10)

    private func execution(_ focus: FocusToggleTests.FakeFocus, log: Log) -> FocusIntentExecution<LoggingFocus> {
        FocusIntentExecution(
            focus: LoggingFocus(inner: focus, log: log), prepare: { await log.append("prepare") }, now: { Self.now },
            segmentRated: { sessionID, readingIndex, rating, at in
                await log.append("segmentRated(\(sessionID.uuidString),\(readingIndex),\(rating.rawValue),\(at.timeIntervalSince(Self.now)))")
            }
        )
    }

    @Test("组件按钮、快捷指令的开始与结束都先做冷启动准备（补齐依赖 HealthKit 的一半），再碰会话服务")
    func everySessionChangePreparesFirst() async throws {
        let log = Log()
        let focus = FocusToggleTests.FakeFocus()
        let exec = execution(focus, log: log)

        #expect(try await exec.toggle(buttonShowsEnd: false) == .start)
        #expect(await log.entries == ["prepare", "currentSession", "start"])

        let shortcutLog = Log()
        let shortcut = execution(FocusToggleTests.FakeFocus(), log: shortcutLog)
        _ = try await shortcut.start(.exercise)
        _ = try await shortcut.end()
        #expect(await shortcutLog.entries == ["prepare", "start", "prepare", "end"],
                "快捷指令原先不做冷启动准备：Siri / 操作按钮在后台拉起 app 时会话快照与成本读不到 HealthKit")
    }

    @Test("组件按钮保留「按按钮上显示的动作执行」：状态已变只刷新；reload 走不计预算的按钮路径")
    func toggleKeepsButtonSemantics() async throws {
        let focus = FocusToggleTests.FakeFocus()
        let exec = execution(focus, log: Log())
        #expect(try await exec.toggle(buttonShowsEnd: true) == .none)
        #expect(await focus.calls == [.refresh])
        #expect(try await exec.toggle(buttonShowsEnd: false) == .start)
        #expect(await focus.calls.last == .start(nil, .widgetButton))
    }

    @Test("快捷指令：开始按种类、计预算；已在专注中不开第二场；结束没有会话如实说")
    func shortcutReplies() async throws {
        let focus = FocusToggleTests.FakeFocus()
        let exec = execution(focus, log: Log())
        #expect(try await exec.start(.reading) == .started(.reading))
        #expect(await focus.calls == [.start(.reading, .budgeted)])
        #expect(try await exec.end() == .noSession, "假服务的 end 返回 nil = 没有进行中的会话")

        let busy = execution(FocusToggleTests.FakeFocus(startError: .sessionAlreadyActive), log: Log())
        #expect(try await busy.start(.exercise) == .alreadyActive)
    }

    @Test("给 Siri 的话（两种语言；回话语言中立，文字由 app 按边界上的语言渲染）")
    func replyTexts() {
        #expect(FocusIntentReply.started(.reading).text(.zhHans) == "开始读书专注")
        #expect(FocusIntentReply.started(.exercise).text(.zhHans) == "开始运动专注")
        #expect(FocusIntentReply.alreadyActive.text(.zhHans) == "已经在专注中")
        #expect(FocusIntentReply.noSession.text(.zhHans) == "现在没有在专注")
        // The end's sentence alone (25 December 2026, D-UI-28); "Focus ended" only where there is none, a session of under a minute.
        let start = Fixture.at(day: 0, hour: 9)
        var session = FocusSessionMachine.start(kind: .reading, at: start, statusTier: .steady, rhythm: Rhythm.standard(for: .steady), id: UUID())
        FocusSessionMachine.end(&session, at: start.addingTimeInterval(30 * 60), reason: .user)
        let nothing = FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 0, hrCoverage: 0)
        let seated = FocusCost(elevationBPM: 10, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 30, hrCoverage: 1)
        #expect(FocusIntentReply.ended(session: session, cost: nothing).text(.zhHans) == "专注结束")
        #expect(FocusIntentReply.ended(session: session, cost: seated).text(.zhHans) == "专注了 30\u{00A0}分钟")
        #expect(FocusIntentReply.started(.reading).text(.en) == "Reading focus started")
        #expect(FocusIntentReply.started(.exercise).text(.en) == "Exercise focus started")
        #expect(FocusIntentReply.alreadyActive.text(.en) == "A focus session is already running")
        #expect(FocusIntentReply.noSession.text(.en) == "No focus session is running")
        #expect(FocusIntentReply.ended(session: session, cost: nothing).text(.en) == "Focus ended")
        #expect(FocusIntentReply.ended(session: session, cost: seated).text(.en) == "You focused for 30\u{00A0}min")
        #expect(CopyRules.translationIssues(FocusIntentReply.catalog).isEmpty)
    }

    @Test("自评：不做冷启动准备（只写事件与会话行）；越界的值丢弃；the button's session goes to the service; a button with no session (an older build) is dropped without asking it")
    func rating() async throws {
        let log = Log()
        let focus = FocusToggleTests.FakeFocus()
        let exec = execution(focus, log: log)
        let sessionID = UUID()
        #expect(try await exec.rate(4, sessionID: sessionID) == .rated)
        #expect(await log.entries == ["rate"])
        #expect(try await exec.rate(9, sessionID: sessionID) == .invalidValue)
        #expect(try await exec.rate(4, sessionID: nil) == .noSession)
        #expect(await focus.calls == [.rate(4, sessionID)])
        #expect(await log.entries == ["rate"])
    }

    @Test("rate end to end (real session service): a finished card's rating goes to its own session only; after a newer session has ended, the old card rates nothing and the newer session stays unrated")
    func ratingGoesToTheSessionOnTheCardOnly() async throws {
        let harness = try await FocusSessionServiceTests.Harness(distinctIDs: true)
        let exec = FocusIntentExecution(
            focus: harness.service, prepare: {}, now: harness.scene.clock.closure, segmentRated: { _, _, _, _ in }
        )
        // A ends at 10:20; B starts at 10:21 and ends at 10:26, while A's card is still up (15 minutes).
        let first = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 20 * 60)
        _ = try await harness.service.end(reason: .user)
        harness.scene.clock.advance(by: 60)
        let second = try await harness.service.start(kind: .reading)
        harness.scene.clock.advance(by: 5 * 60)
        _ = try await harness.service.end(reason: .user)
        try #require(first.id != second.id)

        #expect(try await exec.rate(4, sessionID: first.id) == .noSession, "A's card: A is no longer the current session")
        #expect(try await exec.rate(4, sessionID: nil) == .noSession, "a button from an older build names no session")
        #expect(try await harness.events(kind: "selfRating").isEmpty)
        #expect(try await harness.service.currentSession()?.selfRating == nil)

        #expect(try await exec.rate(2, sessionID: second.id) == .rated)
        let rated = try await harness.events(kind: "selfRating")
        #expect(rated.map(\.sessionID) == [second.id])
        #expect(try await harness.service.currentSession()?.selfRating?.rawValue == 2)
    }

    // MARK: - Live Activity 走动段的分段自评（阶段 6 Task 10，裁定 R-P6-11）

    @Test("rateSegment：找得到读段 → segmentRated 一次（序号来自读段终点）；评分越界 → invalidValue；会话不在或会话号不对 → noSession；终点对不上 → noSegment；都不写")
    func segmentRatingOutcomes() async throws {
        // Steady 40 / 5（day 0 10:00 开始）：读段终点 10:40、11:25、12:10、12:55。
        let session = FocusToggleTests.session(start: Self.now)
        let readingEnds = session.plannedSegments.filter { $0.kind == .reading }.map(\.end)
        try #require(readingEnds.count == 4)
        let id = session.id.uuidString

        let table: [(label: String, sessionID: UUID, readingEnd: Date, rating: Int, expected: FocusIntentExecution<LoggingFocus>.RateOutcome, writes: [String])] = [
            ("第一段", session.id, readingEnds[0], 4, .rated, ["segmentRated(\(id),0,4,0.0)"]),
            ("最后一段", session.id, readingEnds[3], 1, .rated, ["segmentRated(\(id),3,1,0.0)"]),
            ("终点经日期往返差 0.4 s", session.id, readingEnds[1].addingTimeInterval(0.4), 5, .rated, ["segmentRated(\(id),1,5,0.0)"]),
            ("评分越界（0）", session.id, readingEnds[0], 0, .invalidValue, []),
            ("评分越界（6）", session.id, readingEnds[0], 6, .invalidValue, []),
            ("会话号不对", UUID(), readingEnds[0], 4, .noSession, []),
            ("终点差 2 s", session.id, readingEnds[0].addingTimeInterval(2), 4, .noSegment, []),
            ("终点在走动段中间", session.id, readingEnds[0].addingTimeInterval(150), 4, .noSegment, []),
            ("终点是会话开始", session.id, Self.now, 4, .noSegment, []),
        ]
        for row in table {
            let log = Log()
            let exec = execution(FocusToggleTests.FakeFocus(session: session), log: log)
            #expect(try await exec.rateSegment(sessionID: row.sessionID, readingEnd: row.readingEnd, rating: row.rating) == row.expected, "\(row.label)")
            let entries = await log.entries
            #expect(entries.filter { $0.hasPrefix("segmentRated") } == row.writes, "\(row.label)")
            #expect(!entries.contains("prepare"), "\(row.label)：分段自评只写实验单元，不做冷启动准备")
        }

        // 没有当前会话（保留期已过）：不写。
        let log = Log()
        let none = execution(FocusToggleTests.FakeFocus(), log: log)
        #expect(try await none.rateSegment(sessionID: session.id, readingEnd: readingEnds[0], rating: 3) == .noSession)
        #expect(await log.entries == ["currentSession"])
    }

    @Test("rateSegment 端到端（真会话服务 + 真实验单元服务）：走动段按钮写对读段的单元；同一读段重复点只算第一下；另一读段照写")
    func segmentRatingReachesTheRightUnitOnce() async throws {
        // 每对 50 / 10：读 10:00–10:50、11:00–11:50、12:00–12:50（ExperimentUnitServiceTests.fixed）。
        let harness = try await ExperimentUnitServiceTests.Harness(lifecycle: ExperimentUnitServiceTests.fixed)
        let state = try await harness.service.start(kind: .reading)
        let experiment = harness.experiment
        let exec = FocusIntentExecution(
            focus: harness.service, prepare: {}, now: harness.scene.clock.closure,
            segmentRated: { sessionID, readingIndex, rating, at in
                await experiment.segmentRated(sessionID: sessionID, readingIndex: readingIndex, rating: rating, at: at)
            }
        )

        // 走动 0（10:50–11:00）里点了 2，又点了 5：只记第一下，写在读段 0。
        harness.scene.clock.set(harness.at(52))
        #expect(try await exec.rateSegment(sessionID: state.id, readingEnd: harness.at(50), rating: 2) == .rated)
        harness.scene.clock.set(harness.at(53))
        #expect(try await exec.rateSegment(sessionID: state.id, readingEnd: harness.at(50), rating: 5) == .rated, "执行入口照转，首击为准由单元服务保证")
        var units = try await harness.units()
        try #require(units.count == 3)
        #expect(units.map(\.rating) == [2, nil, nil])
        #expect(units[0].ratingSource == .segmentPrompt && units[0].ratingAt == harness.at(52))

        // 走动 1（11:50–12:00）：读段终点 11:50 → 读段 1，不是读段 0 或 2。
        harness.scene.clock.set(harness.at(111))
        #expect(try await exec.rateSegment(sessionID: state.id, readingEnd: harness.at(110), rating: 4) == .rated)
        units = try await harness.units()
        #expect(units.map(\.rating) == [2, 4, nil])

        // 终点对不上、会话号不对：什么也不写。
        #expect(try await exec.rateSegment(sessionID: state.id, readingEnd: harness.at(112), rating: 1) == .noSegment)
        #expect(try await exec.rateSegment(sessionID: UUID(), readingEnd: harness.at(170), rating: 1) == .noSession)
        #expect(try await harness.units().map(\.rating) == [2, 4, nil])
    }
}
