import AppCore
import FocusSession
import Foundation
import Ingestion
import Insights
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// 场景屏模型（阶段 6 Task 9；Field Notebook 例外 E1）：锁定与未判定时的开始、临时提示、重读、落点、夜间来源、Start / End focus、
/// 锁定卡的时刻。全部经假端口，时钟注入。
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

    private static func snapshot(subtitle: String = "Walk 25 min today", ageLine: String = "Body age −3 yrs") -> SceneSnapshot {
        let base = SceneParameters(
            slopeTier: .care, position: 0.4, projectedPosition: 0.6, weather: .cloudy, body: .level,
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

    @Test("锁定时 Start focus → paywallRequested、不调 startFocus、不问放行；画面是线稿；锁定卡的时刻是试用结束的那一刻")
    func lockedStartOpensPaywall() async throws {
        let endedAt = Self.start.addingTimeInterval(-3_600)
        let h = try Harness(entitlement: .trialExpired(endedAt: endedAt))
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .success(Self.session(.reading))
        await h.model.load()
        #expect(h.model.chrome == .locked(.trialEnded))

        await h.model.startFocus()
        #expect(h.model.paywallRequested)
        #expect(Self.opensFromSceneTap(h.model.paywallEntryPoint))
        #expect(h.startCalls.isEmpty)
        #expect(!h.focus.calls.contains("allowsNewFocusSessions"))
        // 绝不画上次的场景（R-P5-B6）：快照读了也不画。
        #expect(h.model.snapshot != nil && h.model.drawnSnapshot == nil)
        #expect(h.model.parameters(at: Self.start, under: h.model.chrome) == SceneScreenFrame.noData)
        #expect(h.model.panel(at: Self.start, under: h.model.chrome) == nil, "没有进行中的会话：没有会话条目")
        #expect(h.model.lockedSince == endedAt)
    }

    @Test("锁定卡的时刻：试用结束、购买撤销各取那一刻；从没试用过、试用中、已解锁、未判定没有")
    func lockedSinceFollowsEntitlement() throws {
        let at = Self.start.addingTimeInterval(-86_400)
        let h = try Harness(entitlement: .revoked(at: at))
        #expect(h.model.lockedSince == at)
        h.entitlement.entitlement = .trialExpired(endedAt: at)
        #expect(h.model.lockedSince == at)
        for state in [EntitlementState.trialAvailable, .trialActive(until: Self.start.addingTimeInterval(3_600)), .unlocked] {
            h.entitlement.entitlement = state
            #expect(h.model.lockedSince == nil, "\(state)")
        }
        h.entitlement.entitlement = nil
        #expect(h.model.lockedSince == nil)
    }

    @Test("锁定卡的恢复购买：进行中 isRestoring；连不上 → storeUnavailable；恢复完仍锁定 → restoreFoundNothing；恢复到了 → 没有失败；再恢复先清掉上次的")
    func lockedRestoreOutcomes() async throws {
        let failing = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        failing.entitlement.restoreResult = .failure(FakePortError.unscripted)
        await failing.model.restorePurchases()
        #expect(failing.model.restoreFailure == .storeUnavailable)
        #expect(!failing.model.isRestoring)

        let nothing = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        var restoringDuringCall = false
        nothing.entitlement.onRestore = { restoringDuringCall = nothing.model.isRestoring }
        await nothing.model.restorePurchases()
        #expect(restoringDuringCall)
        #expect(!nothing.model.isRestoring)
        #expect(nothing.model.restoreFailure == .restoreFoundNothing)
        #expect(nothing.entitlement.calls == ["restorePurchases"])
        var clearedBeforeCall = false
        nothing.entitlement.onRestore = {
            clearedBeforeCall = nothing.model.restoreFailure == nil
            nothing.entitlement.entitlement = .unlocked
        }
        await nothing.model.restorePurchases()
        #expect(clearedBeforeCall)
        #expect(nothing.model.restoreFailure == nil)

        let restored = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        restored.entitlement.onRestore = { restored.entitlement.entitlement = .unlocked }
        await restored.model.restorePurchases()
        #expect(restored.model.restoreFailure == nil)
    }

    @Test("锁定卡恢复没恢复到的那一句只属于这一次锁定：仍锁定时重读照留；解锁后重读清掉，日后再锁上（退款）的锁定卡不挂旧结果")
    func lockedRestoreFailureClearsOnceUnlocked() async throws {
        let h = try Harness(entitlement: .trialExpired(endedAt: Self.start))
        h.scene.snapshotResult = .success(Self.snapshot())
        await h.model.restorePurchases()
        #expect(h.model.restoreFailure == .restoreFoundNothing)
        await h.model.load()
        #expect(h.model.restoreFailure == .restoreFoundNothing, "还锁着：同一张锁定卡照写")

        h.entitlement.entitlement = .unlocked
        await h.model.load()
        #expect(h.model.restoreFailure == nil)
        h.entitlement.entitlement = .revoked(at: Self.start)
        await h.model.load()
        #expect(h.model.chrome == .locked(.refunded))
        #expect(h.model.restoreFailure == nil, "退款后的锁定卡没按过恢复")
    }

    @Test("未判定时 Start focus 是空操作；画面按访问缓存预判（缓存放行画快照，缓存锁定或没有画线稿）；判定放行后照常开始")
    func pendingEntitlementStartIsNoOp() async throws {
        let h = try Harness(entitlement: nil)
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .success(Self.session(.exercise))
        h.entitlement.cached = .unlocked
        await h.model.load()
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: true))
        #expect(h.model.drawnSnapshot == Self.snapshot())

        await h.model.startFocus()
        #expect(h.startCalls.isEmpty && !h.model.paywallRequested)
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: true), "不提示")

        h.entitlement.cached = .trialExpired(endedAt: Self.start)
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: false))
        #expect(h.model.drawnSnapshot == nil && h.model.parameters(at: Self.start, under: h.model.chrome) == SceneScreenFrame.noData)
        h.entitlement.cached = nil
        #expect(h.model.chrome == .pendingEntitlement(drawsLastScene: false))

        // 判定之后照常：已解锁时开始（类型由端口那一边按此刻的识别定）。
        h.entitlement.entitlement = .unlocked
        await h.model.startFocus()
        #expect(h.startCalls == ["startFocus"])
    }

    // MARK: - 临时提示

    @Test("开始失败 → notice(startFailed)，3 秒后清（注入时钟）；端口不放行新会话也是「没能开始」且不调 startFocus")
    func startFailureNoticeClearsAfterThreeSeconds() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot())
        h.focus.startResult = .failure(FakePortError.scripted)
        await h.model.load()
        #expect(h.model.chrome == .subtitle("Walk 25 min today"))

        await h.model.startFocus()
        #expect(h.startCalls == ["startFocus"])
        #expect(h.model.chrome == .notice(.startFailed))
        h.clock.advance(by: 2.9)
        #expect(h.model.chrome == .notice(.startFailed))
        h.clock.advance(by: 0.1)
        #expect(h.model.chrome == .subtitle("Walk 25 min today"))
        #expect(SceneScreenModel.noticeDuration == 3)

        h.focus.allowsNewSessions = false
        await h.model.startFocus()
        #expect(h.model.chrome == .notice(.startFailed))
        #expect(h.startCalls == ["startFocus"], "不放行时不再调 startFocus")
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

        await h.model.landingFeedback(useful: true, for: "weekly.2800")
        await h.model.landingFeedback(useful: false, for: "weekly.2800")
        #expect(h.scene.feedback.map { $0.notificationID } == ["weekly.2800"])
        #expect(h.scene.feedback.map { $0.useful } == [true])
        #expect(h.model.landing == nil)

        h.scene.pendingLanding = Self.landing("acute.2026-09-20")
        await h.model.load()
        await h.model.landingFeedback(useful: false, for: "acute.2026-09-20")
        #expect(h.scene.feedback.map { $0.notificationID } == ["weekly.2800", "acute.2026-09-20"])
        #expect(h.scene.feedback.map { $0.useful } == [true, false])

        h.scene.pendingLanding = Self.landing("weekly.2801")
        await h.model.load()
        #expect(h.model.landing?.notificationID == "weekly.2801")
        // A late answer from the card of a notification this one replaced (UI review U10): dropped, not recorded under this one.
        await h.model.landingFeedback(useful: true, for: "acute.2026-09-20")
        #expect(h.model.landing?.notificationID == "weekly.2801" && h.scene.feedback.count == 2)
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

    // MARK: - 夜间来源（附录 C R-P6-36）

    @Test("夜间来源取自 WhoopConnectionPort.nightSource：WHOOP 时提示连接；Apple Watch 时只剩档案提示、首跑不等 WHOOP")
    func nightSourceDrivesPrompts() async throws {
        let h = try Harness()
        h.whoop.whoopState = .notConfigured
        await h.model.load()
        #expect(h.model.chromeInputs(at: Self.start).nightSource == .whoop)
        #expect(h.model.chrome == .setup(.connectWhoop))

        h.whoop.nightSource = .appleWatch
        #expect(h.model.chromeInputs(at: Self.start).nightSource == .appleWatch)
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore), "不提示连接 WHOOP，首跑不等 WHOOP")

        h.whoop.whoopState = .needsReauthorization
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore))
        h.health.needsProfile = true
        #expect(h.model.chrome == .setup(.completeProfileInHealth))

        h.whoop.nightSource = .whoop
        #expect(h.model.chrome == .setup(.reconnectWhoop))
    }

    // MARK: - Start / End focus（A1，D-UI-10 第 2 条）

    private static let cost = FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 9, hrCoverage: 0)

    @Test("Start focus 按下即开始（没有 1.5 秒的取消窗、不出提示）：不带类型调端口一次、会话开始、画面跟着会话；End focus 结束并弹收尾弹层")
    func startFocusStartsAtOnceAndEndFocusEnds() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot())
        var session = Self.session(.reading)
        h.focus.startResult = .success(session)
        await h.model.load()

        await h.model.startFocus()
        #expect(h.startCalls == ["startFocus"])
        #expect(h.model.isSessionActive)
        #expect(h.model.chrome == .subtitle("Walk 25 min today"), "开始不占今天一行")
        #expect(h.model.panel(at: Self.start, under: h.model.chrome)?.progress.stage == .reading)

        FocusSessionMachine.end(&session, at: Self.start.addingTimeInterval(600), reason: .user)
        h.focus.endResult = .success((state: session, cost: Self.cost))
        await h.model.endFocus()
        #expect(h.focus.calls.contains("endFocus"))
        #expect(h.model.endSheet?.sessionID == session.id)
    }

    @Test("The end sheet's rating names the sheet's session: it reaches the port with that ID even when another session is current")
    func endSheetRatingNamesItsSession() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot())
        var session = Self.session(.reading)
        h.focus.startResult = .success(session)
        await h.model.load()
        await h.model.startFocus()
        FocusSessionMachine.end(&session, at: Self.start.addingTimeInterval(600), reason: .user)
        h.focus.endResult = .success((state: session, cost: Self.cost))
        await h.model.endFocus()
        let summary = try #require(h.model.endSheet)

        // Another session became the current one while the sheet was up (a widget button started one).
        h.focus.session = Self.session(.reading)
        let four = try #require(SelfRating(rawValue: 4))
        await h.model.rate(four, sessionID: summary.sessionID)

        #expect(h.model.endSheet?.sessionID == nil, "tapping closes the sheet")
        #expect(h.focus.sessionRatings.map(\.sessionID) == [session.id] && h.focus.sessionRatings.map(\.rating) == [four])
    }

    // MARK: - Whether there is a picture (D-UI-25)

    @Test("An unsettled picture never passes for one's own first picture, not even between the store's two reads")
    func unsettledPictureArrivesWithItsMark() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "Waiting on sleep data"))
        h.scene.snapshotIsUnsettled = true
        var settledBetween: Bool?
        h.scene.betweenPictureReads = { settledBetween = h.model.hasSettledSnapshot }
        #expect(!h.model.hasReadPicture, "nothing read yet: nobody knows whether there is one")
        #expect(h.model.chrome == .empty, "so nobody is told that the first one is on its way")
        await h.model.load()
        #expect(settledBetween == false)
        #expect(h.model.hasReadPicture && h.model.snapshot != nil && !h.model.hasSettledSnapshot)
    }

    @Test("A store that cannot be read leaves the question open; the next read answers it")
    func failedReadLeavesTheQuestionOpen() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .failure(FakePortError.scripted)
        await h.model.load()
        #expect(!h.model.hasReadPicture && h.model.chrome == .empty)
        h.scene.snapshotResult = .success(nil)
        await h.model.load()
        #expect(h.model.hasReadPicture && !h.model.hasSettledSnapshot)
    }

    // MARK: - 首跑与回填细线（例外 E3、A11）

    /// 回填进行中、夜间历史一步：睡眠一类拉完（90 天）、其余三类还没拉到记录。
    private static func backfillInNightHistory() -> BackfillProgress {
        var progress = BackfillProgress(window: start.addingTimeInterval(-90 * 86_400)..<start, startedAt: start)
        progress.sleeps.isDone = true
        return progress
    }

    /// The same backfill once it is done: 21 nights, 19 of which count.
    private static func finishedBackfill() -> BackfillProgress {
        var progress = backfillInNightHistory()
        progress.recoveries.records = 21
        progress.recoveries.scored = 19
        progress.phase = .completed
        return progress
    }

    /// A finished backfill that found nothing: Health refused, or no Apple Watch.
    private static func emptyBackfill() -> BackfillProgress {
        var progress = backfillInNightHistory()
        progress.recoveries.scored = 0
        progress.phase = .completed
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
        let fill = try #require(h.model.backfillFill(under: h.model.chrome))
        #expect(abs(fill - 0.7 * 0.25) < 1e-12, "四类里一类满窗")
        #expect(h.model.verdictLine(under: h.model.chrome)?.label == .now)
        #expect(h.model.verdictLine(under: h.model.chrome)?.backfillFill == fill, "Home's verdict carries the same fill")
        #expect(h.model.isReadingHistory)
        h.health.needsProfile = true
        #expect(h.model.chrome == .setup(.completeProfileInHealth) && h.model.isReadingHistory, "a prompt on Home's line does not end the read")
        h.health.needsProfile = false

        // 回填完了、还没结算：等明早第一张，不画线。
        var finished = Self.backfillInNightHistory()
        finished.phase = .completed
        h.scene.progress = finished
        await h.model.load()
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore))
        #expect(h.model.backfillFill(under: h.model.chrome) == nil && !h.model.isReadingHistory)
    }

    @Test("The first day (UI plan lane 3): with last night on record, the first-run line says the first picture arrives today; a settled snapshot clears the outlook")
    func firstPictureToday() async throws {
        let h = try Harness()
        h.scene.progress = Self.finishedBackfill()
        h.scene.history = NightHistorySummary(
            nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true,
            latestNightEnd: h.clock.now.addingTimeInterval(-3 * 3600), bandExpectedOnLatestDay: false
        )
        await h.model.load()
        #expect(h.model.chrome == .firstRun(.waitingForFirstScore))
        #expect(h.model.firstPicture?.picturesToday == true)
        #expect(h.model.verdictLine(under: h.model.chrome)?.firstPictureDay == .today)

        // Last night not on record: the line says the last page's "tomorrow" (lead's review C).
        h.scene.history = NightHistorySummary(
            nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true,
            latestNightEnd: h.clock.now.addingTimeInterval(-3 * 86_400), bandExpectedOnLatestDay: false
        )
        await h.model.load()
        #expect(h.model.verdictLine(under: h.model.chrome)?.firstPictureDay == .tomorrow)

        // The probe cannot answer: no outlook, the line as before.
        h.scene.history = nil
        await h.model.load()
        #expect(h.model.firstPicture == nil)
        #expect(h.model.verdictLine(under: h.model.chrome)?.firstPictureDay == nil)

        h.scene.history = .empty
        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "A 25-min walk will do"))
        await h.model.load()
        #expect(h.model.firstPicture == nil, "a settled snapshot ends the first run")
    }

    // MARK: - While the sample day waits (D-UI-25)

    private static let nineteenNights = NightHistorySummary(
        nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true, latestNightEnd: start.addingTimeInterval(-3 * 3600),
        bandExpectedOnLatestDay: false
    )

    @Test("The sample's status follows the reading every two seconds, and stops when asking brings nothing new")
    func followsTheFirstPicture() async throws {
        let h = try Harness(advancing: true)
        var asks = 0
        // Nothing is known at first (Apple's sheet has just closed), then the nights are found and read, then all is replayed.
        h.scene.beforeProgress = {
            asks += 1
            switch asks {
            case 1: break
            case 2:
                h.scene.progress = Self.backfillInNightHistory()
                h.scene.history = Self.nineteenNights
            default: h.scene.progress = Self.finishedBackfill()
            }
        }
        await h.model.followFirstPicture()

        #expect(asks == 3, "asked until it was read, and not once more")
        #expect(h.clock.now == Self.start.addingTimeInterval(2 * SceneScreenModel.firstPictureRefreshInterval))
        #expect(SceneScreenModel.firstPictureRefreshInterval == 2)
        #expect(h.model.firstPicture?.isSettled == true && !h.model.isReadingHistory)
        #expect(h.snapshotReads == 0, "the picture itself comes with the scene's revision")
    }

    @Test("Nights without last night are settled at once, but the rule still moves while the history is being read")
    func followsTheReadingToItsEnd() async throws {
        let h = try Harness(advancing: true)
        // Until 25 December 2026 this said it of no nights at all; those are asked for on and on (`followsUntilHealthIsAllowed`).
        h.scene.history = NightHistorySummary(
            nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true,
            latestNightEnd: Self.start.addingTimeInterval(-3 * 86_400), bandExpectedOnLatestDay: false
        )
        h.scene.progress = Self.backfillInNightHistory()
        var asks = 0
        h.scene.beforeProgress = {
            asks += 1
            if asks == 4 { h.scene.progress = Self.finishedBackfill() }
        }
        await h.model.followFirstPicture()
        #expect(asks == 4)
        #expect(h.model.firstPicture?.firstPictureDay == .tomorrow)
        #expect(!h.model.hasReadPicture, "also where the store's own first answer is still on its way")
    }

    /// Health refused, everything read, nothing found; the person allows it in the Health app and comes back. The sentence turns from "No
    /// nights found yet" to "Drawing your own day now" while the app runs on, never by way of "Your own day comes today": the nights the
    /// probe sees first have not been read by anyone.
    @Test("Without a night it goes on asking, and turns by itself once Health is allowed: from no nights to drawing, then the read")
    func followsUntilHealthIsAllowed() async throws {
        let h = try Harness(advancing: true)
        h.scene.history = .empty
        h.scene.progress = Self.emptyBackfill()
        await h.model.load()
        func status() -> SampleStatus? {
            let chrome: SceneChromeState = h.model.chrome
            return SampleStatus.make(
                isHealthAsked: true, chrome: chrome, outlook: h.model.firstPicture, fill: h.model.backfillFill(under: chrome)
            )
        }
        var asks = 0
        var said: [SampleStatus?] = []
        h.scene.beforeProgress = {
            asks += 1
            if asks > 1 { said.append(status()) }
            switch asks {
            // Allowed: the probe sees the nights at once, the look comes with the foreground trigger, then the history is read.
            case 40: h.scene.history = Self.nineteenNights
            case 41: h.scene.progress = Self.backfillInNightHistory()
            case 42: h.scene.progress = Self.finishedBackfill()
            default: break
            }
        }
        await h.model.followFirstPicture()

        #expect(asks == 42, "it ends once the history is read")
        try #require(said.count == 41)
        #expect(said.prefix(39).allSatisfy { $0 == .noNights }, "a minute and more without a night")
        #expect(said[39] == .drawing(progress: nil), "seen, and not read yet")
        let drawing: SampleStatus = try #require(said[40])
        #expect(try #require(drawing.progress) > 0, "being read")
        #expect(status() == .today)
    }

    @Test("The first picture ends it: a picture loaded while it asks is not followed by an outlook")
    func firstPictureEndsTheFollowing() async throws {
        let h = try Harness(advancing: true)
        h.scene.history = Self.nineteenNights
        h.scene.progress = Self.backfillInNightHistory()
        await h.model.load()
        #expect(h.model.firstPicture != nil && h.model.backfillProgress != nil)

        h.scene.snapshotResult = .success(Self.snapshot())
        h.scene.duringHistory = {
            h.scene.duringHistory = nil
            await h.model.load()
        }
        await h.model.followFirstPicture()
        #expect(h.scene.duringHistory == nil && h.model.hasSettledSnapshot)
        #expect(h.model.firstPicture == nil && h.model.backfillProgress == nil)
    }

    @Test("有已结算的快照：不读回填进度、不出首跑、不画线；字幕是动作行时小标 today、系统状态句时 now")
    func settledSnapshotSkipsBackfill() async throws {
        let h = try Harness()
        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "A 25-min walk will do"))
        h.scene.progress = Self.backfillInNightHistory()
        await h.model.load()

        #expect(h.model.hasSettledSnapshot && !h.model.isReadingHistory)
        #expect(!h.scene.calls.contains("backfillProgress"))
        #expect(h.model.backfillProgress == nil && h.model.backfillFill(under: h.model.chrome) == nil)
        #expect(h.model.chrome == .subtitle("A 25-min walk will do"))
        #expect(h.model.verdictLine(under: h.model.chrome)?.label == .today)

        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "Awaiting WHOOP score"))
        await h.model.load()
        #expect(h.model.verdictLine(under: h.model.chrome)?.label == .now)
    }

    // MARK: - The day's sentence, for Details (D-UI-30, 26 December 2026)

    @Test("The day's sentence is the drawn picture's own, whatever Home says over it; none before the first picture, while the entitlement is not known, or locked")
    func daySentence() async throws {
        let h = try Harness()
        await h.model.load()
        #expect(h.model.daySentence(at: Self.start, under: h.model.chrome) == nil, "no picture yet")

        h.scene.snapshotResult = .success(Self.snapshot(subtitle: "Walk 25 min today"))
        await h.model.load()
        for chrome: SceneChromeState in [.subtitle("x"), .setup(.completeProfileInHealth), .notice(.startFailed), .trialEndingSoon, .empty] {
            #expect(h.model.daySentence(at: Self.start, under: chrome) == "Walk 25 min today", "\(chrome)")
        }
        #expect(h.model.daySentence(at: Self.start, under: .pendingEntitlement(drawsLastScene: true)) == nil)
        #expect(h.model.daySentence(at: Self.start, under: .locked(.trialEnded)) == nil)

        h.scene.snapshotResult = .success(Self.snapshot(subtitle: ""))
        await h.model.load()
        #expect(h.model.daySentence(at: Self.start, under: h.model.chrome) == nil, "a day without a sentence")
    }

    @Test("The evening's sentence takes the day's place where the picture's does")
    func daySentenceInTheEvening() async throws {
        let h = try Harness()
        let day: SceneParameters = Self.snapshot(subtitle: "Walk 25 min today").base
        let evening: Date = Self.start.addingTimeInterval(3_600)
        h.scene.snapshotResult = .success(SceneSnapshot(
            base: day, generatedAt: Self.start.addingTimeInterval(-600), weatherTimeline: [], postureTimeline: [], eveningEntryAt: evening,
            ageLineUntil: nil, eveningSubtitle: "Try to be in bed by 11:00 PM"
        ))
        await h.model.load()
        #expect(h.model.daySentence(at: Self.start, under: h.model.chrome) == "Walk 25 min today")
        #expect(h.model.daySentence(at: evening, under: h.model.chrome) == "Try to be in bed by 11:00 PM")
    }

    // MARK: - LP6: the check-in's exposure (31 October 2026)

    @Test("Check-in exposure: the sky and the figure's spirit vector the picture draws at that instant, from the drawn snapshot")
    func checkInExposureFollowsTheDrawnPicture() async throws {
        let h = try Harness()
        let base = Self.snapshot()
        let rainAt = Self.start.addingTimeInterval(1_800)
        let snapshot = SceneSnapshot(
            base: base.base, generatedAt: base.generatedAt, weatherTimeline: [WeatherTransition(at: rainAt, weather: .rain)],
            postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        h.scene.snapshotResult = .success(snapshot)
        await h.model.load()

        let now = h.model.checkInExposure(at: Self.start)
        #expect(now == CheckInExposure(
            shownAt: Self.start, sky: .cloudy, spirit: .low, snapshotGeneratedAt: snapshot.generatedAt, sceneVersion: SceneEngine.version
        ))
        // The same parameters the picture draws: after the transition it rains in the picture and in the exposure.
        let later = h.model.checkInExposure(at: rainAt)
        #expect(h.model.parameters(at: rainAt, under: h.model.chrome).weather == .rain)
        #expect(later.sky == .rain && later.shownAt == rainAt && later.spirit == .low)
    }

    @Test("Check-in exposure: line art (no snapshot yet, or locked) has no sky and no snapshot; a blank sky is no sky")
    func checkInExposureOfLineArt() async throws {
        let first = try Harness()
        await first.model.load()
        #expect(first.model.checkInExposure(at: Self.start) == CheckInExposure(
            shownAt: Self.start, sky: nil, spirit: .steady, snapshotGeneratedAt: nil, sceneVersion: SceneEngine.version
        ))

        let locked = try Harness(entitlement: .trialExpired(endedAt: Self.start.addingTimeInterval(-60)))
        locked.scene.snapshotResult = .success(Self.snapshot())
        await locked.model.load()
        let exposure = locked.model.checkInExposure(at: Self.start)
        #expect(exposure.sky == nil && exposure.snapshotGeneratedAt == nil && exposure.spirit == .steady, "never the last scene")

        let blank = try Harness()
        let sketched = Self.snapshot().base
        let emptySky = SceneParameters(
            slopeTier: sketched.slopeTier, position: sketched.position, projectedPosition: sketched.projectedPosition, weather: nil,
            body: sketched.body, spirit: SceneConstants.Scene.SpiritByTier.go, posture: sketched.posture, keyframePhase: 0,
            sketch: [.emptySky, .dashedGround], figureOpacity: 1, subtitle: sketched.subtitle, ageLine: sketched.ageLine,
            sceneVersion: sketched.sceneVersion
        )
        let drawn = SceneSnapshot(
            base: emptySky, generatedAt: Self.start.addingTimeInterval(-60), weatherTimeline: [], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        blank.scene.snapshotResult = .success(drawn)
        await blank.model.load()
        let open = blank.model.checkInExposure(at: Self.start)
        #expect(open.sky == nil && open.spirit == .high && open.snapshotGeneratedAt == drawn.generatedAt)
        #expect([first, locked, blank].allSatisfy { $0.model.checkInExposure(at: Self.start).shadowSpirit == nil },
                "no snapshot drawn, or one without the current-energy inputs: not recorded")
    }

    // MARK: - LP4 Step C evidence: the shadow spirit at the check-in's opening (31 October 2026)

    /// The 10 minutes old snapshot with current-energy inputs: an answer of 2 at `answeredAt` and a predicted timeline that turns
    /// from high to steady 30 minutes after `start`.
    private static func snapshotWithEnergy(answeredAt: Date) -> SceneSnapshot {
        let base = snapshot()
        let inputs = CurrentEnergyInputs(
            reports: [CurrentEnergyReport(
                value: 2, observedAt: answeredAt, availableAt: answeredAt, surface: "app", questionVersion: 1, recordID: "feel.a"
            )],
            knownSleepStarts: [], horizon: start.addingTimeInterval(12 * 3_600),
            predicted: [
                SpiritTransition(at: start.addingTimeInterval(-3 * 3_600), band: .high),
                SpiritTransition(at: start.addingTimeInterval(1_800), band: .steady),
            ]
        )
        return SceneSnapshot(
            base: base.base, generatedAt: base.generatedAt, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: inputs
        )
    }

    @Test("Shadow spirit: the drawn snapshot's current-energy reading at the opening, with the body's prediction and the rules version")
    func checkInExposureRecordsTheShadowSpirit() async throws {
        let h = try Harness()
        let snapshot = Self.snapshotWithEnergy(answeredAt: Self.start.addingTimeInterval(-3_600))
        h.scene.snapshotResult = .success(snapshot)
        await h.model.load()

        // An answer of 2 an hour ago is still valid: reported low, while the body predicts high and the figure wears the morning tier.
        let exposure = h.model.checkInExposure(at: Self.start)
        #expect(exposure.spirit == .low, "the morning tier's vector (Care) is what the figure wears")
        #expect(exposure.shadowSpirit == CheckInExposure.ShadowSpirit(
            source: .reported, band: .low, value: 2, observedAt: Self.start.addingTimeInterval(-3_600),
            expiresAt: Self.start.addingTimeInterval(2 * 3_600), bodyPrediction: .high,
            rulesVersion: SceneConstants.Scene.CurrentEnergy.rulesVersion
        ))
        #expect(exposure.shadowSpirit.map(\.source.rawValue) == snapshot.spiritReading(at: Self.start).map(\.source.rawValue))

        // Four hours later the answer has expired: predicted from the body (steady since start + 30 min).
        let later = h.model.checkInExposure(at: Self.start.addingTimeInterval(4 * 3_600))
        #expect(later.shadowSpirit == CheckInExposure.ShadowSpirit(
            source: .predicted, band: .steady, observedAt: Self.start.addingTimeInterval(1_800),
            expiresAt: Self.start.addingTimeInterval(12 * 3_600), noReport: .expired, lastReportAt: Self.start.addingTimeInterval(-3_600),
            bodyPrediction: .steady, rulesVersion: SceneConstants.Scene.CurrentEnergy.rulesVersion
        ))

        // An answer the snapshot holds but that comes after the opening (it cannot, in the app) is still not read.
        let ahead = try Harness()
        ahead.scene.snapshotResult = .success(Self.snapshotWithEnergy(answeredAt: Self.start.addingTimeInterval(60)))
        await ahead.model.load()
        let opened = ahead.model.checkInExposure(at: Self.start)
        #expect(opened.shadowSpirit?.source == .predicted && opened.shadowSpirit?.noReport == .notReported)

        // Locked: never the last scene, so no shadow either.
        let locked = try Harness(entitlement: .trialExpired(endedAt: Self.start.addingTimeInterval(-60)))
        locked.scene.snapshotResult = .success(snapshot)
        await locked.model.load()
        #expect(locked.model.checkInExposure(at: Self.start).shadowSpirit == nil)
    }

    @Test("Insights' neutral copies agree with SceneEngine: LP4-D5's bands, the correction window, sources and reasons")
    func shadowSpiritMirrorsTheEngine() {
        for energy in -1...7 {
            #expect(SpiritBand(energy: energy).map(CheckInExposure.shownSpirit) == CheckInExposure.Spirit(energy: energy), "\(energy)")
        }
        for band in SpiritBand.allCases {
            #expect(CheckInExposure.shownSpirit(band).depth == band.depth && CheckInExposure.shownSpirit(band).rawValue == band.rawValue)
        }
        #expect(SpiritShadowEvaluation.correctionWindow == SceneConstants.Scene.CurrentEnergy.correctionWindow)
        #expect(SceneConstants.Scene.CurrentEnergy.questionVersions.contains(SpiritShadowEvaluation.question.version))
        for source in SpiritReading.Source.allCases {
            #expect(CheckInExposure.shadowSource(source).rawValue == source.rawValue)
        }
        for reason in SpiritReading.NoReport.allCases {
            #expect(CheckInExposure.shadowNoReport(reason).rawValue == reason.rawValue)
        }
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
