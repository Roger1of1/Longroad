import AppPresentation
import SwiftUI

/// 页脚的主按钮（样稿 `.primary`，每页同一个位置）：the app's shared primary style (`.notebookPrimary`; its look is decided there,
/// D-UI-15's pen outline included, never here)。按模型此刻的主动作走一步（`OnboardingModel.performPrimary`——Continue、Allow
/// notifications、Get started……）。标识 `onboarding.primaryButton`。进行中整行不可点由页脚统一管（`OnboardingPageContext.isBusy`）。
struct OnboardingPrimaryButton: View {
    let model: OnboardingModel
    let title: LocalizedStringKey

    var body: some View {
        Button {
            Task { await model.performPrimary() }
        } label: {
            Text(title)
        }
        .buttonStyle(.notebookPrimary)
        .accessibilityIdentifier(AccessibilityID.Onboarding.primaryButton)
    }
}

/// 「Not now」（样稿 `.secondary`：钢笔蓝字、没有底）：申请权限与购买的那几步才有（`OnboardingModel.offersNotNow`）；通知一步记下「稍后」，
/// 健康与试用直接往下走。标识 `onboarding.notNowButton`。
struct OnboardingNotNowButton: View {
    let model: OnboardingModel

    var body: some View {
        Button {
            model.notNow()
        } label: {
            Text("common.notNow")
        }
        .buttonStyle(.notebookSecondary)
        .accessibilityIdentifier(AccessibilityID.Onboarding.notNowButton)
    }
}
