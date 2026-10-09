import AppCore
import FocusSession
import SwiftUI
import UIKit

/// 会话结束的弹层（阶段 6 第 3.3 节，Task 10；规格 10.5「结束时的一句话」与「自评」）：成本句一次性出现、不留在画面上；
/// 设置里自评开着 → 五个小人（`RatingFaces`）+ Skip，点一个即记、弹层收起；关着 → 只有 OK。
///
/// - 成本句是无数字原则的两处例外之一（规格 10.6、裁定 R-P6-4：「坐了 95 分钟……」），`privacySensitive`；没有句子（成本还没算出、
///   运动会话）时只说「专注结束」。
/// - 跳过与划掉都经弹层收起的回调（场景屏的 `onDismiss` → `SceneScreenModel.endSheetDismissed()`）记进 `RatingPromptMemory`，
///   保留期内重开 app 不再补弹这一场。
/// - 字号不设上限（第 4 节：弹层可滚动），所以内容放在 `ScrollView` 里、两档高度；无障碍字号下只开整页。
struct SessionEndSheet: View {
    let summary: SessionEndSummary
    let onRate: (SelfRating) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(spacing: ChromeMetrics.sectionSpacing) {
                sentence
                if summary.asksForRating {
                    Text("focus.endSheet.question")
                        .font(.subheadline)
                        .foregroundStyle(ChromeColors.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                    RatingFaces(onRate: onRate)
                    Button {
                        dismiss()
                    } label: {
                        // 点击区撑在字外面（无障碍审计：字小，按钮本身要 44 × 44）。
                        Text("focus.endSheet.skip")
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minWidth: ChromeMetrics.minimumHitTarget, minHeight: ChromeMetrics.minimumHitTarget)
                            .contentShape(.rect)
                    }
                    .accessibilityIdentifier(AccessibilityID.Focus.skipButton)
                } else {
                    Button {
                        dismiss()
                    } label: {
                        Text("common.ok")
                            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
                    }
                    .buttonStyle(.glassProminent)
                    .accessibilityIdentifier(AccessibilityID.Focus.okButton)
                }
            }
            .padding(ChromeMetrics.screenPadding)
            .frame(maxWidth: .infinity)
        }
        // 无障碍字号下直接开成整页（中号放不下，内容要滚；滚动条照常显示，看得出下面还有）。
        .presentationDetents(dynamicTypeSize.isAccessibilitySize || DebugLaunchScreen.forcesLargeEndSheet ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        // 不透明底：iOS 26 的弹层默认半透明，透出的场景画面会让字的对比度随位置变（无障碍审计）。
        .presentationBackground(Color(uiColor: .systemBackground))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Focus.endSheet)
    }

    @ViewBuilder
    private var sentence: some View {
        if summary.sentence.isEmpty {
            Text("focus.endSheet.ended")
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        } else {
            Text(verbatim: summary.sentence)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .privacySensitive()
        }
    }
}

#if DEBUG
#Preview("结束弹层：成本句 + 自评") {
    Color.clear.sheet(isPresented: .constant(true)) {
        SessionEndSheet(summary: SessionEndSummary(sessionID: UUID(), sentence: "Sat 95 min, HR a bit high, fast drop after walks", asksForRating: true)) { _ in }
    }
}

#Preview("结束弹层：自评关闭") {
    Color.clear.sheet(isPresented: .constant(true)) {
        SessionEndSheet(summary: SessionEndSummary(sessionID: UUID(), sentence: "Sat 30 min", asksForRating: false)) { _ in }
    }
}
#endif
