import AppCore
import AppPresentation
import os
import SceneRendering
import SwiftUI

/// 打开 app 只有这一屏（规格 10.6 app 屏）：满屏小人，同一 `SceneParameters`，只是这里有肢体动画。
///
/// - 肢体动画：`TimelineView(.animation)` 逐帧给关键帧相位（`SceneScreenFrame`）；Reduce Motion 开启时只画快照
///   （规格 10.2），时间线退回每分钟一帧——天气转换与会话段切换仍按时刻表换画。
/// - 手势（规格 10.6）：单击小人 → 年龄行 3 秒（读屏：小人的「显示年龄」动作，公告读出年龄行）；单击场景 → 1.5 秒后开始读书（其间再点取消）；双击 → 运动；
///   会话中单击场景 → 结束（成本句 + 自评弹层）。小人的点击区由渲染实现登记（`sceneFigureOverlay`），换真美术不用改这里。
/// - 屏上文字只有：字幕行、点小人的年龄行（唯一的度量数字，`privacySensitive`）、专注中的段名与「结束」、底部两个入口。
///
/// 阶段 6 Task 1：`SceneScreen()` 改为无参（从环境取组合根），本体搬到这里、由它带着组合根构造；模型仍在 app target，Task 9 重建。
///
/// 阶段 6 Task 3 的过渡接线（裁定 R-P6-31，Task 9 用 `SceneChrome` 与 `LockPresentation` 整体替换）：权益锁定时画线稿（绝不画上次的场景，
/// R-P5-B6）、叠上 `LockedOverlay`、单击场景开付费墙、不开会话，字幕行与会话面板不显示；设置按钮照常（R-P6-9）。
struct SceneScreenContent: View {
    let environment: AppEnvironment
    @State private var model: SceneScreenModel
    @State private var showsSettings = false
    @State private var showsPaywall = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "scene-screen")

    init(environment: AppEnvironment) {
        self.environment = environment
        _model = State(initialValue: SceneScreenModel(environment: environment))
    }

    var body: some View {
        ZStack {
            sceneLayer
                .ignoresSafeArea()
            if let lockReason {
                LockedOverlay(
                    reason: lockReason, onUnlock: { showsPaywall = true },
                    onRestore: { Task { await model.restorePurchases() } }
                )
            }
            chrome
        }
        .sheet(isPresented: $showsPaywall) {
            PaywallSheet(entryPoint: .locked)
        }
        .sheet(item: $model.endSheet, onDismiss: { model.endSheetDismissed() }) { summary in
            SessionEndSheet(summary: summary) { rating in
                Task { await model.rate(rating) }
            }
        }
        .sheet(isPresented: $showsSettings) {
            SettingsScreen()
        }
        .task {
            await model.load()
            #if DEBUG
            await runDebugLaunch()
            #endif
            // 每分钟重读一次快照：观察者与后台刷新写的新快照不会通知这一屏（挂起时进程不跑，这个循环也不跑）。
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                await model.load()
            }
        }
        .onChange(of: environment.sceneRevision) {
            Task { await model.load() }
        }
        .onOpenURL { url in
            handle(url)
        }
    }

    // MARK: - 链接

    /// 组件的唯一深链（`dualvitals://scene`）落在这一屏：收起叠在上面的设置页（方法页在设置页的导航栈里，一起收起），回到画面。
    /// WHOOP 回调由 `ASWebAuthenticationSession` 在会话内截获，不在这里处理（`AppLink`）；其余链接记日志忽略。
    private func handle(_ url: URL) {
        let link = AppLink.parse(url)
        switch link {
        case .scene:
            showsSettings = false
        case .whoopCallback:
            // 不记 URL：里面带授权码。
            logger.notice("WHOOP 回调经 onOpenURL 到达（应由授权会话截获），忽略")
        case .unknown:
            logger.notice("未知链接，忽略：scheme=\(url.scheme ?? "", privacy: .public) host=\(url.host() ?? "", privacy: .public)")
        }
    }

    // MARK: - 场景

    @ViewBuilder
    private var sceneLayer: some View {
        let animates = SceneScreenFrame.animatesLimbs(reduceMotion: reduceMotion)
        Group {
            if animates {
                TimelineView(.animation(minimumInterval: AppCoreConstants.Animation.minimumFrameInterval)) { context in
                    scene(at: context.date, animates: true)
                }
            } else {
                TimelineView(.everyMinute) { context in
                    scene(at: context.date, animates: false)
                }
            }
        }
        .contentShape(.rect)
        .onTapGesture(count: 2) {
            guard lockReason == nil else { return }
            Task { await model.tap(.double, onFigure: false) }
        }
        .onTapGesture {
            guard lockReason == nil else {
                showsPaywall = true
                return
            }
            Task { await model.tap(.single, onFigure: false) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.canvas)
        .accessibilityAction(named: "开始读书专注") { Task { await model.start(.reading) } }
        .accessibilityAction(named: "开始运动专注") { Task { await model.start(.exercise) } }
        .accessibilityAction(named: "结束专注") { Task { await model.endSession() } }
    }

    private func scene(at date: Date, animates: Bool) -> some View {
        SceneView(
            parameters: lockReason == nil ? model.frame(at: date, animatesLimbs: animates) : model.lockedFrame(at: date, animatesLimbs: animates),
            context: .appScreen(focusTimer: model.focusTimer(at: date))
        )
        .sceneFigureOverlay { _ in
            FigureHitArea(
                showsAgeLine: model.showsAgeLine(at: date), ageLine: model.ageLineText,
                onTap: { kind in Task { await model.tap(kind, onFigure: true) } },
                onShowAge: { model.showAgeLineForAccessibility() }
            )
        }
    }

    #if DEBUG
    /// `-DVScreen` 直达（`DebugLaunchScreen`）：设置页直接弹出；专注中 / 结束弹层经会话服务的公开入口真开（并结束）一场读书。
    private func runDebugLaunch() async {
        switch DebugLaunchScreen.current {
        case let screen? where screen.opensSettings:
            showsSettings = true
        case .focus:
            if !model.isSessionActive { await model.start(.reading) }
        case .sessionEnd:
            if !model.isSessionActive { await model.start(.reading) }
            await model.endSession()
        default:
            break
        }
    }
    #endif

    // MARK: - 权益锁定（过渡接线，R-P6-31）

    /// 锁定的原因；放行或还没判定为 nil。映射与 Task 4 的 `LockPresentation.reason(for:)` 同一张表，Task 9 换成它。
    private var lockReason: LockReason? {
        switch environment.entitlement {
        case .trialAvailable: .trialAvailable
        case .trialExpired: .trialEnded
        case .revoked: .refunded
        case .trialActive, .unlocked, nil: nil
        }
    }

    // MARK: - 场景之外的那几样

    private var chrome: some View {
        VStack(spacing: 12) {
            // 设置放左上：右上角是天气的固定位置（规格 10.1「太阳固定在右上角」）。
            HStack {
                Button {
                    showsSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.title3)
                        .padding(10)
                        .background(.ultraThinMaterial, in: .circle)
                }
                .accessibilityLabel("common.settings")
                .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
                Spacer()
            }
            Spacer()
            if lockReason == nil {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    if let progress = model.progress(at: context.date) {
                        SessionPanel(progress: progress) {
                            Task { await model.endSession() }
                        }
                    }
                }
                statusLine
            }
            BottomLinks()
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    /// 字幕行的位置：待开始读书的提示 > 临时提示 > WHOOP 需要处理 > 字幕行（规格 10.6「字幕行」）。
    @ViewBuilder
    private var statusLine: some View {
        if model.pendingStartAt != nil {
            Text("走向岩台 · 再点一下取消")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else if let notice = model.notice {
            Text(notice)
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else if let prompt = setupPrompt {
            Button(prompt) {
                showsSettings = true
            }
            .font(.footnote.bold())
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
        } else if !model.subtitle.isEmpty {
            Text(model.subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .privacySensitive()
        }
    }

    /// 需要本人去设置页处理的事：WHOOP 未连接或要重新授权（规格 11.3「明确入口」）、健康 app 里缺生日或性别。
    private var setupPrompt: String? {
        switch environment.whoopState {
        case .needsReauthorization:
            return "需要重新连接 WHOOP"
        case .notConfigured, .credentialsSaved:
            return "连接 WHOOP"
        case .connected:
            return environment.needsProfile ? "请在健康 app 设置生日与性别" : nil
        }
    }
}

#if DEBUG
#Preview("专注中的面板") {
    SessionPanel(
        progress: SessionProgress(stage: .reading, interval: Date.now.addingTimeInterval(-600)...Date.now.addingTimeInterval(1_800), countsDown: true)
    ) {}
    .padding()
}
#endif
