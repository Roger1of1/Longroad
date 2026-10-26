import AppPresentation
import SwiftUI

/// 页脚的主按钮（样稿 `.primary`：实心墨底、纸色字，每页同一个位置；深色下照旧实心，只有首页的「Start focus」描边，A12）：按模型此刻的
/// 主动作走一步（`OnboardingModel.performPrimary`——Continue、Allow notifications、Get started……）。标识 `onboarding.primaryButton`。
/// 进行中整行不可点由页脚统一管（`OnboardingPageContext.isBusy`）。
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
