import AppCore
import Foundation
import Ingestion
import Observation
import VitalsCore

/// 首启引导的模型（阶段 6 第 3.2 节八步、裁定 R-P6-20、R-P6-21；附录 C R-P6-34、R-P6-36）。步骤的走法是 AppCore 的纯函数
///（`OnboardingFlow`），这里管：当前一步、每一步的主按钮与「以后再说」、夜间数据一步选哪条路、试用、收尾。
///
/// - **价值说明**：one page since 23 October 2026 (three before; `TourPage` names its three rows), Continue goes to night data.
/// - **健康与档案**：one page since 23 October 2026 (`OnboardingFlow.page(of:)`): the request first, the "About you" section
///   under it. A DEBUG start at `.profile` opens that page (`step` is never `.profile`).
/// - **夜间数据**（R-P6-34）：两条路必选一条，没有「以后再说」。WHOOP 路：没连上时主动作是连接（页脚的「Connect WHOOP」或
///   「Sign in with WHOOP」，按连接方式两种画法），连上了是 Continue。Apple Watch 路（`chooseAppleWatch()`）：同一步里的说明 + Continue——Continue 写
///   `ProfileSettings.nightSource = .appleWatch`（经 `SettingsPort.updateProfileSettings`，只改这一项；组合根自己重算来源）。
///   WHOOP 路的 Continue 不写设置；只有之前在这一步选过 Apple Watch（回退、或中途被杀后重走）又改走 WHOOP 时，把那次选择清回 nil，
///   让连上的 WHOOP 生效（没选过 = 按是否连接推断，R-P7-I10）。初始的路：设置里存的是 Apple Watch 就从 Apple Watch 路开始，否则 WHOOP 路。
/// - **健康**：没请求过时主动作是申请（页脚的「Allow access」），请求过（或设备不支持）是 Continue。
/// - **试用**：只在权益没放行时出现（`showsTrial`；未判定按未放行——宁可多一步，不跳过试用）。用付费墙同一个模型（`PaywallModel`，
///   入口 `.onboarding`）：有试用项是「开始免费试用」，试用用过是「解锁」；权益放行（`phase == .done`）即进收尾。
/// - **以后再说**只在主动作是申请权限或购买时有（健康没请求过、通知、试用）；价值说明、夜间数据、档案、步数写入提示、收尾没有。
/// - **收尾**：`finish()` 只调一次 `completeOnboarding()`（进行中与之后再点都忽略）。
/// - **The first day** (UI plan lane 3, 21 November 2026): the last page's form follows `firstPicture` (`FirstPictureOutlook`):
///   on arriving, `followFirstPicture()` starts the early reading (`OnboardingPort.readHistoryEarly()`) and reads the probe and the
///   reading every `firstPictureRefreshInterval` seconds while the outlook is checking or the reading runs, then stops. A form once
///   shown is not taken back for "checking" by a later read that cannot answer.
/// - 中途被杀：下次从 `tour` 起（`start` 为 nil），各步按端口此刻的事实显示已完成的状态（已连接、已请求），主按钮变 Continue。
///
/// 端口调用进行中（连接、申请健康、申请通知、购买、收尾）时翻页与前进后退都不动。
///
/// Public build (`whoopAvailable == false`; public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md): the
/// night-data step has only the Apple Watch path (no WHOOP path to choose, never a connect action) and the duplicate-steps step
/// (`whoopWrites`) never appears, whatever the Health sources say.
///
/// Purchase-free build (`purchasesAvailable == false`: the Beta and Internal configurations, decision of 27 October 2026): the trial
/// step never appears, whatever the entitlement says (pending included), a DEBUG start on it opens the finale, and its purchase,
/// unlock and restore are no-ops.
///
/// From the sample day (`startsOnSample`: the builds that draw the scene Home; D-UI-25, 25 December 2026): `.tour` is the sample's page
/// with two ways on. "Use my data" is Continue to the Health page, whose one button asks and goes on by itself (`useMyData()`); back
/// from there is the sample again. "Look around first" ends onboarding at once and asks for nothing (`lookAround()`). Nothing here asks
/// for notifications: the first focus session offers them. The flow has no last page, so what stands at its end ends onboarding
/// (`advance()`).
@Observable @MainActor
public final class OnboardingModel {

    /// 本步的主动作。视图据它选按钮的字与位置：开始试用 / 解锁的按钮在正文里、紧跟试用条款之下（D-UI-10 第 12 条），其余都在页脚
    /// 每页同一个位置（Field Notebook 样稿 first-launch 的 `.foot`）。
    public enum PrimaryAction: Sendable, Equatable {
        /// 下一页 / 下一步（Continue）。
        case next
        /// 连接 WHOOP（夜间数据一步、WHOOP 路、还没连上）。
        case connect
        /// WHOOP 已连上，往下走（Continue）。
        case continueWithWhoop
        /// 选了 Apple Watch，记下来源再往下走（Continue）。
        case continueWithAppleWatch
        /// 申请健康读权限（Allow access）。
        case allowHealth
        /// Asks for Health, starts reading and goes on by itself (Continue on the sample flow's Health page).
        case useMyData
        /// 申请通知权限（Allow notifications）。
        case allowNotifications
        /// 开始免费试用（报价里有试用项）。
        case startTrial
        /// 解锁（试用用过）。
        case unlock
        /// 走完引导（Get started）。
        case finish
    }

    public private(set) var step: OnboardingStep
    /// 夜间数据一步选的路。
    public private(set) var nightPath: NightSource
    public private(set) var isFinishing = false
    /// WHOOP is part of this build (the composition root's `whoopAvailable`). False = the public build: Apple Watch only.
    public let whoopAvailable: Bool
    /// The App Store purchase is part of this build (the composition root's `purchasesAvailable`). False = no trial step.
    public let purchasesAvailable: Bool
    /// Onboarding begins on the sample day instead of the tour (see the type comment): the builds that draw the scene Home.
    public let startsOnSample: Bool
    public private(set) var isRequestingNotifications = false
    /// 购买或恢复开始那一刻试用一页给的是哪一种（`offersTrial`），付费墙回到可买、读商品或读不到的样子（取消、失败、恢复没找到）才放开。
    /// 读到的报价付费墙自己留住（`PaywallModel.offer`）；这里管没读到报价、按权益猜的那一种——试用用过时恢复成已解锁，猜的会翻成试用。
    private var heldOffersTrial: Bool?

    /// 夜间数据一步的 WHOOP 连接（凭据字段与连接按钮）的模型。
    public let connection: WhoopConnectionModel
    /// 健康一步的授权（读取理由、请求状态与「Allow access」）的模型。
    public let healthAccess: HealthAccessModel
    /// 试用一步的付费墙模型（入口 `.onboarding`）。
    public let paywall: PaywallModel

    @ObservationIgnored private let onboarding: any OnboardingPort
    @ObservationIgnored private let health: any HealthAccessPort
    @ObservationIgnored private let notifications: any NotificationPermissionPort
    @ObservationIgnored private let entitlements: any EntitlementPort
    @ObservationIgnored private let settings: any SettingsPort
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let sleep: @Sendable (TimeInterval) async -> Void

    /// What the first day holds (the last page's form); `.checking` until the probe answers.
    public private(set) var firstPicture: FirstPictureOutlook = .checking

    /// How often the last page asks again while it is checking or reading (seconds): often enough that the rule moves, rarely
    /// enough that the probe (cached by the composition root) and the progress row cost nothing.
    public static let firstPictureRefreshInterval: TimeInterval = 2

    /// `start`：DEBUG `-DVStep` 给的起始一步；nil = 从头（`OnboardingFlow.first`）。`.profile` starts on the page that holds it (health);
    /// `.trial` in the purchase-free build starts on the finale. `whoopAvailable`, `purchasesAvailable`, `startsOnSample`: the build
    /// variant (see the type comment). `now`: the clock the first day's outlook is read at; `sleep`: the wait between its reads (both
    /// injectable for tests).
    public init(
        onboarding: any OnboardingPort,
        whoop: any WhoopConnectionPort,
        health: any HealthAccessPort,
        notifications: any NotificationPermissionPort,
        entitlements: any EntitlementPort,
        settings: any SettingsPort,
        whoopAvailable: Bool,
        purchasesAvailable: Bool,
        startsOnSample: Bool,
        start: OnboardingStep?,
        now: @escaping @Sendable () -> Date = { Date() },
        sleep: @escaping @Sendable (TimeInterval) async -> Void = { seconds in try? await Task.sleep(for: .seconds(seconds)) }
    ) {
        self.onboarding = onboarding
        self.health = health
        self.notifications = notifications
        self.entitlements = entitlements
        self.settings = settings
        clock = now
        self.sleep = sleep
        let page: OnboardingStep = OnboardingFlow.page(of: start ?? OnboardingFlow.first)
        step = page == .trial && !purchasesAvailable ? .finale : page
        self.whoopAvailable = whoopAvailable
        self.purchasesAvailable = purchasesAvailable
        self.startsOnSample = startsOnSample
        nightPath = !whoopAvailable || settings.profileSettings.nightSource == .appleWatch ? .appleWatch : .whoop
        connection = WhoopConnectionModel(port: whoop)
        healthAccess = HealthAccessModel(port: health)
        paywall = PaywallModel(port: entitlements, entryPoint: .onboarding)
    }

    // MARK: - 步骤

    /// 试用一步出不出现：权益没放行（未判定按未放行）。Never in the purchase-free build.
    public var showsTrial: Bool {
        purchasesAvailable && !(entitlements.entitlement?.admitsPipelines ?? false)
    }

    /// 实际会走的步骤（页码与「上一步」用）。当前所在的一步总在里面（例如试用刚开始、权益已放行，还停在试用一步的那一刻）。
    public var steps: [OnboardingStep] {
        OnboardingFlow.steps(
            hasWhoopStepWrites: hasWhoopStepWrites || step == .whoopWrites,
            showsTrial: showsTrial || step == .trial,
            startsOnSample: startsOnSample
        )
    }

    /// 当前页的页码（从 1 起，不带总数，A8；`OnboardingPageNumber`）：价值说明是 1，夜间数据是 2，健康与档案是 3，之后按 `steps` 往后数。
    /// 页眉写「page N」、刻痕画 N 道。翻页的方向不按它比（试用放行后收尾的页码与试用一页相同），视图按页在完整流程里的序号比。
    public var pageNumber: Int {
        OnboardingPageNumber.number(step: step, steps: steps)
    }

    /// 端口调用进行中：前进、后退、翻页、换路都不动。试用一步只算购买与恢复（含成交后等权益转换），不算读商品——读商品慢的时候
    /// 「以后再说」照样能走。
    public var isBusy: Bool {
        isFinishing || isRequestingNotifications || connection.isWorking || healthAccess.isRequesting || isPurchasing
    }

    /// 付费墙正在购买或恢复（`PaywallModel.Phase.working`）。
    private var isPurchasing: Bool {
        if case .working = paywall.phase {
            return true
        }
        return false
    }

    public var primaryAction: PrimaryAction {
        switch step {
        case .tour, .profile, .whoopWrites:
            return .next
        case .whoop:
            switch nightPath {
            case .appleWatch: return .continueWithAppleWatch
            case .whoop: return connection.isConnected ? .continueWithWhoop : .connect
            }
        case .health where startsOnSample:
            return .useMyData
        case .health:
            return healthAccess.requested == false ? .allowHealth : .next
        case .notifications:
            return .allowNotifications
        case .trial:
            return offersTrial ? .startTrial : .unlock
        case .finale:
            return .finish
        }
    }

    /// 试用一页给的是免费试用（true）还是解锁（false）：读到报价以报价为准，没读到按权益猜（试用用过才是解锁）。不看当前一步——
    /// 「以后再说」或返回翻走试用一页时，离开的那一页的页名、标题与导语不跟着换。购买或恢复开始之后按开始那一刻的（`heldOffersTrial`）：
    /// 试用成交、权益一变，翻到收尾之前的那一下不画成「Unlock Longroad」。
    public var offersTrial: Bool {
        if let heldOffersTrial {
            return heldOffersTrial
        }
        if let offer = paywall.offer {
            return offer.trial != nil
        }
        return LockPresentation.reason(for: entitlements.entitlement)?.offersTrial != false
    }

    /// 有没有「以后再说」：主动作是申请权限或购买时才有（之后都能在设置里补做）。
    public var offersNotNow: Bool {
        switch primaryAction {
        case .allowHealth, .allowNotifications, .startTrial, .unlock:
            true
        case .next, .connect, .continueWithWhoop, .continueWithAppleWatch, .useMyData, .finish:
            false
        }
    }

    /// 有没有「上一步」：不在序列的第一步；进行中没有。
    public var canGoBack: Bool {
        guard !isBusy else { return false }
        return previousStep != nil
    }

    // MARK: - 前进与后退

    /// 下一步（Continue 与「以后再说」共用）。最后一屏是空操作；进行中忽略。
    /// The sample's flow has no last page with a button of its own: past its end, whichever page stands there, onboarding ends.
    public func advance() {
        guard !isBusy else { return }
        if let next = nextStep {
            step = next
        } else if startsOnSample {
            Task { await finish() }
        }
    }

    /// 上一步。第一步是空操作。
    public func back() {
        guard canGoBack, let previous = previousStep else { return }
        step = previous
    }

    /// 本步的主按钮（页脚的那一个；试用一步正文里的购买按钮也可以经这里）。
    public func performPrimary() async {
        switch primaryAction {
        case .next:
            advance()
        case .connect:
            await connection.submit()
        case .continueWithWhoop:
            continueWithWhoop()
        case .continueWithAppleWatch:
            continueWithAppleWatch()
        case .allowHealth:
            await healthAccess.request()
        case .useMyData:
            await useMyData()
        case .allowNotifications:
            await allowNotifications()
        case .startTrial:
            await startTrial()
        case .unlock:
            await unlock()
        case .finish:
            await finish()
        }
    }

    /// 「以后再说」：通知一步记下「稍后」（不申请）；健康、试用直接往下走。没有这个按钮的一步是空操作。
    public func notNow() {
        guard offersNotNow, !isBusy else { return }
        if step == .notifications {
            deferNotifications()
        } else {
            advance()
        }
    }

    // MARK: - From the sample day (D-UI-25)

    /// "Continue" on the Health page behind "Use my data": Apple's sheet comes up, the history begins to be read, and the page goes on by
    /// itself, whatever was answered there (iOS does not tell an app; Home says what it found).
    public func useMyData() async {
        guard startsOnSample, step == .health, !isBusy else { return }
        await healthAccess.startUsing()
        advance()
    }

    /// "Look around first": nothing is asked for, now or at a later launch (`HealthConsent`), and onboarding is over; Home goes on with the
    /// same sample.
    public func lookAround() async {
        guard startsOnSample, step == .tour, !isBusy else { return }
        settings.updatePreferences {
            $0.healthChoice = .deferred
            $0.notificationChoice = HealthConsent.notificationChoice(keeping: $0.notificationChoice)
        }
        await complete()
    }

    // MARK: - 夜间数据（R-P6-34）

    /// 「Use Apple Watch at night instead」：同一步里换成 Apple Watch 的说明（还不写设置，Continue 才写）。
    public func chooseAppleWatch() {
        guard step == .whoop, !isBusy else { return }
        nightPath = .appleWatch
    }

    /// 从 Apple Watch 的说明回到连接 WHOOP。The public build has no WHOOP path: a no-op there.
    public func chooseWhoop() {
        guard whoopAvailable, step == .whoop, !isBusy else { return }
        nightPath = .whoop
    }

    /// WHOOP 路的 Continue（已连上）：不写设置；之前在这一步选过 Apple Watch 的，把那次选择清回 nil，让连上的 WHOOP 生效。
    public func continueWithWhoop() {
        guard whoopAvailable, step == .whoop, nightPath == .whoop, connection.isConnected, !isBusy else { return }
        if settings.profileSettings.nightSource == .appleWatch {
            writeNightSource(nil)
        }
        advance()
    }

    /// Apple Watch 路的 Continue：写 `nightSource = .appleWatch`（显式选择：之后连上 WHOOP 不自动换，R-P7-I10），再往下走。
    public func continueWithAppleWatch() {
        guard step == .whoop, nightPath == .appleWatch, !isBusy else { return }
        writeNightSource(.appleWatch)
        advance()
    }

    // MARK: - 通知

    /// 「Allow notifications」：记下「允许」并申请系统权限（一次），再往下走。
    public func allowNotifications() async {
        guard step == .notifications, !isBusy else { return }
        isRequestingNotifications = true
        await notifications.requestNotificationAuthorization()
        isRequestingNotifications = false
        advance()
    }

    /// 通知一步的「以后再说」：只记下选择、不申请（设置页可手动开启），再往下走。
    public func deferNotifications() {
        guard step == .notifications, !isBusy else { return }
        notifications.deferNotificationAuthorization()
        advance()
    }

    // MARK: - 试用

    public func startTrial() async {
        guard purchasesAvailable, step == .trial else { return }
        heldOffersTrial = offersTrial
        await paywall.startTrial()
        trialPhaseChanged()
    }

    public func unlock() async {
        guard purchasesAvailable, step == .trial else { return }
        heldOffersTrial = offersTrial
        await paywall.unlock()
        trialPhaseChanged()
    }

    /// 试用一步的「恢复购买」（恢复到了即放行，同样进收尾）。
    public func restore() async {
        guard purchasesAvailable, step == .trial else { return }
        heldOffersTrial = offersTrial
        await paywall.restore()
        trialPhaseChanged()
    }

    /// 付费墙的阶段变了（视图在 `paywall.phase` 变化时调；转换回调可能晚于购买返回）：回到可买、读商品或读不到的样子就放开
    /// `heldOffersTrial`（进行中、等批准与放行之后留着）；权益放行就进收尾。
    public func trialPhaseChanged() {
        switch paywall.phase {
        case .loading, .ready, .unavailable:
            heldOffersTrial = nil
        case .working, .awaitingApproval, .done:
            break
        }
        guard step == .trial, paywall.phase == .done else { return }
        advance()
    }

    // MARK: - 收尾

    /// 「Get started」：只调一次 `completeOnboarding()`；进行中与之后再点都忽略。Only where the flow ends (`.finale`; from the sample, its last
    /// page).
    public func finish() async {
        guard nextStep == nil else { return }
        await complete()
    }

    private func complete() async {
        guard !isFinishing else { return }
        isFinishing = true
        await onboarding.completeOnboarding()
    }

    // MARK: - The first day (UI plan lane 3)

    /// Reads the probe and the reading once and updates `firstPicture`. A read that cannot answer leaves a form already shown.
    public func refreshFirstPicture() async {
        let summary: NightHistorySummary? = await onboarding.nightHistory()
        let progress: BackfillProgress? = await onboarding.historyReadingProgress()
        let outlook: FirstPictureOutlook = FirstPictureOutlook.make(summary: summary, progress: progress, now: clock())
        if outlook == .checking, firstPicture != .checking { return }
        if outlook != firstPicture { firstPicture = outlook }
    }

    /// While the last page is on screen (the view's task; cancelled when it goes): starts the early reading, then reads the
    /// outlook until there is nothing more to wait for (`FirstPictureOutlook.isSettled`). Where it had found no history and there is one
    /// now (Health allowed since, in the Health app), the reading starts again. Elsewhere a no-op.
    public func followFirstPicture() async {
        guard step == .finale else { return }
        onboarding.readHistoryEarly()
        while !Task.isCancelled {
            let before: FirstPictureOutlook = firstPicture
            await refreshFirstPicture()
            if before == .noHistory, firstPicture.history != nil {
                onboarding.readHistoryEarly()
            }
            guard !firstPicture.isSettled else { return }
            await sleep(Self.firstPictureRefreshInterval)
        }
    }

    // MARK: - 私有

    /// The duplicate-steps step applies: Health reports WHOOP writing steps, in a build with WHOOP (the public build never names WHOOP).
    private var hasWhoopStepWrites: Bool {
        whoopAvailable && health.hasWhoopStepWrites
    }

    private var nextStep: OnboardingStep? {
        OnboardingFlow.next(
            after: step, hasWhoopStepWrites: hasWhoopStepWrites, showsTrial: showsTrial, startsOnSample: startsOnSample
        )
    }

    private var previousStep: OnboardingStep? {
        let sequence = steps
        guard let index = sequence.firstIndex(of: step), index > 0 else { return nil }
        return sequence[index - 1]
    }

    /// 只改 `nightSource` 一项写回；没变不写。
    private func writeNightSource(_ source: NightSource?) {
        let current = settings.profileSettings
        var updated = current
        updated.nightSource = source
        guard updated != current else { return }
        settings.updateProfileSettings(updated)
    }
}
