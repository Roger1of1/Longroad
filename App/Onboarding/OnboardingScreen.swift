import AppCore
import AppPresentation
import os
import SwiftUI

/// 首次启动（规格 10.7：顺序固定——WHOOP 授权 → HealthKit 授权 → 生日、性别、所在地、可选 VO2 校准 → 关掉 WHOOP 步数写入的提示
/// → 通知权限；最后一屏说明冷启动时间线与免责，预告前几周小人是线稿）。每一步都能「稍后」，设置页里能补做。
///
/// 阶段 6 Task 1：无参，从环境取组合根（`AppRootView` 注入）；Task 5 重建。
struct OnboardingScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var step: OnboardingStep = DebugLaunchScreen.onboardingStep ?? OnboardingFlow.first
    @State private var isWorking = false
    private let logger = Logger(subsystem: "com.longroad.app", category: "onboarding")

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(Self.lead(step))
                        .font(.body)
                        .foregroundStyle(.secondary)
                    content
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) {
                actions
                    .padding(20)
                    .background(.bar)
            }
            .navigationTitle(Self.title(step))
        }
        .accessibilityIdentifier(AccessibilityID.Onboarding.screen)
        .onOpenURL { url in
            // 引导没走完时没有场景屏可回：组件深链也只是把 app 带到前台，留在引导这一步。WHOOP 回调由授权会话截获，不在这里处理。
            logger.notice("引导进行中收到链接（\(String(describing: AppLink.parse(url)), privacy: .public)），留在引导")
        }
    }

    // MARK: - 每一步

    @ViewBuilder
    private var content: some View {
        switch step {
        // 阶段 6 Task 6（车道 B）删了设置里的三个旧节：这三步先改嵌冻结的跨车道视图（T5 填实、整屏重建时一并替换）。
        case .whoop:
            WhoopConnectView(model: WhoopConnectionModel(port: environment))
        case .health:
            HealthAccessView(model: HealthAccessModel(port: environment))
        case .profile:
            VStack(alignment: .leading, spacing: 12) {
                ProfileFactsView(facts: environment.healthFacts)
            }
            .task {
                if environment.healthFacts == nil { await environment.reloadHealthFacts() }
            }
        case .whoopWrites:
            Text("settings.health.whoopStepWrites")
        case .notifications:
            EmptyView()
        case .finale:
            ColdStartTimeline()
            Disclaimer()
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch step {
        case .notifications:
            VStack(spacing: 12) {
                Button {
                    Task {
                        isWorking = true
                        await environment.requestNotificationAuthorization()
                        isWorking = false
                        advance()
                    }
                } label: {
                    Text("允许通知").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isWorking)
                Button("common.notNow") {
                    // 只记下选择：引导结束时不再申请（设置页「通知」一节可手动开启）。
                    environment.deferNotificationAuthorization()
                    advance()
                }
            }
        case .finale:
            Button {
                Task {
                    isWorking = true
                    await environment.completeOnboarding()
                    isWorking = false
                }
            } label: {
                Text("开始").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isWorking)
        case .whoop, .health, .profile, .whoopWrites:
            Button {
                advance()
            } label: {
                Text(nextTitle).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var nextTitle: LocalizedStringKey {
        switch step {
        case .whoop: environment.whoopState == .connected ? "common.continue" : "common.notNow"
        case .health, .profile, .whoopWrites, .notifications, .finale: "common.continue"
        }
    }

    private func advance() {
        if let next = OnboardingFlow.next(after: step, hasWhoopStepWrites: environment.hasWhoopStepWrites) {
            step = next
        }
    }

    // MARK: - 文案

    static func title(_ step: OnboardingStep) -> String {
        switch step {
        case .whoop: "连接 WHOOP"
        case .health: "读取健康数据"
        case .profile: "你的档案"
        case .whoopWrites: "关掉重复的步数"
        case .notifications: "通知"
        case .finale: "前几周会是线稿"
        }
    }

    static func lead(_ step: OnboardingStep) -> String {
        switch step {
        case .whoop:
            "坡度与精神头来自 WHOOP 每天早上的恢复打分。粘贴你在 WHOOP Developer Dashboard 里的 Client ID 与 Secret，然后登录 WHOOP 授权。"
        case .health:
            "小人的位置、姿态与体型来自 Apple Watch：心率、步数、步速、VO2 max 与锻炼，另读生日与性别。数据只在这台手机上计算，不离开设备。"
        case .profile:
            "性别与生日读自健康 app；寿命表默认跟随设备地区。做过实验室或跑步测试的，可以填一次 VO2 max 实测值，年龄区间会更窄。"
        case .whoopWrites:
            "健康 app 里有 WHOOP 写入的步数。本 app 只认 Apple Watch 与 iPhone 的步数，但健康 app 里的总数会重复计数。"
        case .notifications:
            "专注时到点会提醒「起身走走」（时间敏感级别）。以后的急性提示与每周小结也走通知。"
        case .finale:
            "身体的常态要先学几周。这段时间里小人是没描完的线稿，这是诚实的「还不知道」，不是出了错。"
        }
    }
}
