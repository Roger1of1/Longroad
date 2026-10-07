import AppPresentation
import SwiftUI

/// 场景屏的叠层行（阶段 6 第 3.3 节，裁定 R-P6-22）：只画 `SceneChrome.resolve` 定下的那一档，一次一句。
///
/// 权益未判定、锁定（锁定叠层独占）与空都不画；待开始、临时提示、首跑是一句小字；需要本人处理是一个胶囊按钮（去设置）；试用将尽是
/// 一句可点的字（开付费墙）；字幕行是后端按 app 语言渲染好的句子（`privacySensitive`，两行、最多缩到 0.85）。全部无数字。
struct SceneChromeLine: View {
    let state: SceneChromeState
    let onSetup: () -> Void
    let onTrialEndingSoon: () -> Void

    var body: some View {
        switch state {
        case .pendingEntitlement, .locked, .empty:
            EmptyView()
        case .pendingStart:
            line("scene.pendingStart")
        case .notice(let notice):
            line(noticeKey(notice))
        case .setup(let prompt):
            Button(action: onSetup) {
                Text(setupKey(prompt))
                    .multilineTextAlignment(.center)
            }
            .font(.footnote.bold())
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .accessibilityHint("scene.setup.hint")
            .accessibilityIdentifier(AccessibilityID.Scene.setupPrompt)
        case .trialEndingSoon:
            Button(action: onTrialEndingSoon) {
                Text("scene.trialEndingSoon")
                    .multilineTextAlignment(.center)
            }
            .font(.footnote)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityHint("scene.trialEndingSoon.hint")
            .accessibilityIdentifier(AccessibilityID.Scene.trialEndingSoon)
        case .firstRun(let status):
            line(firstRunKey(status))
        case .subtitle(let text):
            Text(verbatim: text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(ChromeMetrics.subtitleLineLimit)
                .minimumScaleFactor(ChromeMetrics.subtitleMinimumScaleFactor)
                .privacySensitive()
                .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
        }
    }

    private func line(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
    }

    private func noticeKey(_ notice: SceneNotice) -> LocalizedStringKey {
        switch notice {
        case .startFailed: "scene.notice.startFailed"
        case .endFailed: "scene.notice.endFailed"
        case .ratingNotSaved: "scene.notice.ratingNotSaved"
        }
    }

    private func setupKey(_ prompt: SetupPrompt) -> LocalizedStringKey {
        switch prompt {
        case .reconnectWhoop: "scene.setup.reconnectWhoop"
        case .connectWhoop: "scene.setup.connectWhoop"
        case .completeProfileInHealth: "scene.setup.completeProfile"
        }
    }

    private func firstRunKey(_ status: FirstRunStatus) -> LocalizedStringKey {
        switch status {
        case .fetchingHistory: "scene.firstRun.fetchingHistory"
        case .waitingForFirstScore: "scene.firstRun.waitingForFirstScore"
        }
    }
}
