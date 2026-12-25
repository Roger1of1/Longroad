import Foundation

/// 首次启动的走法（规格 10.7；阶段 6 第 3.2 节、裁定 R-P6-20）。纯函数：给当前一步与已知事实，出下一步。
///
/// - 顺序固定：价值说明 → 夜间数据（WHOOP 或 Apple Watch）→ HealthKit 与档案（one page since 23 October 2026）→ WHOOP 步数写入提示
///   → 通知 → 试用 → 最后一屏。
/// - 价值说明在最前；试用在连接之后、收尾之前（R-P6-20：连不上 WHOOP 的人不该先烧掉试用期）。
/// - 「WHOOP 步数写入」一步只在 HealthKit 里检测到 WHOOP 来源的步数时出现（规格 10.7「检测到 `com.whoop.iphone` 来源的
///   `stepCount` 时在此提示」）；没检测到（或还读不到）就跳过，设置页另有同一提示。
/// - 试用一步只在权益还没放行时出现（`showsTrial`；调用方把「未判定」当未放行——宁可多一步，不跳过试用）。
/// - 夜间数据一步没有「以后再说」（两条路必选一条，R-P6-34）；健康、通知、试用可以先跳过，之后在设置页补做。
///
/// Cut from ten pages to five to seven on 23 October 2026 (Roger: "too much text and a flat hierarchy"; onboarding to 5–6 pages):
/// the tour is one page (it was three), and the profile ("About you") is a section of the Health page, because the sex and birth
/// year it shows are read from Health right after that page's request. `.profile` keeps its raw value and has no page of its own
/// (`page(of:)`): DEBUG `-DVStep profile` opens the Health page, whose "About you" section carries `onboarding.step.profile`.
/// The usual public flow (Apple Watch, no WHOOP step writes, not yet entitled) is six pages: the picture, night data, Apple
/// Health and you, notifications, the trial, the first weeks. The purchase-free builds never show the trial (`showsTrial` is false
/// there, `OnboardingModel.purchasesAvailable`), so the Beta flow is five pages.
///
/// `startsOnSample` (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.1): the builds that draw the scene Home
/// begin on the sample day instead of the tour. `.tour` is then the sample's page; "Use my data" goes on to `.health`, a page with one
/// button, and the flow ends there: Home shows the sample with the state of the person's own day. Night data, notifications and the
/// first weeks are no pages of this flow (WHOOP is connected in Settings, the first focus session offers notifications). The
/// duplicate steps and the trial keep their page after `.health` where they apply. "Look around first" leaves from the first page
/// (`OnboardingModel.lookAround()`).
public enum OnboardingFlow {

    public static let first: OnboardingStep = .tour

    /// 下一步；最后一屏之后为 nil（引导结束）。`.profile` (no page of its own) continues like `.health`, whose page holds it.
    public static func next(
        after step: OnboardingStep, hasWhoopStepWrites: Bool, showsTrial: Bool, startsOnSample: Bool = false
    ) -> OnboardingStep? {
        if startsOnSample {
            return nextFromSample(after: step, hasWhoopStepWrites: hasWhoopStepWrites, showsTrial: showsTrial)
        }
        switch step {
        case .tour: return .whoop
        case .whoop: return .health
        case .health, .profile: return hasWhoopStepWrites ? .whoopWrites : .notifications
        case .whoopWrites: return .notifications
        case .notifications: return showsTrial ? .trial : .finale
        case .trial: return .finale
        case .finale: return nil
        }
    }

    /// The sample's flow. A step that is no part of it (a DEBUG `-DVStep` start) goes on as its neighbour there does.
    private static func nextFromSample(after step: OnboardingStep, hasWhoopStepWrites: Bool, showsTrial: Bool) -> OnboardingStep? {
        let trialOrEnd: OnboardingStep? = showsTrial ? .trial : nil
        switch step {
        case .tour, .whoop: return .health
        case .health, .profile: return hasWhoopStepWrites ? .whoopWrites : trialOrEnd
        case .whoopWrites, .notifications: return trialOrEnd
        case .trial, .finale: return nil
        }
    }

    /// The step whose page shows `step`: `.profile` is a section of the `.health` page; every other step is its own page.
    public static func page(of step: OnboardingStep) -> OnboardingStep {
        step == .profile ? .health : step
    }

    /// 实际会走的步骤序列（引导顶部的页码与「上一步」用），one page each; `.profile` is never in it.
    public static func steps(hasWhoopStepWrites: Bool, showsTrial: Bool, startsOnSample: Bool = false) -> [OnboardingStep] {
        var steps: [OnboardingStep] = [first]
        while let last = steps.last,
              let next = next(after: last, hasWhoopStepWrites: hasWhoopStepWrites, showsTrial: showsTrial, startsOnSample: startsOnSample) {
            steps.append(next)
        }
        return steps
    }
}
