import AppPresentation
import SwiftUI
import VitalsCore

/// 引导的 Apple 健康一页（Field Notebook 样稿 first-launch 第 5、6 页；阶段 6 第 3.2 节第三、四步）：标题与导语，「What Longroad reads」
/// 与一类一行的读取理由（`HealthReasonsList`，与设置的 Apple Health 页同一个组件；夜间来源是 Apple Watch 时多一行夜间读项），
/// 「在这台 iPhone 上算」的页边注，then 「About you」 (`OnboardingProfileSection`: sex and birth year from Health, the region).
/// The two were separate pages until 23 October 2026 (Roger: onboarding cut to 5–6 pages); they are one now because the facts in
/// 「About you」 come from Health right after this page's request. 页脚：
///
/// - 读到请求状态之前：一句「Checking Health access…」，不画按钮（免得已请求过的人看到一闪而过的「Allow access」）。
/// - 没请求过：「Allow access」（`onboarding.healthAllowButton`，经模型的主动作申请）与「Not now」。「About you」 shows 「Not read yet」
///   for sex and birth year; the region can be chosen already.
/// - 请求过：Continue 与「Access requested」的勾（取代引发它的按钮；HealthKit 不告诉 app 准没准，所以不写「已授权」）; 「About you」
///   shows what Health gave (or 「Not set in Health」 with 「Add details in Health ›」).
/// - 设备不支持：正文里一句状态行，页脚 Continue。
///
/// 三种都有一句「随时可以在设置里改」。读取理由与状态是一个容器 `onboarding.healthAccess`，「About you」 is `onboarding.step.profile`;
/// 出现时读一次请求状态。
///
/// On the aged pad (D-UI-15 v3; 28 October 2026): two cards under the title, 12 pt apart, each opening with its small-caps head:
/// what Longroad reads (with the on-device note and, on a device without Health, the status line), then 「About you」.
struct OnboardingHealthStep: View {
    @State private var profile: ProfileSettingsModel
    @State private var showsRegion = false
    let model: OnboardingModel
    let context: OnboardingPageContext

    @Environment(AppEnvironment.self) private var environment

    init(profile: ProfileSettingsModel, model: OnboardingModel, context: OnboardingPageContext) {
        _profile = State(initialValue: profile)
        self.model = model
        self.context = context
    }

    private var access: HealthAccessModel { model.healthAccess }

    var body: some View {
        OnboardingPage(context: context, label: Text("onboarding.health.label"), identifier: AccessibilityID.Onboarding.step("health")) {
            OnboardingTitle(title: Text("onboarding.health.title"), lead: Text("onboarding.health.lead"), focus: context.titleFocus)
            NotebookCard(seed: 2, top: 14, bottom: 16) {
                HealthReasonsList(includesAppleWatchNights: environment.nightSource == .appleWatch)
                MarginNote(mark: .phone, text: Text("onboarding.health.onDevice"))
                if access.hasLoaded && !access.isSupported {
                    StatusLine(Text("onboarding.health.unsupported"))
                        .padding(.top, 14)
                        .padding(.leading, NotebookMetrics.textLeading)
                        .padding(.trailing, 24)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.Onboarding.healthAccess)
            .padding(.top, NotebookMetrics.onboardingCardLead)
            OnboardingProfileSection(profile: profile, showsFacts: access.requested == true, showsRegion: $showsRegion)
                .padding(.top, NotebookMetrics.pieceSpacing)
        } foot: {
            Text("onboarding.laterInSettings")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
            HealthFootActions(model: model)
        }
        .task {
            await access.load()
        }
        .sheet(isPresented: $showsRegion) {
            RegionSheet(selection: $profile.region)
        }
    }
}

/// 健康一页的动作行（见 `OnboardingHealthStep`）。
private struct HealthFootActions: View {
    let model: OnboardingModel

    private var access: HealthAccessModel { model.healthAccess }

    var body: some View {
        if !access.hasLoaded {
            StatusLine(Text("settings.health.checking"))
                .frame(minHeight: NotebookMetrics.buttonHeight, alignment: .leading)
        } else if access.offersRequest {
            OnboardingActionRow {
                Button {
                    Task { await model.performPrimary() }
                } label: {
                    Text("onboarding.health.allow")
                }
                .buttonStyle(.notebookPrimary)
                .accessibilityIdentifier(AccessibilityID.Onboarding.healthAllowButton)
                OnboardingNotNowButton(model: model)
            }
        } else {
            OnboardingActionRow {
                OnboardingPrimaryButton(model: model, title: "common.continue")
                if access.isSupported {
                    DoneMark(text: Text("onboarding.health.requested"))
                        .padding(.leading, 8)
                }
            }
        }
    }
}
