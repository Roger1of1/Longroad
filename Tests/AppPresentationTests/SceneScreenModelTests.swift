import AppCore
import FocusSession
import Foundation
import Ingestion
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// 场景屏模型（阶段 6 Task 9）：锁定与未判定时的点按、临时提示、重读、落点、年龄行、夜间来源、待开始读书。全部经假端口，时钟注入。
@Suite("场景屏模型 SceneScreenModel")
@MainActor
struct SceneScreenModelTests {

    private static let start = Date(timeIntervalSince1970: 1_790_000_000)

    /// 一套假端口 + 模型。`advancing`：等待立即返回并拨钟（虚拟时间）；否则等待在测试结束前不醒。
    @MainActor
    final class Harness {
        let scene: FakeScenePort
        let focus: FakeFocusPort
        let entitlement: FakeEntitlementPort
        let whoop: FakeWhoopConnectionPort
        let health: FakeHealthAccessPort
        let settings: FakeSettingsPort
        let clock: FakeClock
        let model: SceneScreenModel

        init(entitlement state: EntitlementState? = .unlocked, advancing: Bool = false) throws {
            scene = FakeScenePort()
            focus = FakeFocusPort(defaults: try FakeDefaults.make())
            entitlement = FakeEntitlementPort(entitlement: state)
            whoop = FakeWhoopConnectionPort(state: .connected)
            health = FakeHealthAccessPort()
            settings = FakeSettingsPort()
            clock = FakeClock(SceneScreenModelTests.start)
            model = SceneScreenModel(
                scene: scene, focus: focus, entitlement: entitlement, whoop: whoop, health: health, settings: settings,
                language: .en, now: clock.nowFunction, sleep: advancing ? clock.advancingSleep : FakeClock.parkedSleep
            )
        }

        var startCalls: [String] {
            focus.calls.filter { $0.hasPrefix("startFocus") }
        }

        var snapshotReads: Int {
            scene.calls.filter { $0 == "latestSceneSnapshot" }.count
        }
    }

    private static func snapshot(subtitle: String = "Walk 25 min today", ageLine: String = "Your age −3 yrs (35–39)") -> SceneSnapshot {
        let base = SceneParameters(
            slopeTier: .uphill, position: 0.4, projectedPosition: 0.6, weather: .cloudy, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.care, posture: .standing, keyframePhase: 0, sketch: [], figureOpacity: 1,
            subtitle: subtitle, ageLine: ageLine, sceneVersion: SceneEngine.version
        )
        return SceneSnapshot(
            base: base, generatedAt: start.addingTimeInterval(-600), weatherTimeline: [], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
    }

    private static func session(_ kind: FocusKind) -> FocusSessionState {
        FocusSessionMachine.start(kind: kind, at: start, statusTier: nil, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), id: UUID())
    }

    private static func landing(_ id: String) -> NotificationLanding {
        NotificationLanding(notificationID: id, kind: .weekly, title: "Weekly summary", body: "Body of \(id)")
    }

    private static func opensFromSceneTap(_ entryPoint: PaywallEntryPoint) -> Bool {
        if case .sceneTap = entryPoint { return true }
        return false
    }

    // MARK: - 锁定与未判定

    @Test("锁定时单击场景 → paywallRequested、不调 startFocus；双击、点小人、无障碍的开始都一样；画面是线稿")
    func lockedTapOpensPaywall() async throws {
        let h = try Harness(entitlement: .trialExpired(endedAt: Self.start.addingTimeInterval(-3_600)))
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .success(Self.session(.reading))
        await h.model.load()
        #expect(h.model.chrome == .locked(.trialEnded))

        await h.model.tap(.single, onFigure: false)
        #expect(h.model.paywallRequested)
        #expect(Self.opensFromSceneTap(h.model.paywallEntryPoint))
        #expect(h.model.pendingStartTask == nil, "不经仲裁、不进待开始")

        h.model.paywallRequested = false
        await h.model.tap(.double, onFigure: false)
        #expect(h.model.paywallRequested)
        h.model.paywallRequested = false
        await h.model.tap(.single, onFigure: true)
        #expect(h.model.paywallRequested && h.model.ageLineVisibleUntil == nil)
        h.model.paywallRequested = false
        await h.model.start(.reading)
        #expect(h.model.paywallRequested)

        #expect(h.startCalls.isEmpty)
        #expect(!h.focus.calls.contains("allowsNewFocusSessions"))
        // 绝不画上次的场景（R-P5-B6）：快照读了也不画。
        #expect(h.model.snapshot != nil && h.model.drawnSnapshot == nil)
        #expect(h.model.parameters(at: Self.start) == SceneScreenFrame.noData)
        #expect(h.model.ageLineText.isEmpty && !h.model.showsBottomLinks)
        #expect(h.model.panel(at: Self.start) == nil, "没有进行中的会话：没有面板")
    }

    @Test("锁定叠层的恢复购买：连不上 → storeUnavailable；恢复完仍锁定 → restoreFoundNothing；恢复到了 → 没有提示；关掉提示即清")
    func lockedRestoreOutcomes() async throws {
        let failing = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        failing.entitlement.restoreResult = .failure(FakePortError.unscripted)
        await failing.model.restorePurchases()
        #expect(failing.model.restoreFailure == .storeUnavailable)
        failing.model.isShowingRestoreFailure = false
        #expect(failing.model.restoreFailure == nil)

        let nothing = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        await nothing.model.restorePurchases()
        #expect(nothing.model.restoreFailure == .restoreFoundNothing)
        #expect(nothing.entitlement.calls == ["restorePurchases"])

        let restored = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        restored.entitlement.onRestore = { restored.entitlement.entitlement = .unlocked }
        await restored.model.restorePurchases()
        #expect(restored.model.restoreFailure == nil)
    }

    @Test("未判定时单击、双击都是空操作；画面按访问缓存预判（缓存放行画快照，缓存锁定或没有画线稿）")
    func pendingEntitlementTapsAreNoOps() async throws {
        let h = try Harness(entitlement: nil)
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .success(Self.session(.exercise))
        h.entitlement.cached = .unlocked
        await h.model.load()
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: true))
        #expect(h.model.drawnSnapshot == Self.snapshot())

        await h.model.tap(.single, onFigure: false)
        await h.model.tap(.double, onFigure: false)
        await h.model.tap(.single, onFigure: true)
        await h.model.start(.exercise)
        #expect(h.startCalls.isEmpty && !h.model.paywallRequested && h.model.pendingStartTask == nil)
        #expect(h.model.ageLineVisibleUntil == nil)
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: true), "不提示：待开始也不出")

        h.entitlement.cached = .trialExpired(endedAt: Self.start)
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: false))
        #expect(h.model.drawnSnapshot == nil && h.model.parameters(at: Self.start) == SceneScreenFrame.noData)
        h.entitlement.cached = nil
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: false))

        // 判定之后照常：已解锁时双击开运动。
        h.entitlement.entitlement = .unlocked
        await h.model.tap(.double, onFigure: false)
        #expect(h.startCalls == ["startFocus(exercise)"])
    }

    // MARK: - 临时提示

    @Test("开始失败 → notice(startFailed)，3 秒后清（注入时钟）；端口不放行新会话也是「没能开始」且不调 startFocus")
    func startFailureNoticeClearsAfterThreeSeconds() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .failure(FakePortError.scripted)
        await h.model.load()
        #expect(h.model.chrome == .subtitle("Walk 25 min today"))

        await h.model.tap(.double, onFigure: false)
        #expect(h.startCalls == ["startFocus(exercise)"])
        #expect(h.model.chrome == .notice(.startFailed))
        h.clock.advance(by: 2.9)
        #expect(h.model.chrome == .notice(.startFailed))
        h.clock.advance(by: 0.1)
        #expect(h.model.chrome == .subtitle("Walk 25 min today"))
        #expect(SceneScreenModel.noticeDuration == 3)

        h.focus.allowsNewSessions = false
        await h.model.tap(.double, onFigure: false)
        #expect(h.model.chrome == .notice(.startFailed))
        #expect(h.startCalls == ["startFocus(exercise)"], "不放行时不再调 startFocus")
    }

    // MARK: - 重读

    @Test("sceneRevision 变化触发重读快照；没变不重读")
    func sceneRevisionTriggersReload() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "Walk 25 min today"))
        await h.model.load()
        #expect(h.snapshotReads == 1)

        await h.model.reloadIfSceneChanged()
        #expect(h.snapshotReads == 1)

        let fresh = Self.snapshot(subtitle: "Take it easy today")
        h.scene.snapshotResult = .success(fresh)
        h.scene.sceneRevision += 1
        await h.model.reloadIfSceneChanged()
        #expect(h.snapshotReads == 2)
        #expect(h.model.snapshot == fresh && h.model.chrome == .subtitle("Take it easy today"))

        await h.model.reloadIfSceneChanged()
        #expect(h.snapshotReads == 2)
    }

    // MARK: - 落点

    @Test("落点：有用 / 无关各记一次反馈并收起；关闭不记；锁定时落点被丢弃；未判定时留在端口里")
    func landingFeedbackAndDiscard() async throws {
        let h = try Harness()
        let first = Self.landing("weekly.2800")
        h.scene.pendingLanding = first
        await h.model.load()
        #expect(h.model.landing == first)
        #expect(h.scene.pendingLanding == nil, "取走了")

        await h.model.landingFeedback(useful: true)
        await h.model.landingFeedback(useful: false)
        #expect(h.scene.feedback.map { $0.notificationID } == ["weekly.2800"])
        #expect(h.scene.feedback.map { $0.useful } == [true])
        #expect(h.model.landing == nil)

        h.scene.pendingLanding = Self.landing("acute.2026-09-20")
        await h.model.load()
        await h.model.landingFeedback(useful: false)
        #expect(h.scene.feedback.map { $0.notificationID } == ["weekly.2800", "acute.2026-09-20"])
        #expect(h.scene.feedback.map { $0.useful } == [true, false])

        h.scene.pendingLanding = Self.landing("weekly.2801")
        await h.model.load()
        #expect(h.model.landing?.notificationID == "weekly.2801")
        h.model.dismissLanding()
        #expect(h.model.landing == nil)
        #expect(h.scene.feedback.count == 2, "关闭不记")

        // 锁定：取走即丢弃，解锁后也不回来。
        h.entitlement.entitlement = .trialExpired(endedAt: Self.start)
        h.scene.pendingLanding = Self.landing("weekly.2802")
        await h.model.load()
        #expect(h.scene.pendingLanding == nil && h.model.landing == nil)
        h.entitlement.entitlement = .unlocked
        await h.model.load()
        #expect(h.model.landing == nil)

        // 锁定时卡片还在手里也不显示，下一次读取丢掉。
        h.scene.pendingLanding = Self.landing("weekly.2803")
        await h.model.load()
        #expect(h.model.landing?.notificationID == "weekly.2803")
        h.entitlement.entitlement = .revoked(at: Self.start)
        #expect(h.model.landing == nil)
        await h.model.load()
        h.entitlement.entitlement = .unlocked
        #expect(h.model.landing == nil)

        // 未判定：留在端口里，判定放行之后的读取取走。
        h.entitlement.entitlement = nil
        h.scene.pendingLanding = Self.landing("weekly.2804")
        await h.model.load()
        #expect(h.scene.pendingLanding?.notificationID == "weekly.2804" && h.model.landing == nil)
        h.entitlement.entitlement = .unlocked
        await h.model.load()
        #expect(h.model.landing?.notificationID == "weekly.2804" && h.scene.pendingLanding == nil)
        #expect(h.scene.feedback.count == 2)
    }

    // MARK: - 年龄行

    @Test("隐藏年龄行时点小人不显示年龄行；不隐藏时显示 3 秒")
    func hiddenAgeLineIsNotShown() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot())
        h.settings.preferences.hidesAgeLine = true
        await h.model.load()

        await h.model.tap(.single, onFigure: true)
        #expect(h.model.ageLineVisibleUntil == nil)
        #expect(!h.model.showsAgeLine(at: Self.start))
        #expect(h.startCalls.isEmpty && h.model.chrome != .pendingStart, "点小人不是开读书")
        #expect(!h.model.showAgeLineForAccessibility().isEmpty, "隐藏时公告也如实说")
        #expect(h.model.ageLineVisibleUntil == nil)

        h.settings.preferences.hidesAgeLine = false
        await h.model.tap(.single, onFigure: true)
        #expect(h.model.ageLineVisibleUntil == Self.start.addingTimeInterval(SceneConstants.Scene.ageLineDuration))
        #expect(h.model.showsAgeLine(at: Self.start.addingTimeInterval(2.9)))
        #expect(!h.model.showsAgeLine(at: Self.start.addingTimeInterval(3)))
    }

    // MARK: - 夜间来源（附录 C R-P6-36）

    @Test("夜间来源取自 WhoopConnectionPort.nightSource：WHOOP 时提示连接、底部有 Open WHOOP；Apple Watch 时只剩档案提示、没有 WHOOP 入口")
    func nightSourceDrivesPromptsAndLinks() async throws {
        let h = try Harness()
        h.whoop.whoopState = .notConfigured
        await h.model.load()
        #expect(h.model.chromeInputs(at: Self.start).nightSource == .whoop)
        #expect(h.model.chrome == .setup(.connectWhoop))
        #expect(h.model.showsWhoopLink)

        h.whoop.nightSource = .appleWatch
        #expect(h.model.chromeInputs(at: Self.start).nightSource == .appleWatch)
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore), "不提示连接 WHOOP，首跑不等 WHOOP")
        #expect(!h.model.showsWhoopLink)

        h.whoop.whoopState = .needsReauthorization
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore))
        h.health.needsProfile = true
        #expect(h.model.chrome == .setup(.completeProfileInHealth))

        h.whoop.nightSource = .whoop
        #expect(h.model.chrome == .setup(.reconnectWhoop))
        #expect(h.model.showsWhoopLink)
    }

    // MARK: - 待开始读书

    @Test("单击场景 → 待开始（小人起身走）；1.5 秒内再点取消、不开会话")
    func pendingStartCanBeCancelled() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .success(Self.session(.reading))
        await h.model.load()

        await h.model.tap(.single, onFigure: false)
        #expect(h.model.chrome == .pendingStart)
        #expect(h.model.parameters(at: Self.start).posture == .walking)
        #expect(h.model.parameters(at: Self.start).keyframePhase == 0)

        h.clock.advance(by: 1.0)
        await h.model.tap(.single, onFigure: false)
        #expect(h.model.chrome != .pendingStart)
        #expect(h.model.parameters(at: Self.start).posture == .standing)
        #expect(h.startCalls.isEmpty)
    }

    @Test("单击场景 → 等完 1.5 秒真开始读书")
    func pendingStartCommitsAfterWindow() async throws {
        let h = try Harness(advancing: true)
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .success(Self.session(.reading))
        await h.model.load()

        await h.model.tap(.single, onFigure: false)
        await h.model.pendingStartTask?.value
        #expect(h.startCalls == ["startFocus(reading)"])
        #expect(h.model.chrome != .pendingStart)
        #expect(h.model.isSessionActive)
    }

    // MARK: - 首跑与回填细线（例外 E3、A11）

    /// 回填进行中、夜间历史一步：睡眠一类拉完（90 天）、其余三类还没拉到记录。
    private static func backfillInNightHistory() -> BackfillProgress {
        var progress = BackfillProgress(window: start.addingTimeInterval(-90 * 86_400)..<start, startedAt: start)
        progress.sleeps.isDone = true
        return progress
    }

    @Test("T36 的未结算快照在时照样是首跑：回填中出 fetchingHistory、读回填进度、细线按记录填（夜间一步 0.7 × 平均覆盖）")
    func unsettledSnapshotStillShowsFirstRun() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "Waiting on sleep data"))
        h.scene.snapshotIsUnsettled = true
        h.scene.progress = Self.backfillInNightHistory()
        await h.model.load()

        #expect(h.model.snapshot != nil && h.model.snapshotIsUnsettled && !h.model.hasSettledSnapshot)
        #expect(h.scene.calls.contains("latestSceneSnapshotIsUnsettled") && h.scene.calls.contains("backfillProgress"))
        #expect(h.model.chrome == .firstRun(.fetchingHistory))
        let fill = try #require(h.model.backfillFill)
        #expect(abs(fill - 0.7 * 0.25) < 1e-12, "四类里一类满窗")
        #expect(h.model.todayLineLabel == .now)

        // 回填完了、还没结算：等明早第一张，不画线。
        var finished = Self.backfillInNightHistory()
        finished.phase = .completed
        h.scene.progress = finished
        await h.model.load()
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore))
        #expect(h.model.backfillFill == nil)
    }

    @Test("有已结算的快照：不读回填进度、不出首跑、不画线；字幕是动作行时小标 today、系统状态句时 now")
    func settledSnapshotSkipsBackfill() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "A 25-min walk will do"))
        h.scene.progress = Self.backfillInNightHistory()
        await h.model.load()

        #expect(h.model.hasSettledSnapshot)
        #expect(!h.scene.calls.contains("backfillProgress"))
        #expect(h.model.backfillProgress == nil && h.model.backfillFill == nil)
        #expect(h.model.chrome == .subtitle("A 25-min walk will do"))
        #expect(h.model.todayLineLabel == .today)

        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "Awaiting WHOOP score"))
        await h.model.load()
        #expect(h.model.todayLineLabel == .now)
    }

    @Test("还没有快照：未结算为 false、照旧读回填进度（与改前一样）")
    func noSnapshotReadsBackfill() async throws {
        let h = try Harness()
        h.scene.snapshotIsUnsettled = true
        h.scene.progress = Self.backfillInNightHistory()
        await h.model.load()
        #expect(!h.model.snapshotIsUnsettled && !h.model.hasSettledSnapshot)
        #expect(h.model.chrome == .firstRun(.fetchingHistory))
    }
}
