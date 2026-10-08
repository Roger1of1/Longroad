import AppCore
import AppPresentation
import os
import SceneRendering
import SwiftUI

/// 打开 app 只有这一屏（规格 10.6 app 屏；阶段 6 Task 9 重建）：满屏小人 + 左上设置按钮 + 叠层行 + 会话面板 + 底部入口 + 落点卡片。
/// 判定全在 `SceneScreenModel`（`AppPresentation`，有单测），这里只排版与接线。
///
/// - **美术接缝**（裁定 R-P6-6）：画面经 `TimelineView(SceneSchedule(snapshot:))` 只在快照的转换时刻与每分钟取一次语义参数
///   （`model.parameters(at:)`），交 `SceneView(parameters:context: .appScreen(focusTimer:))`；肢体动画与走动段的连续位移由渲染器自己
///   驱动（Reduce Motion 由 `SceneView` 关掉）。换渲染器这里一行不改。时刻表的身份随画的快照与会话变（`timelineIdentity`），
///   会话开始或结束后时刻表从此刻重新排起，不沿用上一个排定时刻。
/// - **叠层行**（裁定 R-P6-22）：`SceneChromeLine` 只画 `model.chrome` 那一档。锁定独占：线稿 + `LockedOverlay`，叠层行、底部入口、
///   落点卡片都不显示，设置按钮照常（R-P6-9）；单击场景开付费墙。进行中的会话面板照常（R-P6-9：可结束、可自评；Task 10）。
///   权益未判定（R-P6-23）时不提示、点按是空操作、不显示会话面板。
/// - **会话**（Task 10）：面板（`App/Focus/SessionPanel`，段名 + 计时形状 + End，走动段另有分段自评条）按 `model.panel(at:)` 每秒取一次；
///   结束弹层（`SessionEndSheet`：成本句 + 五个小人或 OK）收起时记进跳过自评的记忆。
/// - **手势**（规格 10.6）：单击小人 → 年龄行 3 秒（读屏：小人的「显示年龄」动作，公告读出年龄行）；单击场景 → 1.5 秒后开始读书
///   （其间再点取消）；双击 → 运动；会话中单击场景 → 结束（成本句 + 自评弹层）。小人的点击区由渲染实现登记（`sceneFigureOverlay`）。
/// - **落点卡片**（裁定 R-P6-12）：点开急性 / 周报通知后浮在上方，有用 / 无关记一次反馈后收起，关闭不记。
/// - 屏上文字只有：叠层行、点小人的年龄行（度量数字的例外之一，`privacySensitive`）、专注中的段名与「结束」、走动段自评条的一句问话与
///   五个自评词、底部入口、落点卡片；结束弹层的成本句是另一处例外。
struct SceneScreenContent: View {
    let environment: AppEnvironment
    @State private var model: SceneScreenModel
    @State private var showsSettings = false
    /// 「我的感觉」（底部入口；2026-10-08）。
    @State private var showsCheckIn = false
    /// 打开设置时直达的子页（叠层行「需要本人处理」的胶囊）；左上设置按钮打开首页（nil）。
    @State private var settingsRoute: SettingsRoute?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let logger = Logger(subsystem: "com.longroad.app", category: "scene-screen")

    init(environment: AppEnvironment) {
        self.environment = environment
        _model = State(initialValue: SceneScreenModel(
            scene: environment, focus: environment, entitlement: environment, whoop: environment, health: environment,
            settings: environment, language: AppLanguage.current, now: environment.now
        ))
    }

    var body: some View {
        ZStack {
            sceneLayer
                .ignoresSafeArea()
            if let lockReason {
                LockedOverlay(
                    reason: lockReason,
                    onUnlock: { model.requestPaywall(from: .locked) },
                    onRestore: { Task { await model.restorePurchases() } }
                )
            }
            chrome
        }
        .sheet(isPresented: $model.paywallRequested) {
            PaywallSheet(entryPoint: model.paywallEntryPoint)
        }
        // 锁定叠层「恢复购买」没恢复到（没有可恢复的 / 连不上 App Store），与付费墙同一说法。
        .alert(model.restoreFailure?.titleKey ?? "", isPresented: $model.isShowingRestoreFailure, presenting: model.restoreFailure) { _ in
            Button("common.ok", role: .cancel) {}
        } message: { failure in
            Text(failure.messageKey)
        }
        .sheet(item: $model.endSheet, onDismiss: { model.endSheetDismissed() }) { summary in
            SessionEndSheet(summary: summary) { rating in
                Task { await model.rate(rating) }
            }
        }
        .sheet(isPresented: $showsSettings) {
            SettingsScreen(route: settingsRoute)
        }
        .sheet(isPresented: $showsCheckIn) {
            CheckInSheet(port: environment)
        }
        .task {
            await model.load()
            #if DEBUG
            await runDebugLaunch()
            #endif
            // 每分钟重读一次（观察者与后台刷新写的新快照不会通知这一屏）；屏幕消失即停。
            await model.keepFresh()
        }
        .onChange(of: environment.sceneRevision) {
            Task { await model.reloadIfSceneChanged() }
        }
        // 点开通知留下的落点、权益判定出来（未判定时落点先留在端口里）：立即重读，不等下一分钟。
        .onChange(of: environment.pendingLanding) {
            Task { await model.load() }
        }
        .onChange(of: environment.entitlement) {
            Task { await model.load() }
        }
        .onOpenURL { url in
            handle(url)
        }
    }

    // MARK: - 链接

    /// 组件的唯一深链（`longroad://scene`）落在这一屏：收起叠在上面的设置页（方法页在设置页的导航栈里，一起收起），回到画面。
    /// WHOOP 回调由 `ASWebAuthenticationSession` 在会话内截获，不在这里处理（`AppLink`）；其余链接记日志忽略。
    private func handle(_ url: URL) {
        switch AppLink.parse(url) {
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

    private var sceneLayer: some View {
        TimelineView(SceneSchedule(snapshot: model.drawnSnapshot)) { context in
            scene(at: context.date)
        }
        .id(timelineIdentity)
        .contentShape(.rect)
        .onTapGesture(count: 2) {
            Task { await model.tap(.double, onFigure: false) }
        }
        .onTapGesture {
            Task { await model.tap(.single, onFigure: false) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Scene.canvas)
        .accessibilityAction(named: "scene.action.startReading") { Task { await model.start(.reading) } }
        .accessibilityAction(named: "scene.action.startExercise") { Task { await model.start(.exercise) } }
        .accessibilityAction(named: "scene.action.endFocus") { Task { await model.endSession() } }
    }

    private func scene(at date: Date) -> some View {
        SceneView(
            parameters: model.parameters(at: date),
            context: .appScreen(focusTimer: model.drawnSnapshot.flatMap { SceneFocusTimer.current(in: $0, at: date) })
        )
        .sceneFigureOverlay { _ in
            FigureHitArea(
                showsAgeLine: model.showsAgeLine(at: date), ageLine: model.ageLineText,
                onTap: { kind in Task { await model.tap(kind, onFigure: true) } },
                onShowAge: { announceAgeLine() }
            )
        }
    }

    /// 时刻表的身份：画的快照（生成时刻）与会话（起止）。`TimelineView` 的 `context.date` 是上一个排定时刻，不随模型状态前移；
    /// 身份一变，时刻表从此刻重新排起——没有快照时开了会话，小人立刻坐下，而不是等到下一分钟。
    private var timelineIdentity: [Date?] {
        [model.drawnSnapshot?.generatedAt, model.session?.start, model.session?.end]
    }

    /// 小人的「显示年龄」无障碍动作：出年龄行并公告（读屏用户不必在 3 秒里摸到叠层）。
    private func announceAgeLine() {
        AccessibilityNotification.Announcement(model.showAgeLineForAccessibility()).post()
    }

    #if DEBUG
    /// `-DVScreen` 直达（`DebugLaunchScreen`）：设置页、「我的感觉」直接弹出；专注中 / 结束弹层经会话的公开入口真开（并结束）一场读书。
    private func runDebugLaunch() async {
        switch DebugLaunchScreen.current {
        case let screen? where screen.opensSettings:
            showsSettings = true
        case .checkIn:
            showsCheckIn = true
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

    // MARK: - 锁定（裁定 R-P6-22：独占）

    private var lockReason: LockReason? {
        if case .locked(let reason) = model.chrome { return reason }
        return nil
    }

    // MARK: - 场景之外的那几样

    private var chrome: some View {
        // 设置按钮与会话面板是场景上仅有的两处自定义玻璃（裁定 R-P6-5），放在同一个容器里。
        GlassEffectContainer(spacing: ChromeMetrics.itemSpacing) {
            VStack(spacing: ChromeMetrics.itemSpacing) {
                // 设置放左上：右上角是天气的固定位置（规格 10.1「太阳固定在右上角」）。
                HStack {
                    SettingsButton {
                        settingsRoute = nil
                        showsSettings = true
                    }
                    Spacer()
                }
                if let landing = model.landing {
                    NotificationLandingCard(
                        landing: landing,
                        onFeedback: { useful in Task { await model.landingFeedback(useful: useful) } },
                        onDismiss: { model.dismissLanding() }
                    )
                    .transition(.opacity)
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    if let panel = model.panel(at: context.date) {
                        SessionPanel(
                            state: panel,
                            onEnd: { Task { await model.endSession() } },
                            onRateSegment: { prompt, rating in Task { await model.rateSegment(prompt, rating: rating) } }
                        )
                    }
                }
                // 叠层行按同一张时刻表重取：20:00 换晚间字幕、试用进入最后一天都在排定时刻上。
                TimelineView(SceneSchedule(snapshot: model.drawnSnapshot)) { _ in
                    SceneChromeLine(
                        state: model.chrome,
                        onSetup: { openSettings(for: model.chrome) },
                        onTrialEndingSoon: { model.requestPaywall(from: .settings) }
                    )
                }
                if model.showsBottomLinks {
                    BottomLinks(showsWhoop: model.showsWhoopLink, onCheckIn: { showsCheckIn = true })
                }
            }
            .padding(.horizontal, ChromeMetrics.screenPadding)
            .padding(.bottom, ChromeMetrics.itemSpacing)
            .dynamicTypeSize(...ChromeMetrics.sceneChromeDynamicTypeLimit)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: model.landing)
    }

    /// 胶囊对应的设置子页：连接 / 重连 WHOOP → WHOOP 页；去健康 app 填生日性别 → 档案页（那里有去健康 app 的入口）。
    private func openSettings(for state: SceneChromeState) {
        if case .setup(let prompt) = state {
            switch prompt {
            case .reconnectWhoop, .connectWhoop: settingsRoute = .whoop
            case .completeProfileInHealth: settingsRoute = .profile
            }
        } else {
            settingsRoute = nil
        }
        showsSettings = true
    }
}
