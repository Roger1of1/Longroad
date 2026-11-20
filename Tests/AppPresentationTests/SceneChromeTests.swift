import AppCore
import AppPresentation
import Foundation
import Ingestion
import Testing
import VitalsCore

/// 场景屏叠层的优先级（阶段 6 第 3.3 节的表，裁定 R-P6-22 / R-P6-23 / R-P6-24 / R-P6-36）：叠层互相遮挡是静默失败，这里逐档、逐对查。
@Suite("场景屏叠层 SceneChrome")
struct SceneChromeTests {

    private static let now = Date(timeIntervalSince1970: 1_790_000_000)

    /// 基准：已解锁、WHOOP 已连、夜间来源 WHOOP、档案齐、有已结算的快照、字幕空、没有提示——叠层空。
    private static func inputs(
        entitlement: EntitlementState? = .unlocked,
        cached: EntitlementState? = nil,
        notice: SceneNotice? = nil,
        whoop: WhoopConnectionState = .connected,
        nightSource: NightSource = .whoop,
        needsProfile: Bool = false,
        backfill: BackfillProgress.Phase? = nil,
        hasSettledSnapshot: Bool = true,
        subtitle: String = ""
    ) -> SceneChromeInputs {
        SceneChromeInputs(
            entitlement: entitlement, cachedEntitlement: cached, now: now, notice: notice,
            whoopState: whoop, nightSource: nightSource, needsProfile: needsProfile, backfillPhase: backfill,
            hasSettledSnapshot: hasSettledSnapshot, subtitle: subtitle
        )
    }

    /// 锁定之下的五档（第 3–6 档；原第 2 档「待开始读书」随单击场景开读书一起删了，例外 E1）各自的「打开」方式与打开后该出的状态，
    /// 按优先级从高到低。
    private enum Layer: CaseIterable {
        case notice, setup, trialEndingSoon, firstRun, subtitle

        func apply(to inputs: inout SceneChromeInputs) {
            switch self {
            case .notice: inputs.notice = .endFailed
            case .setup: inputs.whoopState = .needsReauthorization
            case .trialEndingSoon: inputs.entitlement = .trialUntil(SceneChromeTests.now.addingTimeInterval(3_600), willRenew: false)
            case .firstRun:
                inputs.hasSettledSnapshot = false
                inputs.backfillPhase = .replay
            case .subtitle: inputs.subtitle = "Walk 25 min today"
            }
        }

        var expected: SceneChromeState {
            switch self {
            case .notice: .notice(.endFailed)
            case .setup: .setup(.reconnectWhoop)
            case .trialEndingSoon: .trialEndingSoon
            case .firstRun: .firstRun(.fetchingHistory)
            case .subtitle: .subtitle("Walk 25 min today")
            }
        }
    }

    private static let lockedStates: [(EntitlementState, LockReason)] = [
        (.neverSubscribed, .neverSubscribed),
        (.expired(endedAt: now.addingTimeInterval(-60), wasTrial: true), .trialEnded),
        (.expired(endedAt: now.addingTimeInterval(-60), wasTrial: false), .subscriptionEnded),
        (.revoked(at: now.addingTimeInterval(-60)), .refunded),
    ]

    @Test("基准是空；每一档单独打开就出那一档")
    func eachLayerAlone() {
        #expect(SceneChrome.resolve(Self.inputs()) == .empty)
        for layer in Layer.allCases {
            var inputs = Self.inputs()
            layer.apply(to: &inputs)
            #expect(SceneChrome.resolve(inputs) == layer.expected, "\(layer)")
        }
    }

    @Test("未判定 → pendingEntitlement（即使 WHOOP 未连、各档都开着）；缓存锁定或无缓存 → drawsLastScene false，缓存放行 → true")
    func pendingEntitlement() {
        var everything = Self.inputs(entitlement: nil, whoop: .notConfigured, needsProfile: true)
        for layer in Layer.allCases where layer != .trialEndingSoon {
            layer.apply(to: &everything)
        }
        #expect(SceneChrome.resolve(everything) == .pendingEntitlement(drawsLastScene: false), "没有缓存按锁定预判")

        for (state, _) in Self.lockedStates {
            everything.cachedEntitlement = state
            #expect(SceneChrome.resolve(everything) == .pendingEntitlement(drawsLastScene: false), "\(state)")
        }
        for state in [EntitlementState.unlocked, .trialUntil(Self.now.addingTimeInterval(86_400 * 3))] {
            everything.cachedEntitlement = state
            #expect(SceneChrome.resolve(everything) == .pendingEntitlement(drawsLastScene: true), "\(state)")
        }
        #expect(SceneChromeState.pendingEntitlement(drawsLastScene: true).drawsLastScene)
        #expect(!SceneChromeState.pendingEntitlement(drawsLastScene: false).drawsLastScene)
        #expect(!SceneChromeState.pendingEntitlement(drawsLastScene: true).admitsInteraction)
    }

    @Test("锁定压过一切（提示、设置、首跑、字幕都在时仍是 locked）；三种原因；不画上次的场景")
    func lockedIsExclusive() {
        for (state, reason) in Self.lockedStates {
            var everything = Self.inputs(entitlement: state, whoop: .notConfigured, needsProfile: true)
            for layer in Layer.allCases where layer != .trialEndingSoon {
                layer.apply(to: &everything)
            }
            // 缓存说放行也不管用：已判定就按判定。
            everything.cachedEntitlement = .unlocked
            #expect(SceneChrome.resolve(everything) == .locked(reason), "\(state)")
            #expect(SceneChrome.resolve(Self.inputs(entitlement: state)) == .locked(reason))
        }
        #expect(SceneChromeState.locked(.trialEnded).isLocked)
        #expect(!SceneChromeState.locked(.trialEnded).drawsLastScene)
        #expect(!SceneChromeState.locked(.refunded).admitsInteraction)
        // 放行的两种不锁。
        #expect(!SceneChrome.resolve(Self.inputs(entitlement: .unlocked)).isLocked)
        #expect(!SceneChrome.resolve(Self.inputs(entitlement: .trialUntil(Self.now.addingTimeInterval(86_400.0 * 5)))).isLocked)
    }

    @Test("提示 > 设置 > 试用将尽 > 首跑 > 字幕 > 空，逐对表驱动")
    func pairwisePriority() {
        let layers = Layer.allCases
        for (i, higher) in layers.enumerated() {
            for lower in layers[(i + 1)...] {
                var inputs = Self.inputs()
                lower.apply(to: &inputs)
                higher.apply(to: &inputs)
                #expect(SceneChrome.resolve(inputs) == higher.expected, "\(higher) 应压过 \(lower)")
                // 打开顺序反过来结果一样（判定只看事实，不看先后）。
                var reversed = Self.inputs()
                higher.apply(to: &reversed)
                lower.apply(to: &reversed)
                #expect(SceneChrome.resolve(reversed) == higher.expected, "\(higher) 应压过 \(lower)（反序）")
            }
        }
        // 全开：最高的那一档。
        var everything = Self.inputs()
        for layer in layers { layer.apply(to: &everything) }
        #expect(SceneChrome.resolve(everything) == .notice(.endFailed))
    }

    @Test("试用将尽 (a trial set not to renew)：剩 23 h 59 min → trialEndingSoon；剩 24 h → 不出；unlocked → 不出；已过结束时刻还没转换 → 仍算将尽")
    func trialEndingSoonBoundary() {
        let almost = Self.inputs(entitlement: .trialUntil(Self.now.addingTimeInterval(23.0 * 3_600 + 59.0 * 60), willRenew: false))
        #expect(SceneChrome.resolve(almost) == .trialEndingSoon)
        let full = Self.inputs(entitlement: .trialUntil(Self.now.addingTimeInterval(24.0 * 3_600), willRenew: false))
        #expect(SceneChrome.resolve(full) == .empty)
        #expect(SceneChrome.resolve(Self.inputs(entitlement: .unlocked)) == .empty)
        let overdue = Self.inputs(entitlement: .trialUntil(Self.now.addingTimeInterval(-1), willRenew: false))
        #expect(SceneChrome.resolve(overdue) == .trialEndingSoon)
        #expect(SceneChrome.trialEndingSoonWindow == 24.0 * 3_600)
    }

    @Test("A trial that renews into the yearly plan (or whose renewal is unknown), and a paid plan near its end: no trial-ending line")
    func renewingTrialHasNoEndingLine() {
        let soon: Date = Self.now.addingTimeInterval(3_600)
        for renews in [true, nil] as [Bool?] {
            #expect(SceneChrome.resolve(Self.inputs(entitlement: .trialUntil(soon, willRenew: renews))) == .empty, "\(String(describing: renews))")
        }
        let paid = EntitlementSubscription(
            product: .monthly, periodStart: Self.now.addingTimeInterval(-30 * 86_400), expiresAt: soon, isTrial: false, willRenew: false
        )
        #expect(SceneChrome.resolve(Self.inputs(entitlement: .subscribed(paid))) == .empty)
    }


    @Test("需要重连 > 连接 > 去健康 app 填档案（夜间来源 WHOOP）")
    func setupOrderForWhoop() {
        #expect(SceneChrome.resolve(Self.inputs(whoop: .needsReauthorization, needsProfile: true)) == .setup(.reconnectWhoop))
        #expect(SceneChrome.resolve(Self.inputs(whoop: .notConfigured, needsProfile: true)) == .setup(.connectWhoop))
        #expect(SceneChrome.resolve(Self.inputs(whoop: .credentialsSaved, needsProfile: true)) == .setup(.connectWhoop))
        #expect(SceneChrome.resolve(Self.inputs(whoop: .connected, needsProfile: true)) == .setup(.completeProfileInHealth))
        #expect(SceneChrome.resolve(Self.inputs(whoop: .connected, needsProfile: false)) == .empty)
    }

    @Test("只戴 Apple Watch（R-P6-36）：不提示连接或重连 WHOOP，只剩去健康 app 填档案；首跑不等 WHOOP 连上")
    func appleWatchSourceHasNoWhoopPrompts() {
        for state in WhoopConnectionState.allCases {
            #expect(SceneChrome.resolve(Self.inputs(whoop: state, nightSource: .appleWatch)) == .empty, "\(state)")
            #expect(
                SceneChrome.resolve(Self.inputs(whoop: state, nightSource: .appleWatch, needsProfile: true)) == .setup(.completeProfileInHealth),
                "\(state)"
            )
            #expect(
                SceneChrome.resolve(Self.inputs(whoop: state, nightSource: .appleWatch, hasSettledSnapshot: false)) == .firstRun(.waitingForFirstScore),
                "\(state)"
            )
        }
    }

    @Test("首跑：回填三个进行中阶段 → fetchingHistory；完成、不需要或未判定且没有已结算的快照 → waitingForFirstScore；有已结算的快照不出首跑；WHOOP 没连不等明早")
    func firstRun() {
        for phase in [BackfillProgress.Phase.whoop, .health, .replay] {
            #expect(SceneChrome.resolve(Self.inputs(backfill: phase, hasSettledSnapshot: false)) == .firstRun(.fetchingHistory), "\(phase)")
            #expect(SceneChrome.resolve(Self.inputs(backfill: phase, hasSettledSnapshot: true)) == .empty, "\(phase)")
        }
        for phase in [BackfillProgress.Phase.completed, .notNeeded] {
            #expect(SceneChrome.resolve(Self.inputs(backfill: phase, hasSettledSnapshot: false)) == .firstRun(.waitingForFirstScore), "\(phase)")
            #expect(SceneChrome.resolve(Self.inputs(backfill: phase, hasSettledSnapshot: true, subtitle: "Rest today")) == .subtitle("Rest today"))
        }
        #expect(SceneChrome.resolve(Self.inputs(backfill: nil, hasSettledSnapshot: false)) == .firstRun(.waitingForFirstScore))
        // WHOOP 来源没连：第 4 档提示连接，不说「等明早」。
        #expect(SceneChrome.resolve(Self.inputs(whoop: .notConfigured, backfill: .completed, hasSettledSnapshot: false)) == .setup(.connectWhoop))
    }

    @Test("首跑按「没有已结算的快照」判（例外 E3）：T36 的未结算快照在时，回填中照样出 fetchingHistory、回填完照样出 waitingForFirstScore")
    func fetchingHistoryShowsEvenWithUnsettledSnapshot() {
        // 模型给的输入：有一张未结算的快照 → hasSettledSnapshot 为 false，字幕是那张快照的（等待打分的系统状态句）。
        for phase in [BackfillProgress.Phase.whoop, .health, .replay] {
            let inputs = Self.inputs(backfill: phase, hasSettledSnapshot: false, subtitle: "Waiting on sleep data")
            #expect(SceneChrome.resolve(inputs) == .firstRun(.fetchingHistory), "\(phase)")
        }
        let done = Self.inputs(backfill: .completed, hasSettledSnapshot: false, subtitle: "Waiting on sleep data")
        #expect(SceneChrome.resolve(done) == .firstRun(.waitingForFirstScore))
    }

    @Test("admitsLastData 与 resolve(_:).drawsLastScene 同一判据：每种已判定的权益、每种缓存（含没有）都对得上")
    func admitsLastDataMatchesDrawsLastScene() {
        let states: [EntitlementState?] = [
            nil, .unlocked, .trialUntil(Self.now.addingTimeInterval(3 * 86_400)), .neverSubscribed,
            .expired(endedAt: Self.now.addingTimeInterval(-60), wasTrial: true), .revoked(at: Self.now.addingTimeInterval(-60)),
        ]
        for entitlement in states {
            for cached in states {
                let chrome = SceneChrome.resolve(Self.inputs(entitlement: entitlement, cached: cached))
                #expect(
                    SceneChrome.admitsLastData(entitlement: entitlement, cachedEntitlement: cached) == chrome.drawsLastScene,
                    "\(String(describing: entitlement)) / \(String(describing: cached))"
                )
            }
        }
    }

    @Test("今天一行的小标：动作行与空行 today；系统状态句（两种语言）与首跑、提示、要处理的事 now；锁定与未判定没有这一行")
    func todayLineLabels() {
        #expect(TodayLineLabel.kind(SceneChromeState.subtitle("A 25-min walk will do").todayLine) == .today)
        #expect(TodayLineLabel.kind(SceneChromeState.empty.todayLine) == .today)
        for entry in SubtitleComposer.catalog {
            for language in CopyLanguage.allCases {
                #expect(TodayLineLabel.kind(SceneChromeState.subtitle(entry.copy.text(language)).todayLine) == .now, "\(entry.key) \(language)")
            }
        }
        let statuses: [SceneChromeState] = [
            .notice(.startFailed), .setup(.connectWhoop), .trialEndingSoon, .firstRun(.fetchingHistory),
            .firstRun(.waitingForFirstScore),
        ]
        for state in statuses {
            #expect(TodayLineLabel.kind(state.todayLine) == .now, "\(state)")
        }
        #expect(TodayLineLabel.kind(SceneChromeState.locked(.trialEnded).todayLine) == nil)
        #expect(TodayLineLabel.kind(SceneChromeState.pendingEntitlement(drawsLastScene: true).todayLine) == nil)
    }

    @Test("Home's verdict line: none when locked, pending or empty; otherwise the state with its label and the given fill")
    func homeVerdictLine() {
        #expect(HomeVerdictLine.make(chrome: .locked(.trialEnded), backfillFill: nil) == nil)
        #expect(HomeVerdictLine.make(chrome: .pendingEntitlement(drawsLastScene: true), backfillFill: nil) == nil)
        #expect(HomeVerdictLine.make(chrome: .empty, backfillFill: nil) == nil, "nothing to say: no verdict on Home")

        let action = HomeVerdictLine.make(chrome: .subtitle("A 25-min walk will do"), backfillFill: nil)
        #expect(action?.state == .subtitle("A 25-min walk will do") && action?.label == .today && action?.backfillFill == nil)
        let status = HomeVerdictLine.make(chrome: .setup(.connectWhoop), backfillFill: nil)
        #expect(status?.label == .now)
        let fetching = HomeVerdictLine.make(chrome: .firstRun(.fetchingHistory), backfillFill: 0.4)
        #expect(fetching?.label == .now && fetching?.backfillFill == 0.4)
    }

    @Test("锁定原因的映射与 Task 4 同一张表；未判定不算锁定")
    func lockReasons() {
        for (state, reason) in Self.lockedStates {
            #expect(LockPresentation.reason(for: state) == reason)
        }
        #expect(LockPresentation.reason(for: .unlocked) == nil)
        #expect(LockPresentation.reason(for: .trialUntil(Self.now)) == nil)
        #expect(LockPresentation.reason(for: nil) == nil)
    }
}
