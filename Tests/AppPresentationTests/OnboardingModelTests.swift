import AppCore
import AppPresentation
import Foundation
import Ingestion
import SceneEngine
import Testing
import VitalsCore

/// 首启引导的模型（阶段 6 第 3.2 节、裁定 R-P6-20、R-P6-21；附录 C R-P6-34）：试用一步按权益出现（未判定按未放行）、各步的主按钮与
/// 「以后再说」、夜间数据一步的两条路（选 Apple Watch 只改 `nightSource`）、通知、试用、收尾只调一次、DEBUG 起始一步、价值说明的示例。
/// Since 23 October 2026 the tour is one page and the profile is a section of the Health page (Roger: onboarding cut to 5–6 pages).
/// 假端口见 `Fakes/`。
@Suite("首启引导模型")
@MainActor
struct OnboardingModelTests {

    static let at = Date(timeIntervalSince1970: 1_800_000_000)
    static let unlock = EntitlementProductInfo(product: .unlock, displayName: "Unlock Longroad", displayPrice: "$12.99")
    static let trial = EntitlementProductInfo(product: .trial, displayName: "14-day Trial", displayPrice: "$0.00")

    /// 一组假端口与用它们建的模型。
    struct Harness {
        let model: OnboardingModel
        let onboarding: FakeOnboardingPort
        let whoop: FakeWhoopConnectionPort
        let health: FakeHealthAccessPort
        let notifications: FakeNotificationPermissionPort
        let entitlements: FakeEntitlementPort
        let settings: FakeSettingsPort
    }

    static func harness(
        start: OnboardingStep? = nil,
        entitlement: EntitlementState? = .trialAvailable,
        whoopState: WhoopConnectionState = .notConfigured,
        storedNightSource: NightSource? = nil,
        whoopAvailable: Bool = true,
        purchasesAvailable: Bool = true,
        startsOnSample: Bool = false
    ) -> Harness {
        let onboarding = FakeOnboardingPort()
        let whoop = FakeWhoopConnectionPort(state: whoopState)
        let health = FakeHealthAccessPort()
        let notifications = FakeNotificationPermissionPort()
        let entitlements = FakeEntitlementPort(entitlement: entitlement)
        entitlements.productsResult = .success([unlock, trial])
        let settings = FakeSettingsPort()
        settings.profileSettings = ProfileSettings(lifeTableRegion: "US", nightSource: storedNightSource)
        let model = OnboardingModel(
            onboarding: onboarding, whoop: whoop, health: health, notifications: notifications, entitlements: entitlements,
            settings: settings, whoopAvailable: whoopAvailable, purchasesAvailable: purchasesAvailable, startsOnSample: startsOnSample,
            start: start
        )
        return Harness(
            model: model, onboarding: onboarding, whoop: whoop, health: health, notifications: notifications,
            entitlements: entitlements, settings: settings
        )
    }

    // MARK: - 试用一步出不出现

    @Test("流程：已放行（试用中 / 已解锁）时没有 trial 步；权益未判定时有；试用用过（锁定）时也有")
    func trialStepFollowsEntitlement() {
        for admitted in [EntitlementState.trialActive(until: Self.at), .unlocked] {
            let model = Self.harness(entitlement: admitted).model
            #expect(!model.showsTrial, "\(admitted)")
            #expect(!model.steps.contains(.trial), "\(admitted)")
        }
        let pending = Self.harness(entitlement: nil).model
        #expect(pending.showsTrial, "未判定按未放行：宁可多一步，不跳过试用")
        #expect(pending.steps == [.tour, .whoop, .health, .notifications, .trial, .finale])
        for locked in [EntitlementState.trialAvailable, .trialExpired(endedAt: Self.at), .revoked(at: Self.at)] {
            #expect(Self.harness(entitlement: locked).model.steps.contains(.trial), "\(locked)")
        }
    }

    @Test("流程：通知之后按此刻的权益决定进不进试用；检测到 WHOOP 步数写入时健康（与档案）之后插那一步")
    func advancingFollowsLiveFacts() {
        let admitted = Self.harness(start: .notifications, entitlement: .unlocked)
        admitted.model.deferNotifications()
        #expect(admitted.model.step == .finale)

        let locked = Self.harness(start: .notifications, entitlement: nil)
        locked.model.deferNotifications()
        #expect(locked.model.step == .trial)

        let writes = Self.harness(start: .health)
        writes.health.hasWhoopStepWrites = true
        writes.model.advance()
        #expect(writes.model.step == .whoopWrites)
        writes.model.advance()
        #expect(writes.model.step == .notifications)
    }

    // MARK: - 前进与后退

    @Test("模型：back 在第一步是空操作；advance 在 finale 是空操作")
    func boundaries() {
        let first = Self.harness().model
        #expect(first.step == .tour)
        #expect(!first.canGoBack)
        first.back()
        #expect(first.step == .tour)

        let last = Self.harness(start: .finale).model
        last.advance()
        #expect(last.step == .finale)
    }

    @Test("价值说明一页（23 October 2026）：Continue 直接进夜间数据一步；从夜间数据退回落在价值说明")
    func tourIsOnePage() {
        let model = Self.harness().model
        model.advance()
        #expect(model.step == .whoop)
        model.back()
        #expect(model.step == .tour)
        #expect(!model.canGoBack)
    }

    @Test("健康与档案一页：健康之后（Not now 或请求过之后的 Continue）直接到通知，没有档案一页；从通知退回落在健康")
    func profileIsOnTheHealthPage() async {
        let skipped = Self.harness(start: .health)
        skipped.model.notNow()
        #expect(skipped.model.step == .notifications)
        skipped.model.back()
        #expect(skipped.model.step == .health)

        let requested = Self.harness(start: .health)
        await requested.model.healthAccess.load()
        await requested.model.performPrimary()
        #expect(requested.model.step == .health, "Allow access 之后停在这一页看「About you」")
        await requested.model.performPrimary()
        #expect(requested.model.step == .notifications)
    }

    @Test("页码（A8：不带总数）：价值说明 1、夜间数据 2、健康与档案 3；往前走一页加一、往回退一页减一；WHOOP 写步数时通知挪到第 5 页")
    func pageNumberFollowsTheFlow() {
        let model = Self.harness().model
        #expect(model.pageNumber == 1)
        model.advance()
        #expect(model.step == .whoop && model.pageNumber == 2)
        model.back()
        #expect(model.step == .tour && model.pageNumber == 1)

        #expect(Self.harness(start: .health).model.pageNumber == 3)
        #expect(Self.harness(start: .profile).model.pageNumber == 3, "档案在健康那一页")
        #expect(Self.harness(start: .notifications).model.pageNumber == 4)
        let writes = Self.harness(start: .notifications)
        writes.health.hasWhoopStepWrites = true
        #expect(writes.model.pageNumber == 5, "步数写入一步在前面占了第 4 页")

        #expect(Self.harness(start: .finale, entitlement: .unlocked).model.pageNumber == 5, "已放行：没有试用一页")
        #expect(Self.harness(start: .finale, entitlement: .trialAvailable).model.pageNumber == 6)
    }

    @Test("模型：从中间一步启动（DEBUG -DVStep）按给定步开始；profile 开在健康那一页")
    func startsAtGivenStep() {
        for step in OnboardingStep.allCases where step != .profile {
            #expect(Self.harness(start: step).model.step == step)
        }
        #expect(Self.harness(start: .profile).model.step == .health)
        #expect(Self.harness(start: nil).model.step == OnboardingFlow.first)
    }

    // MARK: - 主按钮与「以后再说」

    @Test("主按钮：whoop 步未连 → connect、已连 → continueWithWhoop；health 步未请求 → allowHealth、已请求 → next")
    func primaryActionsForConnections() async {
        let fresh = Self.harness(start: .whoop)
        #expect(fresh.model.primaryAction == .connect)
        fresh.whoop.whoopState = .connected
        #expect(fresh.model.primaryAction == .continueWithWhoop)

        let health = Self.harness(start: .health)
        await health.model.healthAccess.load()
        #expect(health.model.primaryAction == .allowHealth)
        await health.model.healthAccess.request()
        #expect(health.model.primaryAction == .next)

        for step in [OnboardingStep.tour, .whoopWrites] {
            #expect(Self.harness(start: step).model.primaryAction == .next, "\(step)")
        }
        #expect(Self.harness(start: .notifications).model.primaryAction == .allowNotifications)
        #expect(Self.harness(start: .finale).model.primaryAction == .finish)
    }

    @Test("主按钮：trial 步 trialAvailable → startTrial、试用用过 → unlock（读到商品前后一致）")
    func primaryActionsForTrial() async {
        let available = Self.harness(start: .trial, entitlement: .trialAvailable)
        #expect(available.model.primaryAction == .startTrial)
        await available.model.paywall.load()
        #expect(available.model.primaryAction == .startTrial)

        for used in [EntitlementState.trialExpired(endedAt: Self.at), .revoked(at: Self.at)] {
            let harness = Self.harness(start: .trial, entitlement: used)
            #expect(harness.model.primaryAction == .unlock, "\(used)")
            await harness.model.paywall.load()
            #expect(harness.model.primaryAction == .unlock, "\(used)")
        }
    }

    @Test("试用一页给试用还是解锁不看当前一步：Not Now 翻走之后照旧（离开的一页不跟着换标题）")
    func offersTrialIgnoresStep() async {
        let available = Self.harness(start: .trial, entitlement: .trialAvailable)
        await available.model.paywall.load()
        #expect(available.model.offersTrial)
        available.model.notNow()
        #expect(available.model.step == .finale)
        #expect(available.model.offersTrial)

        let used = Self.harness(start: .trial, entitlement: .trialExpired(endedAt: Self.at))
        #expect(!used.model.offersTrial, "商品还没读到：按权益猜")
        used.model.notNow()
        #expect(used.model.step == .finale)
        #expect(!used.model.offersTrial)
    }

    @Test("Not Now：tour、whoop（两条路都没有）、whoopWrites、finale 没有；health（未请求，with About you）、notifications、trial 有")
    func notNowOnlyForPermissionsAndPurchase() async {
        for step in [OnboardingStep.tour, .whoop, .whoopWrites, .finale] {
            #expect(!Self.harness(start: step).model.offersNotNow, "\(step)")
        }
        let appleWatch = Self.harness(start: .whoop)
        appleWatch.model.chooseAppleWatch()
        #expect(!appleWatch.model.offersNotNow, "夜间数据一步两条路必选一条（R-P6-34）")

        for step in [OnboardingStep.health, .notifications, .trial] {
            #expect(Self.harness(start: step).model.offersNotNow, "\(step)")
        }
        let requested = Self.harness(start: .health)
        requested.health.requested = true
        await requested.model.healthAccess.load()
        #expect(!requested.model.offersNotNow, "请求过之后只有 Continue")
    }

    // MARK: - 夜间数据（R-P6-34）

    @Test("夜间数据：选 Apple Watch → 同一步的说明 + Continue；Continue 只改 nightSource（.appleWatch）写一次，再进健康一步")
    func appleWatchPathWritesOnlyNightSource() {
        let harness = Self.harness(start: .whoop)
        let before = harness.settings.profileSettings
        #expect(harness.model.nightPath == .whoop)
        harness.model.chooseAppleWatch()
        #expect(harness.model.nightPath == .appleWatch)
        #expect(harness.model.step == .whoop, "说明在同一步里")
        #expect(harness.model.primaryAction == .continueWithAppleWatch)
        #expect(harness.settings.calls.isEmpty, "选路不写设置，Continue 才写")

        harness.model.continueWithAppleWatch()
        #expect(harness.settings.calls == ["updateProfileSettings"])
        var expected = before
        expected.nightSource = .appleWatch
        #expect(harness.settings.profileSettings == expected, "只改 nightSource 一项")
        #expect(harness.model.step == .health)
        #expect(harness.whoop.calls.isEmpty, "Apple Watch 路不碰 WHOOP")
    }

    @Test("夜间数据：WHOOP 路没连上时 Continue 不往下走；连上之后 Continue 进健康一步、不写设置")
    func whoopPathNeedsConnection() async {
        let harness = Self.harness(start: .whoop)
        harness.model.continueWithWhoop()
        #expect(harness.model.step == .whoop, "没连上不能往下走（没有 Not Now）")

        harness.model.connection.clientID = "client"
        await harness.model.performPrimary()
        #expect(harness.whoop.calls == ["saveWhoopCredentials", "connectWhoop"])
        #expect(harness.model.primaryAction == .continueWithWhoop)
        #expect(harness.model.step == .whoop, "连上之后停在这一步看结果，Continue 才走")

        await harness.model.performPrimary()
        #expect(harness.model.step == .health)
        #expect(harness.settings.calls.isEmpty, "WHOOP 路不写夜间来源")
    }

    @Test("夜间数据：已连 WHOOP 直接 Continue（不再连接、不写设置）")
    func alreadyConnectedContinues() async {
        let harness = Self.harness(start: .whoop, whoopState: .connected)
        #expect(harness.model.primaryAction == .continueWithWhoop)
        await harness.model.performPrimary()
        #expect(harness.model.step == .health)
        #expect(!harness.whoop.calls.contains("connectWhoop"))
        #expect(harness.settings.calls.isEmpty)
    }

    @Test("夜间数据：之前选过 Apple Watch 从 Apple Watch 路开始；改走 WHOOP 并连上后 Continue 把那次选择清回 nil（只改这一项）")
    func returningToWhoopClearsEarlierChoice() async {
        let harness = Self.harness(start: .whoop, whoopState: .connected, storedNightSource: .appleWatch)
        #expect(harness.model.nightPath == .appleWatch)
        #expect(harness.model.primaryAction == .continueWithAppleWatch)
        harness.model.chooseWhoop()
        #expect(harness.model.primaryAction == .continueWithWhoop)
        await harness.model.performPrimary()
        #expect(harness.settings.calls == ["updateProfileSettings"])
        #expect(harness.settings.profileSettings == ProfileSettings(lifeTableRegion: "US", nightSource: nil))
        #expect(harness.model.step == .health)
    }

    // MARK: - Public build (docs/plans/2026-10-22-public-release-apple-watch-only.md)

    @Test("Public build: the night step starts and stays on the Apple Watch path, even with a connected WHOOP or a stored WHOOP choice")
    func publicBuildHasOnlyTheAppleWatchPath() async {
        for (state, stored) in [(WhoopConnectionState.notConfigured, NightSource?.none), (.connected, .whoop), (.credentialsSaved, nil)] {
            let harness = Self.harness(start: .whoop, whoopState: state, storedNightSource: stored, whoopAvailable: false)
            #expect(!harness.model.whoopAvailable)
            #expect(harness.model.nightPath == .appleWatch, "\(state)")
            #expect(harness.model.primaryAction == .continueWithAppleWatch, "never connect, never continueWithWhoop")
            harness.model.chooseWhoop()
            #expect(harness.model.nightPath == .appleWatch, "no WHOOP path to choose")
            harness.model.continueWithWhoop()
            #expect(harness.model.step == .whoop, "continueWithWhoop is a no-op")
            await harness.model.performPrimary()
            #expect(harness.model.step == .health)
            #expect(harness.whoop.calls.isEmpty, "the public build never calls the WHOOP port")
            #expect(harness.settings.profileSettings.nightSource == .appleWatch)
        }
    }

    @Test("Public build: no duplicate-steps step, even when Health reports WHOOP writing steps; page numbers follow")
    func publicBuildSkipsWhoopWrites() {
        let harness = Self.harness(start: .health, entitlement: nil, whoopAvailable: false)
        harness.health.hasWhoopStepWrites = true
        #expect(harness.model.steps == [.tour, .whoop, .health, .notifications, .trial, .finale])
        harness.model.advance()
        #expect(harness.model.step == .notifications)
        let internalBuild = Self.harness(start: .health, entitlement: nil)
        internalBuild.health.hasWhoopStepWrites = true
        #expect(internalBuild.model.steps.contains(.whoopWrites), "the internal build keeps the step")
    }

    // MARK: - Purchase-free build (the Beta and Internal configurations, 27 October 2026)

    @Test("Purchase-free build: no trial step in any entitlement state, pending and locked included; the Beta flow is five pages")
    func purchaseFreeBuildHasNoTrialStep() {
        let at = Self.at
        let states: [EntitlementState?] = [
            nil, .trialAvailable, .trialActive(until: at), .trialExpired(endedAt: at), .unlocked, .revoked(at: at),
        ]
        for state in states {
            let model = Self.harness(entitlement: state, whoopAvailable: false, purchasesAvailable: false).model
            #expect(!model.purchasesAvailable)
            #expect(!model.showsTrial, "\(String(describing: state))")
            #expect(model.steps == [.tour, .whoop, .health, .notifications, .finale], "\(String(describing: state))")
        }
    }

    @Test("Purchase-free build: notifications go on to the finale (Allow and Not now); the finale is page 5")
    func purchaseFreeBuildGoesFromNotificationsToFinale() async {
        let allow = Self.harness(start: .notifications, entitlement: nil, purchasesAvailable: false)
        await allow.model.performPrimary()
        #expect(allow.model.step == .finale)
        #expect(allow.model.pageNumber == 5)

        let later = Self.harness(start: .notifications, entitlement: .trialExpired(endedAt: Self.at), purchasesAvailable: false)
        later.model.notNow()
        #expect(later.model.step == .finale)
        #expect(later.entitlements.calls.isEmpty, "the purchase-free build never asks the entitlement port to buy, restore or list products")
    }

    @Test("Purchase-free build: a DEBUG start on the trial step opens the finale; trial, unlock and restore are no-ops")
    func purchaseFreeBuildCannotReachTheTrialStep() async {
        let harness = Self.harness(start: .trial, entitlement: .trialAvailable, purchasesAvailable: false)
        #expect(harness.model.step == .finale)
        #expect(harness.model.primaryAction == .finish)
        await harness.model.startTrial()
        await harness.model.unlock()
        await harness.model.restore()
        #expect(harness.model.step == .finale)
        #expect(harness.entitlements.calls.isEmpty)
        #expect(Self.harness(start: .trial, purchasesAvailable: true).model.step == .trial, "builds with the purchase keep the step")
    }

    @Test("夜间数据：别的步里选路是空操作")
    func choosingPathOnlyOnNightStep() {
        let model = Self.harness(start: .health).model
        model.chooseAppleWatch()
        #expect(model.nightPath == .whoop)
        model.continueWithAppleWatch()
        #expect(model.step == .health)
    }

    // MARK: - 通知

    @Test("通知步：Allow → requestNotificationAuthorization 一次；Not Now → deferNotificationAuthorization 一次、不申请")
    func notificationsStep() async {
        let allow = Self.harness(start: .notifications)
        await allow.model.performPrimary()
        #expect(allow.notifications.calls == ["requestNotificationAuthorization"])
        #expect(allow.model.step == .trial)

        let later = Self.harness(start: .notifications)
        later.model.notNow()
        #expect(later.notifications.calls == ["deferNotificationAuthorization"])
        #expect(later.model.step == .trial)
    }

    // MARK: - 试用

    @Test("试用：Start Free Trial → 购买试用 → 权益放行即进收尾；Not Now 不买、进收尾")
    func trialStep() async {
        let harness = Self.harness(start: .trial)
        await harness.model.paywall.load()
        harness.entitlements.purchaseResult = .success(.purchased)
        harness.entitlements.onPurchase = { _ in harness.entitlements.entitlement = .trialActive(until: Self.at) }
        await harness.model.performPrimary()
        #expect(harness.entitlements.calls.contains("purchase(\(EntitlementProduct.trial.rawValue))"))
        #expect(harness.model.paywall.phase == .done)
        #expect(harness.model.step == .finale, "没有「试用已开始」那一页：权益放行即翻到收尾（D-UI-10 第 12 条）")
        #expect(!harness.model.steps.contains(.trial), "放行之后序列里没有试用一步")
        #expect(harness.model.pageNumber == 5, "试用一页从序列里拿掉，收尾接在通知（第 4 页）之后")

        let skipped = Self.harness(start: .trial)
        await skipped.model.paywall.load()
        skipped.model.notNow()
        #expect(skipped.model.step == .finale)
        #expect(!skipped.entitlements.calls.contains { $0.hasPrefix("purchase(") })
    }

    @Test("试用：转换回调晚于购买返回时，权益放行之后由 trialPhaseChanged 进收尾")
    func trialAdvancesWhenAccessArrivesLater() async {
        let harness = Self.harness(start: .trial)
        await harness.model.paywall.load()
        harness.entitlements.purchaseResult = .success(.purchased)
        await harness.model.startTrial()
        #expect(harness.model.step == .trial, "成交但权益还没到：停在试用一步")
        #expect(harness.model.isBusy)
        harness.entitlements.entitlement = .trialActive(until: Self.at)
        harness.model.trialPhaseChanged()
        #expect(harness.model.step == .finale)
    }

    @Test("试用：交易先到、权益转为试用中，试用一页进行中与翻到收尾之后照旧是试用（页名、标题、条款不换成解锁）")
    func trialPageKeepsTrialWordingThroughPurchase() async {
        let harness = Self.harness(start: .trial)
        let model = harness.model
        let port = harness.entitlements
        await model.paywall.load()
        port.purchaseResult = .success(.purchased)
        port.holdsCalls = true
        let purchase = Task { await model.startTrial() }
        while !port.calls.contains("purchase(\(EntitlementProduct.trial.rawValue))") {
            await Task.yield()
        }
        port.entitlement = .trialActive(until: Self.at)
        #expect(model.offersTrial, "购买还没返回、权益已转：进行中照旧是试用")
        #expect(model.paywall.offer?.trial == Self.trial)
        port.resumeHeldCalls()
        await purchase.value
        #expect(model.step == .finale)
        #expect(model.offersTrial, "翻走的那一页照旧是试用")
        #expect(model.paywall.offer?.trial == Self.trial)
    }

    @Test("试用：没读到报价时恢复成已解锁，翻走的一页照旧是解锁（不按新权益猜成试用）；取消购买之后照旧随报价现算")
    func trialPageHoldsOnlyUntilThePaywallIsBackToBuyable() async {
        let restored = Self.harness(start: .trial, entitlement: .trialExpired(endedAt: Self.at))
        let restoredPort = restored.entitlements
        restoredPort.productsResult = .failure(FakePortError.scripted)
        await restored.model.paywall.load()
        #expect(restored.model.paywall.phase == .unavailable)
        #expect(!restored.model.offersTrial)
        restoredPort.onRestore = { restoredPort.entitlement = .unlocked }
        await restored.model.restore()
        #expect(restored.model.step == .finale)
        #expect(!restored.model.offersTrial)

        let cancelled = Self.harness(start: .trial, entitlement: nil)
        await cancelled.model.paywall.load()
        #expect(!cancelled.model.offersTrial, "未判定的报价没有试用项")
        cancelled.entitlements.purchaseResult = .success(.cancelled)
        await cancelled.model.unlock()
        #expect(cancelled.model.step == .trial)
        cancelled.entitlements.entitlement = .trialAvailable
        #expect(cancelled.model.offersTrial, "取消之后不再留着开始时的那一种")
    }

    // MARK: - 收尾

    @Test("模型：finish 只调用一次 completeOnboarding（连点两次：进行中再点、完成之后再点都忽略）")
    func finishOnlyOnce() async {
        let harness = Self.harness(start: .finale)
        let model = harness.model
        let port = harness.onboarding
        port.holdsCompletion = true
        let first = Task { await model.finish() }
        while port.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.isFinishing)
        #expect(model.isBusy)
        // 第二下也放进任务里：不防重入时它会挂在端口里，测试照样变红而不是卡死（放行时一起放）。
        let second = Task { await model.finish() }
        for _ in 0..<100 {
            await Task.yield()
        }
        #expect(port.calls == ["completeOnboarding"], "进行中再点不再调用")

        port.holdsCompletion = false
        port.releaseCompletion()
        await first.value
        await second.value
        await model.finish()
        #expect(port.calls == ["completeOnboarding"], "完成之后再点也不再调用")
        #expect(port.onboardingCompleted)
    }

    // MARK: - 价值说明

    @Test("价值说明：一张示例画（陡坡、晴、走路，坡度那一排圈陡坡），下面两排依次是坡度、天空（U-10: focus is taught at its first use）")
    func tourExample() {
        #expect(TourPage.allCases == [.slope, .weather])
        #expect(TourPage.exampleSlope == .recover)
        #expect(TourPage.exampleWeather == .clear)
        #expect(TourPage.examplePosture == .walking)
        #expect((0.0...1.0).contains(TourPage.examplePosition))
    }

    // MARK: - From the sample day (D-UI-25; docs/plans/2026-12-24-clear-first-minute.md, 3.1)

    /// The Beta build's first launch: the sample day, no WHOOP, no purchase.
    static func fromSample(start: OnboardingStep? = nil, whoopAvailable: Bool = false, purchasesAvailable: Bool = false) -> Harness {
        harness(start: start, whoopAvailable: whoopAvailable, purchasesAvailable: purchasesAvailable, startsOnSample: true)
    }

    /// Waits for the end of onboarding, which a page past the flow's end starts in a task of its own.
    static func completes(_ port: FakeOnboardingPort) async -> Bool {
        for _ in 0..<1_000 where !port.onboardingCompleted {
            await Task.yield()
        }
        return port.onboardingCompleted
    }

    @Test("From the sample: two pages; \"Use my data\" opens the Health page, whose Continue asks once and ends onboarding by itself")
    func useMyDataAsksOnceAndEnds() async {
        let harness = Self.fromSample()
        let model = harness.model
        #expect(model.steps == [.tour, .health])
        #expect(model.step == .tour && !model.canGoBack)
        await model.performPrimary()
        #expect(model.step == .health)
        #expect(harness.health.calls.isEmpty, "the page only says what is read: Apple's sheet comes with its button")
        #expect(model.primaryAction == .useMyData)
        #expect(!model.offersNotNow, "one button before Apple's sheet; the way out is one page back")

        await model.performPrimary()
        #expect(harness.health.calls.filter { $0 == "startUsingHealth" }.count == 1)
        #expect(!harness.health.calls.contains("requestHealthAccess"), "asking alone would leave the history unread")
        #expect(await Self.completes(harness.onboarding))
        #expect(harness.onboarding.calls == ["completeOnboarding"])
        #expect(harness.notifications.calls.isEmpty, "the first focus session offers notifications, nothing before it")
    }

    @Test("From the sample: back from the Health page is the sample again, with nothing asked and nothing stored")
    func backFromHealthIsTheSample() async {
        let harness = Self.fromSample()
        await harness.model.performPrimary()
        #expect(harness.model.canGoBack)
        harness.model.back()
        #expect(harness.model.step == .tour)
        #expect(harness.health.calls.isEmpty && harness.notifications.calls.isEmpty && harness.settings.calls.isEmpty)
        #expect(harness.onboarding.calls.isEmpty)
    }

    @Test("\"Look around first\" ends onboarding, asks for nothing, and leaves a record that keeps the next launch from asking")
    func lookAroundAsksForNothing() async {
        let harness = Self.fromSample()
        await harness.model.lookAround()
        #expect(harness.onboarding.calls == ["completeOnboarding"])
        #expect(harness.health.calls.isEmpty, "zero Health requests")
        #expect(harness.notifications.calls.isEmpty, "zero notification requests")
        let stored = harness.settings.preferences
        #expect(stored.healthChoice == .deferred)
        #expect(!HealthConsent.admitsHealth(choice: stored.healthChoice))
        #expect(stored.notificationChoice == .deferred)
        #expect(!NotificationConsent.requestsAtStartup(choice: stored.notificationChoice))

        await harness.model.lookAround()
        #expect(harness.onboarding.calls == ["completeOnboarding"], "a second tap does nothing")
    }

    @Test("\"Look around first\" stands on the sample's page only, and only in the flow that begins there")
    func lookAroundOnlyFromTheSample() async {
        let onHealth = Self.fromSample(start: .health)
        await onHealth.model.lookAround()
        let onTour = Self.harness()
        await onTour.model.lookAround()
        for harness in [onHealth, onTour] {
            #expect(harness.onboarding.calls.isEmpty && harness.settings.calls.isEmpty)
        }
    }

    @Test("From the sample: a second tap on Continue while Apple's sheet is up asks no second time and does not go on")
    func continueWaitsForTheSheet() async {
        let harness = Self.fromSample(start: .health)
        let model = harness.model
        harness.health.holdsStart = true
        let first = Task { await model.performPrimary() }
        while harness.health.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.isBusy)
        #expect(!model.canGoBack)
        await model.performPrimary()
        #expect(model.step == .health && harness.onboarding.calls.isEmpty)
        harness.health.releaseStart()
        await first.value
        #expect(await Self.completes(harness.onboarding))
        #expect(harness.health.calls.filter { $0 == "startUsingHealth" }.count == 1)
    }

    @Test("From the sample: the duplicate-steps page comes only where the reading finds WHOOP writing steps; its Continue ends onboarding")
    func duplicateStepsFromTheSample() async {
        let harness = Self.fromSample(start: .health, whoopAvailable: true)
        harness.health.onStart = { harness.health.hasWhoopStepWrites = true }
        #expect(harness.model.steps == [.tour, .health], "not known before Health was read")
        await harness.model.performPrimary()
        #expect(harness.model.step == .whoopWrites)
        #expect(harness.onboarding.calls.isEmpty)
        await harness.model.performPrimary()
        #expect(await Self.completes(harness.onboarding))
        #expect(harness.onboarding.calls == ["completeOnboarding"])
    }

    @Test("From the sample in a build with the purchase: the trial stands after Health; \"Not now\" there ends onboarding")
    func trialFromTheSample() async {
        let harness = Self.fromSample(start: .health, purchasesAvailable: true)
        await harness.model.performPrimary()
        #expect(harness.model.step == .trial)
        harness.model.notNow()
        #expect(await Self.completes(harness.onboarding))
        #expect(!harness.entitlements.calls.contains { $0.hasPrefix("purchase(") })
    }

    // MARK: - The first day (UI plan lane 3)

    /// A model on the last page whose waits advance the fake's reading by one step each (reading, then read).
    static func firstDay(
        history: NightHistorySummary?, reading: [BackfillProgress?]
    ) -> (model: OnboardingModel, port: FakeOnboardingPort, waits: Counter) {
        let port = FakeOnboardingPort()
        port.history = history
        port.readingProgress = reading.first ?? nil
        let waits = Counter()
        let steps = Array(reading.dropFirst())
        let settings = FakeSettingsPort()
        settings.profileSettings = ProfileSettings(lifeTableRegion: "US", nightSource: .appleWatch)
        let moment: Date = at
        let model = OnboardingModel(
            onboarding: port, whoop: FakeWhoopConnectionPort(state: .notConfigured), health: FakeHealthAccessPort(),
            notifications: FakeNotificationPermissionPort(), entitlements: FakeEntitlementPort(entitlement: .unlocked),
            settings: settings, whoopAvailable: false, purchasesAvailable: false, startsOnSample: false, start: .finale,
            now: { moment },
            sleep: { _ in
                await MainActor.run {
                    let index = waits.value
                    waits.value += 1
                    if index < steps.count { port.readingProgress = steps[index] }
                }
            }
        )
        return (model, port, waits)
    }

    @MainActor final class Counter {
        var value = 0
    }

    static func progress(_ phase: BackfillProgress.Phase) -> BackfillProgress {
        var progress = BackfillProgress(window: at.addingTimeInterval(-90 * 86_400)..<at, startedAt: at)
        progress.phase = phase
        return progress
    }

    static let nineteen = NightHistorySummary(
        nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true,
        latestNightEnd: at.addingTimeInterval(-3 * 3600), bandExpectedOnLatestDay: false
    )

    @Test("The last page starts the early reading and follows it until it is read, then stops")
    func followsTheReading() async {
        let day = Self.firstDay(history: Self.nineteen, reading: [Self.progress(.whoop), Self.progress(.health), Self.progress(.replay)])
        #expect(day.model.firstPicture == .checking)
        await day.model.followFirstPicture()
        #expect(day.port.earlyReads == 1)
        #expect(day.waits.value == 2, "two waits: night history, daytime history; read on the third look")
        #expect(day.model.firstPicture == .history(.init(scoredNights: 19, reading: .done, second: .nightsToGo(10), lastNight: .scored)))
    }

    /// Until 25 December 2026 nothing was followed here, and a person who allowed Health in the Health app came back to the old page.
    @Test("No history: the page is today's and goes on asking; with nights (Health allowed since) the reading starts again and is followed")
    func noHistory() async {
        var refused = Self.progress(.completed)
        refused.recoveries.scored = 0
        let day = Self.firstDay(history: .empty, reading: [refused, refused, refused, Self.progress(.whoop), Self.progress(.replay)])
        var pages: [FirstPictureOutlook] = []
        day.port.beforeHistory = {
            pages.append(day.model.firstPicture)
            if day.waits.value == 2 { day.port.history = Self.nineteen }
        }
        await day.model.followFirstPicture()
        #expect(pages.prefix(3) == [.checking, .noHistory, .noHistory])
        #expect(day.port.earlyReads == 2, "once on arriving, once when there was something to read")
        #expect(day.waits.value == 4)
        #expect(day.model.firstPicture.history?.reading == .done)
    }

    @Test("A form once shown is not taken back for checking")
    func keepsItsForm() async {
        let day = Self.firstDay(history: Self.nineteen, reading: [Self.progress(.replay)])
        await day.model.refreshFirstPicture()
        #expect(day.model.firstPicture.history != nil)
        day.port.history = nil
        await day.model.refreshFirstPicture()
        #expect(day.model.firstPicture.history != nil)
    }

    @Test("Away from the last page, following does nothing")
    func onlyOnTheLastPage() async {
        let h = Self.harness(start: .tour)
        await h.model.followFirstPicture()
        #expect(h.onboarding.earlyReads == 0)
        #expect(h.model.firstPicture == .checking)
    }
}
