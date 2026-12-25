import AppPresentation
import SwiftUI

/// Apple 健康的读取说明与授权（样稿 first-launch 的「Read from Apple Health」一页；设置的 Apple Health 页用整块，引导的健康一页用读取理由
/// `HealthReasonsList`、按钮与「Access requested」放进页脚）：
/// 读什么（`HealthReasonsList`，平常话，不列 HealthKit 类型名）、「在这台 iPhone 上算」的页边注、请求状态（`HealthAccessStatus`）。
/// 整块是一个容器元素 `onboarding.healthAccess`；出现时读一次请求状态。铺满整页宽（页边栏在组件里）。
///
/// HealthKit 不告诉 app 读权限被准还是被拒，只能知道「请求过没有」：请求过之后只写「Access requested」，不写一个假的「已授权」。
struct HealthAccessPanel: View {
    let model: HealthAccessModel
    let includesAppleWatchNights: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HealthReasonsList(includesAppleWatchNights: includesAppleWatchNights)
            MarginNote(mark: .phone, text: Text("onboarding.health.onDevice"))
            HealthAccessStatus(model: model)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, NotebookMetrics.trailingGutter)
                .padding(.top, 14)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.healthAccess)
        .task {
            await model.load()
        }
    }
}

/// 读取理由（与授权页申请的集合 `HealthReadItem` 一一对得上）：小型大写的「What Longroad reads」，下面每一类一行、页边栏挂它的记号——
/// 心率（含血压读数）、活动、锻炼与心肺适能、睡眠、档案；夜间来源是 Apple Watch 时另有一行夜间读项（`includesAppleWatchNights`）。
struct HealthReasonsList: View {
    let includesAppleWatchNights: Bool
    /// Its own small-caps head with the rule under it. False under a row that says the same (`UseMyDataPage`: "Everything it reads").
    var showsTitle: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsTitle {
                Text("onboarding.health.reasons.title")
                    .notebookText(.sectionCaption)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.bottom, 6)
                NotebookRule()
            }
            reason(.heart, "onboarding.health.reason.heart")
            reason(.walk, "onboarding.health.reason.movement")
            reason(.run, "onboarding.health.reason.workouts")
            reason(.moon, "onboarding.health.reason.sleep")
            if includesAppleWatchNights {
                reason(.watch, "onboarding.health.reason.appleWatchNights")
            }
            reason(.person, "onboarding.health.reason.profile")
        }
    }

    private func reason(_ mark: NotebookMark, _ key: LocalizedStringKey) -> some View {
        RuledRow(mark: mark, title: Text(key), showsChevron: false)
    }
}

/// 请求状态与「Allow access」（读到之前不画按钮，免得已请求过的人看到一闪而过的按钮）：设备不支持时如实一句；没请求过是墨色主按钮
///（`onboarding.healthAllowButton`，请求中不可再点）；请求过是「Access requested」的勾（`DoneMark`，取代按钮）。
struct HealthAccessStatus: View {
    let model: HealthAccessModel

    var body: some View {
        if !model.hasLoaded {
            StatusLine(Text("settings.health.checking"))
        } else if !model.isSupported {
            StatusLine(Text("onboarding.health.unsupported"))
        } else if model.offersRequest {
            Button {
                Task { await model.request() }
            } label: {
                Text("onboarding.health.allow")
            }
            .buttonStyle(.notebookPrimary)
            .disabled(model.isRequesting)
            .accessibilityIdentifier(AccessibilityID.Onboarding.healthAllowButton)
        } else {
            DoneMark(text: Text("onboarding.health.requested"))
        }
    }
}
