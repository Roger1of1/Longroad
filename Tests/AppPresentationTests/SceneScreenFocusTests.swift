import AppCore
import FocusSession
import Foundation
import Testing
import VitalsCore
@testable import AppPresentation

/// 场景屏模型里的专注部分（阶段 6 Task 10）：会话条目与走动段的分段自评条（裁定 R-P6-11）、锁定时进行中的会话（R-P6-9）、结束弹层
///（自评开关、跳过的记忆）。全部经假端口，时钟注入。
@Suite("场景屏模型：会话面板、分段自评、结束弹层")
@MainActor
struct SceneScreenFocusTests {

    private static let start = Date(timeIntervalSince1970: 1_790_000_000)

    /// 一套假端口 + 模型；`defaults` 给了就用它（同一份 App Group 记忆，模拟重开 app）。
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

        init(defaults: SharedDefaults? = nil) throws {
            scene = FakeScenePort()
            focus = FakeFocusPort(defaults: try defaults ?? FakeDefaults.make())
            entitlement = FakeEntitlementPort(entitlement: .unlocked)
            whoop = FakeWhoopConnectionPort(state: .connected)
            health = FakeHealthAccessPort()
            settings = FakeSettingsPort()
            clock = FakeClock(SceneScreenFocusTests.start)
            model = SceneScreenModel(
                scene: scene, focus: focus, entitlement: entitlement, whoop: whoop, health: health, settings: settings,
                language: .en, now: clock.nowFunction, sleep: FakeClock.parkedSleep
            )
        }

        /// 时钟拨到起点后 `minutes` 分钟。
        func set(minutes: Double) {
            clock.advance(by: SceneScreenFocusTests.start.addingTimeInterval(minutes * 60).timeIntervalSince(clock.now))
        }

        func panel() -> FocusPanelState? {
            model.panel(at: clock.now, under: model.chrome)
        }

        var segmentWrites: [String] {
            focus.segmentRatings.map { "\($0.sessionID.uuidString)#\($0.readingIndex)=\($0.rating.rawValue)" }
        }
    }

    /// 25 / 5 的读书会话：读 0–25、走 25–30、读 30–55、走 55–60……
    private static func readingSession(id: UUID = UUID()) -> FocusSessionState {
        FocusSessionMachine.start(kind: .reading, at: start, statusTier: nil, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), id: id)
    }

    private static let cost = FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 27, hrCoverage: 0)

    // MARK: - The focus button's minutes ("Focus 40 min", D-UI-25)

    @Test("The focus button's minutes: none before the first read, then the day's; kept when a read fails, none during a workout")
    func buttonNamesTheDaysMinutes() async throws {
        let h = try Harness()
        #expect(h.model.focusMinutes == nil, "nothing read yet: Start focus")
        await h.model.load()
        #expect(h.model.focusMinutes == 40)

        h.focus.minutesResult = .success(25)
        await h.model.load()
        #expect(h.model.focusMinutes == 25, "the day has turned")

        h.focus.minutesResult = .failure(FakePortError.unscripted)
        await h.model.load()
        #expect(h.model.focusMinutes == 25, "a read that fails keeps the last ones")

        h.focus.minutesResult = .success(nil)
        await h.model.load()
        #expect(h.model.focusMinutes == nil, "a workout is recognised: its session has no stretches")
    }

    @Test("Back from Settings the focus button has the times set there, at once and not at the next minute's read")
    func buttonFollowsTheTimesSetInSettings() async throws {
        let h = try Harness()
        await h.model.load()
        h.focus.minutesResult = .success(35)
        h.model.otherSheetPresented = true
        await h.model.otherSheetDismissed()
        #expect(h.model.focusMinutes == 40, "a sheet is still up")
        h.model.otherSheetPresented = false
        await h.model.otherSheetDismissed()
        #expect(h.model.focusMinutes == 35)
    }

    @Test("A press hands over the minutes the button shows, also when a new reading of the day lands before the session begins; none shown, none said")
    func pressHandsOverWhatTheButtonShows() async throws {
        let h = try Harness()
        h.focus.startResult = .success(Self.readingSession())
        await h.model.startFocus()
        #expect(h.focus.startedMinutes == [nil], "Start focus: no number was read yet")

        let again = try Harness()
        again.focus.startResult = .success(Self.readingSession())
        await again.model.load()
        again.focus.beforeAllowing = { [focus = again.focus, model = again.model] in
            focus.minutesResult = .success(25)
            await model.load()
        }
        await again.model.startFocus()
        #expect(again.model.focusMinutes == 25, "the day has turned meanwhile")
        #expect(again.focus.startedMinutes == [40], "what stood under the finger")
    }

    // MARK: - Focus taught at its first use (U-10)

    @Test("Focus's first-use lines show on the reading stretch until a walk has begun; then the preference is written once, for good")
    func firstUseUntilTheFirstWalk() async throws {
        let h = try Harness()
        h.focus.session = Self.readingSession()
        await h.model.load()
        #expect(h.model.showsFocusFirstUse(h.panel()), "the first reading stretch teaches focus")
        #expect(!h.settings.preferences.focusIntroduced)

        h.set(minutes: 26)
        await h.model.load()
        #expect(h.settings.preferences.focusIntroduced, "the walk has begun: written")
        #expect(!h.model.showsFocusFirstUse(h.panel()), "not on the walk")

        h.set(minutes: 31)
        await h.model.load()
        #expect(!h.model.showsFocusFirstUse(h.panel()), "not on the next reading stretch either")
        #expect(h.settings.calls.filter { $0 == "updatePreferences" }.count == 1, "written once")
    }

    @Test("\"Remind me then\" is offered on the first stretch whether the person was never asked or put it off, and gone once asked")
    func walkReminderIsOfferedOnce() async throws {
        for choice in [nil, NotificationChoice.deferred] {
            let h = try Harness()
            h.settings.preferences.notificationChoice = choice
            #expect(!h.model.offersWalkReminder(h.panel()), "no session")
            h.focus.session = Self.readingSession()
            await h.model.load()
            #expect(h.model.offersWalkReminder(h.panel()))

            #expect(await h.model.remindOfWalks() == .asked)
            await h.model.returnedToApp()
            #expect(h.focus.calls.filter { $0 == "remindOfWalks" }.count == 1, "asked: coming back to the app asks nothing more")
            // The composition root records that the person was asked (`AppEnvironment.requestNotificationAuthorization`).
            h.settings.preferences.notificationChoice = .requested
            #expect(!h.model.offersWalkReminder(h.panel()))
        }

        let walked = try Harness()
        walked.settings.preferences.notificationChoice = .deferred
        walked.focus.session = Self.readingSession()
        await walked.model.load()
        walked.set(minutes: 26)
        await walked.model.load()
        #expect(!walked.model.offersWalkReminder(walked.panel()), "not on the walk")
        walked.set(minutes: 31)
        await walked.model.load()
        #expect(!walked.model.offersWalkReminder(walked.panel()), "nor after it")
    }

    /// Until later on 25 December 2026 the link did nothing then and disappeared: the system asks only once, and remembers the answer
    /// through a Delete All Data.
    @Test("Refused in the system settings: the view is sent there, the offer stays, and the way back tries again, once")
    func walkReminderWhereTheSystemRefuses() async throws {
        let h = try Harness()
        h.focus.session = Self.readingSession()
        await h.model.load()
        h.focus.walkReminder = .refused
        #expect(await h.model.remindOfWalks() == .refused, "the view opens Longroad's page in the system settings")
        #expect(h.model.offersWalkReminder(h.panel()), "nothing was noted")

        // Back without having allowed them: tried once, and the offer still stands.
        await h.model.returnedToApp()
        await h.model.returnedToApp()
        #expect(h.focus.calls.filter { $0 == "remindOfWalks" }.count == 2)
        #expect(h.model.offersWalkReminder(h.panel()))

        // Allowed there: the way back announces the walks, and leads nowhere again.
        #expect(await h.model.remindOfWalks() == .refused)
        h.focus.walkReminder = .asked
        await h.model.returnedToApp()
        await h.model.returnedToApp()
        #expect(h.focus.calls.filter { $0 == "remindOfWalks" }.count == 4)
    }

    // MARK: - 分段自评条

    @Test("分段自评条：走动段出现；点一次 → rateSegment 一次（会话, 刚结束的读段）并收起；同一条再点不再写；下一个走动段又出现")
    func segmentStripRatesOnceAndCollapses() async throws {
        let h = try Harness()
        let session = Self.readingSession()
        h.focus.session = session
        await h.model.load()

        h.set(minutes: 10)
        #expect(h.panel()?.segmentRating == nil, "读段里没有自评条")

        h.set(minutes: 26)
        let first = try #require(h.panel()?.segmentRating)
        #expect(first == SegmentRatingPrompt(sessionID: session.id, readingIndex: 0))

        let four = try #require(SelfRating(rawValue: 4))
        await h.model.rateSegment(first, rating: four)
        #expect(h.segmentWrites == ["\(session.id.uuidString)#0=4"])
        #expect(h.panel()?.segmentRating == nil, "点一次即收起")
        #expect(h.panel() != nil, "面板本身还在（计时与 End）")

        let one = try #require(SelfRating(rawValue: 1))
        await h.model.rateSegment(first, rating: one)
        #expect(h.segmentWrites == ["\(session.id.uuidString)#0=4"], "同一条再点不再写")

        h.set(minutes: 56)
        let second = try #require(h.panel()?.segmentRating)
        #expect(second == SegmentRatingPrompt(sessionID: session.id, readingIndex: 1))
        let two = try #require(SelfRating(rawValue: 2))
        await h.model.rateSegment(second, rating: two)
        #expect(h.segmentWrites == ["\(session.id.uuidString)#0=4", "\(session.id.uuidString)#1=2"])
    }

    @Test("分段自评写到画出来时对着的那个读段：走动段结束后才点到，也写刚才那一段（不在点按时重算）")
    func segmentRatingUsesThePromptThatWasShown() async throws {
        let h = try Harness()
        let session = Self.readingSession()
        h.focus.session = session
        await h.model.load()

        h.set(minutes: 29.9)
        let shown = try #require(h.panel()?.segmentRating)
        h.set(minutes: 31)
        #expect(h.panel()?.segmentRating == nil, "已进下一个读段：自评条不再画")
        let three = try #require(SelfRating(rawValue: 3))
        await h.model.rateSegment(shown, rating: three)
        #expect(h.segmentWrites == ["\(session.id.uuidString)#0=3"])
    }

    @Test("分段自评条：设置里关掉自评不出；运动会话不出")
    func segmentStripRespectsSettingAndKind() async throws {
        let h = try Harness()
        h.focus.session = Self.readingSession()
        await h.model.load()
        h.set(minutes: 26)
        #expect(h.panel()?.segmentRating != nil)
        h.settings.preferences.selfRatingEnabled = false
        #expect(h.panel()?.segmentRating == nil)
        #expect(h.panel() != nil)

        let exercise = try Harness()
        exercise.focus.session = FocusSessionMachine.start(
            kind: .exercise, at: Self.start, statusTier: nil, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), id: UUID()
        )
        await exercise.model.load()
        exercise.set(minutes: 26)
        #expect(exercise.panel()?.progress.stage == .exercising)
        #expect(exercise.panel()?.segmentRating == nil)
    }

    // MARK: - 锁定与未判定（R-P6-9、R-P6-23）

    @Test("锁定时进行中的会话照样有会话条目、可结束、可分段自评（R-P6-9）；Start focus 开付费墙、不开新会话也不结束；未判定时没有会话条目")
    func lockedSessionCanEndAndRate() async throws {
        let h = try Harness()
        var session = Self.readingSession()
        h.focus.session = session
        h.entitlement.entitlement = .trialExpired(endedAt: Self.start)
        await h.model.load()
        #expect(h.model.chrome.isLocked)

        h.set(minutes: 26)
        let prompt = try #require(h.panel()?.segmentRating)
        let five = try #require(SelfRating(rawValue: 5))
        await h.model.rateSegment(prompt, rating: five)
        #expect(h.segmentWrites == ["\(session.id.uuidString)#0=5"])

        await h.model.startFocus()
        #expect(h.model.paywallRequested && !h.focus.calls.contains("endFocus"), "锁定时开始只开付费墙，不当结束")
        #expect(!h.focus.calls.contains { $0.hasPrefix("startFocus") }, "不开新会话")

        FocusSessionMachine.end(&session, at: h.clock.now, reason: .user)
        h.focus.endResult = .success((state: session, cost: Self.cost))
        await h.model.endFocus()
        #expect(h.focus.calls.contains("endFocus"))
        #expect(h.model.endSheet?.sessionID == session.id)

        // 权益未判定（冷启动那几秒）：不放出会话面板。
        let pending = try Harness()
        pending.focus.session = Self.readingSession()
        pending.entitlement.entitlement = nil
        pending.entitlement.cached = .unlocked
        await pending.model.load()
        pending.set(minutes: 26)
        #expect(pending.model.chrome.isPendingEntitlement)
        #expect(pending.panel() == nil)
    }

    // MARK: - 结束弹层

    @Test("结束弹层：自评开 → 请求自评（五个小人 + Skip）；关 → 只有 OK")
    func endSheetFollowsSelfRatingSetting() async throws {
        for enabled in [true, false] {
            let h = try Harness()
            h.settings.preferences.selfRatingEnabled = enabled
            var session = Self.readingSession()
            h.focus.session = session
            await h.model.load()
            h.set(minutes: 27)
            FocusSessionMachine.end(&session, at: h.clock.now, reason: .user)
            h.focus.endResult = .success((state: session, cost: Self.cost))
            await h.model.endFocus()
            let sheet = try #require(h.model.endSheet)
            #expect(sheet.asksForRating == enabled, "自评\(enabled ? "开" : "关")")
            #expect(sheet.sentence == FocusCostCalculator.sentence(Self.cost, language: .en))
        }
    }

    @Test("结束弹层：Skip 记进 RatingPromptMemory，保留期内重开 app 不再补弹；没跳过的照常补弹")
    func skippedSheetIsNotPresentedAgain() async throws {
        var ended = Self.readingSession()
        FocusSessionMachine.end(&ended, at: Self.start.addingTimeInterval(-60), reason: .user)
        ended.cost = Self.cost
        let defaults = try FakeDefaults.make()

        // 别处结束、还没自评：打开 app 补弹；Skip（弹层收起）记进 App Group。
        let first = try Harness(defaults: defaults)
        first.focus.session = ended
        await first.model.load()
        #expect(first.model.endSheet?.sessionID == ended.id)
        first.model.endSheet = nil
        first.model.endSheetDismissed()
        #expect(first.focus.ratingMemory.dismissedSessionIDs(at: first.clock.now).contains(ended.id))

        // 重开 app（新模型、同一份 App Group）：不再补弹。
        let reopened = try Harness(defaults: defaults)
        reopened.focus.session = ended
        await reopened.model.load()
        #expect(reopened.model.endSheet == nil)

        // 对照：没有跳过记忆的那份 App Group 照常补弹。
        let control = try Harness()
        control.focus.session = ended
        await control.model.load()
        #expect(control.model.endSheet?.sessionID == ended.id)
    }

    // MARK: - The session-end sheet waits for another sheet

    /// A reading session that ended a minute before `start` elsewhere (widget, Shortcut, timeout), cost computed, not rated.
    private static func endedElsewhere() -> FocusSessionState {
        var ended = readingSession()
        FocusSessionMachine.end(&ended, at: start.addingTimeInterval(-60), reason: .user)
        ended.cost = cost
        return ended
    }

    @Test("A summary that arrives while another sheet is up (Settings) waits, opens after that sheet has closed, and opens exactly once")
    func summaryWaitsForAnotherSheet() async throws {
        let h = try Harness()
        await h.model.load()
        h.model.otherSheetPresented = true
        let ended = Self.endedElsewhere()
        h.focus.session = ended
        await h.model.load()
        #expect(h.model.endSheet == nil, "SwiftUI would drop a second sheet")
        h.set(minutes: 1)
        await h.model.load()
        #expect(h.model.endSheet == nil, "every reload while Settings is up keeps it waiting")

        h.model.otherSheetPresented = false
        await h.model.otherSheetDismissed()
        #expect(h.model.endSheet?.sessionID == ended.id)
        #expect(h.model.endSheet?.asksForRating == true)

        // Shown once: closed without a rating, it does not come back on a reload or when another sheet opens and closes.
        h.model.endSheet = nil
        await h.model.load()
        #expect(h.model.endSheet == nil)
        h.model.otherSheetPresented = true
        await h.model.load()
        h.model.otherSheetPresented = false
        await h.model.otherSheetDismissed()
        #expect(h.model.endSheet == nil)
    }

    @Test("End focus whose reply comes back while another sheet has opened: its summary (OK only, self-rating off) is held and opens after that sheet closes")
    func endFocusSummaryWaitsForAnotherSheet() async throws {
        let h = try Harness()
        h.settings.preferences.selfRatingEnabled = false
        var session = Self.readingSession()
        h.focus.session = session
        await h.model.load()
        h.set(minutes: 27)
        FocusSessionMachine.end(&session, at: h.clock.now, reason: .user)
        session.cost = Self.cost
        h.focus.session = session
        h.focus.endResult = .success((state: session, cost: Self.cost))
        h.model.otherSheetPresented = true
        await h.model.endFocus()
        #expect(h.model.endSheet == nil)

        h.model.otherSheetPresented = false
        await h.model.otherSheetDismissed()
        let sheet = try #require(h.model.endSheet)
        #expect(sheet.sessionID == session.id && !sheet.asksForRating)
    }

    @Test("A held summary that is no longer due does not open when the other sheet closes: rated on the Live Activity meanwhile, past the 15 minutes, or a newer session")
    func heldSummaryNoLongerDue() async throws {
        let rated = try Harness()
        rated.model.otherSheetPresented = true
        var ended = Self.endedElsewhere()
        rated.focus.session = ended
        await rated.model.load()
        ended.selfRating = SelfRating(rawValue: 4)
        rated.focus.session = ended
        await rated.model.load()
        rated.model.otherSheetPresented = false
        await rated.model.otherSheetDismissed()
        #expect(rated.model.endSheet == nil, "rated meanwhile")

        let late = try Harness()
        late.model.otherSheetPresented = true
        late.focus.session = Self.endedElsewhere()
        await late.model.load()
        late.set(minutes: 15)
        late.model.otherSheetPresented = false
        await late.model.otherSheetDismissed()
        #expect(late.model.endSheet == nil, "16 minutes after the end")

        let newer = try Harness()
        newer.model.otherSheetPresented = true
        newer.focus.session = Self.endedElsewhere()
        await newer.model.load()
        newer.focus.session = Self.readingSession()
        await newer.model.load()
        newer.model.otherSheetPresented = false
        await newer.model.otherSheetDismissed()
        #expect(newer.model.endSheet == nil, "a newer session is in progress")
    }

    @Test("Closing the other sheet re-reads the session before a summary opens: a Live Activity rating no reload has seen keeps the held summary closed; an end no reload has seen opens its summary")
    func otherSheetDismissalReadsTheSessionFirst() async throws {
        // The session ends in the widget while Settings is up: the reload holds its summary.
        let rated = try Harness()
        rated.model.otherSheetPresented = true
        var ended = Self.endedElsewhere()
        rated.focus.session = ended
        await rated.model.load()
        #expect(rated.model.endSheet == nil)
        // Rated on the Lock Screen: the service has the rating, and nothing reloads Home (no `sceneRevision` bump) before
        // Settings closes, well inside the minute of `keepFresh()`.
        ended.selfRating = SelfRating(rawValue: 4)
        rated.focus.session = ended
        let readsBefore = rated.focus.calls.filter { $0 == "currentSession" }.count
        rated.model.otherSheetPresented = false
        await rated.model.otherSheetDismissed()
        #expect(rated.focus.calls.filter { $0 == "currentSession" }.count == readsBefore + 1, "one re-read on the dismissal")
        #expect(rated.model.endSheet == nil, "never asks for a rating already given")

        // The session ends elsewhere while Settings is up, and no reload sees it before Settings closes: its summary opens then.
        let unseen = try Harness()
        var session = Self.readingSession()
        unseen.focus.session = session
        await unseen.model.load()
        unseen.model.otherSheetPresented = true
        unseen.set(minutes: 27)
        FocusSessionMachine.end(&session, at: unseen.clock.now, reason: .user)
        session.cost = Self.cost
        unseen.focus.session = session
        unseen.model.otherSheetPresented = false
        await unseen.model.otherSheetDismissed()
        #expect(unseen.model.endSheet?.sessionID == session.id)
        #expect(unseen.model.endSheet?.asksForRating == true)

        // Still up (another sheet took its place): nothing is read and nothing opens.
        let stillUp = try Harness()
        stillUp.focus.session = Self.endedElsewhere()
        stillUp.model.otherSheetPresented = true
        await stillUp.model.otherSheetDismissed()
        #expect(stillUp.focus.calls.isEmpty && stillUp.model.endSheet == nil)
    }
}
