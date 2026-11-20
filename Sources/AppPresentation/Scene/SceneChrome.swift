import AppCore
import Foundation
import Ingestion
import VitalsCore

/// 场景屏叠层行的优先级（阶段 6 第 3.3 节的表，裁定 R-P6-22）。纯函数：叠层互相遮挡是静默失败，只有表驱动测试看得见
///（`SceneChromeTests` 覆盖每一档与每一对冲突）。
///
/// | 优先级 | 状态 | 屏上 |
/// |---|---|---|
/// | 0 | 权益未判定 | 不显示任何提示；画面按访问缓存预判（缓存锁定或没有缓存 → 线稿，否则最近的快照） |
/// | 1 | 锁定 | 线稿 + 锁定卡，**独占** |
/// | 3 | 临时提示 | 一句（3 秒） |
/// | 4 | 需要本人处理 | 需要重连 WHOOP > 连接 WHOOP > 去健康 app 填生日性别（WHOOP 两项只在夜间来源是 WHOOP 时） |
/// | 4½ | 试用最后 24 小时（a trial that will not renew） | 一句，点按开付费墙 |
/// | 5 | 首跑 | 回填中 / 等明早第一张 |
/// | 6 | 字幕行 | 一句 |
/// | 7 | 空 | — |
///
/// 原第 2 档「待开始读书（再点一下取消）」随单击场景开读书一起删了（A1、D-UI-10 第 2 条：按「Start focus」即开始，不留引信；例外 E1）；
/// 其余各档的编号不改（与阶段 6 第 3.3 节的表对得上）。
public enum SceneChrome {

    /// 试用将尽的窗口：试用结束前不到这么久（秒）出「试用将尽」一句。
    // 裁定值（第 13 节 Q5 推荐缺省 (b)：最后一天在叠层行一句、不推送）：24 小时 = 86 400 秒，按绝对时长。Q5 若取 (a)，删这一档与它的测试。
    // （2026-09-24）Since the three tiers (20 November 2026) only for a trial that will not renew: a renewing trial does not end, it
    // turns into the paid yearly plan.
    public static let trialEndingSoonWindow: TimeInterval = 86_400

    public static func resolve(_ inputs: SceneChromeInputs) -> SceneChromeState {
        guard let entitlement = inputs.entitlement else {
            // 未判定（R-P6-23）：缓存说放行才画最近的快照；缓存锁定或没有缓存画线稿。不在判定之前闪一下锁定叠层。
            return .pendingEntitlement(drawsLastScene: admitsLastData(entitlement: nil, cachedEntitlement: inputs.cachedEntitlement))
        }
        if let reason = LockPresentation.reason(for: entitlement) {
            return .locked(reason)
        }
        if let notice = inputs.notice {
            return .notice(notice)
        }
        if let prompt = setupPrompt(inputs) {
            return .setup(prompt)
        }
        if trialEndsSoon(entitlement, now: inputs.now) {
            return .trialEndingSoon
        }
        if let firstRun = firstRun(inputs) {
            return .firstRun(firstRun)
        }
        if !inputs.subtitle.isEmpty {
            return .subtitle(inputs.subtitle)
        }
        return .empty
    }

    /// 画面与读数能不能出最近的数据（R-P5-B6「绝不显示上次的场景」、R-P6-23）：与 `resolve(_:).drawsLastScene` 同一判据，只看权益与访问缓存——
    /// 已判定时不锁定才行；未判定时看缓存（缓存说放行才行，锁定或没有缓存不行）。首页读数（`HomeReadoutsModel`）与画面共用这一条，
    /// 锁定时连数也不出（扩展 R-P5-B6 到读数）。`cachedEntitlement` 只在 `entitlement` 为 nil 时看。
    public static func admitsLastData(entitlement: EntitlementState?, cachedEntitlement: EntitlementState?) -> Bool {
        if let entitlement { return LockPresentation.reason(for: entitlement) == nil }
        return cachedEntitlement.map { LockPresentation.reason(for: $0) == nil } ?? false
    }

    /// 第 4 档：需要重连 > 连接 > 档案。WHOOP 两项只在生效的夜间来源是 WHOOP 时（附录 C 裁定 R-P6-36）。
    static func setupPrompt(_ inputs: SceneChromeInputs) -> SetupPrompt? {
        if inputs.nightSource == .whoop {
            switch inputs.whoopState {
            case .needsReauthorization: return .reconnectWhoop
            case .notConfigured, .credentialsSaved: return .connectWhoop
            case .connected: break
            }
        }
        return inputs.needsProfile ? .completeProfileInHealth : nil
    }

    /// 第 4½ 档：the yearly plan's free trial, set not to renew (auto-renew turned off), 离结束不到 24 小时（已过结束时刻、权益还没
    /// 转换的那一瞬也算）。A renewing trial, or one whose renewal is not known, has no such line.
    static func trialEndsSoon(_ entitlement: EntitlementState, now: Date) -> Bool {
        guard case .subscribed(let subscription) = entitlement, subscription.isTrial, subscription.willRenew == false else {
            return false
        }
        return subscription.accessEndsAt.timeIntervalSince(now) < trialEndingSoonWindow
    }


    /// 第 5 档（R-P6-24）：有**已结算**的快照不出首跑（例外 E3：T36 起没有结算也写快照，只看「有没有快照」首跑就到不了了）。
    /// 回填三个进行中阶段 → 回填中（下面那条细线随回填填满，A11）；回填完成、不需要或还没判定，且夜间来源就绪（Apple Watch，或 WHOOP 已连）
    /// → 等明早第一张。WHOOP 来源没连时第 4 档已经在提示连接。
    static func firstRun(_ inputs: SceneChromeInputs) -> FirstRunStatus? {
        guard !inputs.hasSettledSnapshot else { return nil }
        switch inputs.backfillPhase {
        case .whoop?, .health?, .replay?:
            return .fetchingHistory
        case .completed?, .notNeeded?, nil:
            let sourceReady = inputs.nightSource == .appleWatch || inputs.whoopState == .connected
            return sourceReady ? .waitingForFirstScore : nil
        }
    }
}
