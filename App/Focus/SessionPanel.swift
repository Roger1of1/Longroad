import AppCore
import AppPresentation
import FocusSession
import SwiftUI

/// 专注中的会话面板（阶段 6 第 3.3 节，Task 10；规格 10.5）：段名 + 这一段的计时形状 + End；读书会话的走动段另有分段自评条
///（裁定 R-P6-11：对象是刚结束的读段，一次点击即收起）。判定（哪一段、哪一档、要不要自评条、点没点过）全在 `FocusPanelState` 与
/// 场景屏模型里，这里只排版。
///
/// - **玻璃**（裁定 R-P6-5）：场景上两处自定义玻璃之一（`floatingGlassControl`），与左上的设置按钮放在场景屏同一个 `GlassEffectContainer` 里。
/// - **无数字**（规格 10.6、裁定 R-P6-4）：`ProgressView(timerInterval:)` 由系统按时钟推进，两个标签都给空视图；旁白不读它自带的百分比，
///   读三档定性词（`QualitativeProgressValue.key(for:)`），挂在段名上（条本身对读屏隐藏）。段名是后端词（`SessionProgress.title`，按 app 语言）。
/// - **锁定**（R-P6-9）：进行中的会话照样显示面板，可结束、可自评；新会话由场景屏挡。
struct SessionPanel: View {
    let state: FocusPanelState
    let onEnd: () -> Void
    /// 分段自评：交回画这一条时拿到的那个读段（`SegmentRatingPrompt`），不在点按时重算。
    let onRateSegment: (SegmentRatingPrompt, SelfRating) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            HStack(spacing: ChromeMetrics.itemSpacing) {
                Label {
                    Text(verbatim: state.progress.title(AppLanguage.current))
                } icon: {
                    Image(systemName: symbol)
                }
                .font(.subheadline.bold())
                // 计时条的读法挂在段名上（条本身 4 pt 高，单独成元素时点击区不够，无障碍审计）：「段名，剩下的读书时间：过半」。
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text("focus.progress.value \(Text(progressLabel)) \(Text(QualitativeProgressValue.key(for: state.bucket)))"))
                Spacer(minLength: ChromeMetrics.itemSpacing)
                Button(action: onEnd) {
                    Text("focus.end")
                        .frame(minWidth: ChromeMetrics.minimumHitTarget)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .accessibilityIdentifier(AccessibilityID.Focus.endButton)
            }
            ProgressView(timerInterval: state.progress.interval, countsDown: state.progress.countsDown) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .accessibilityHidden(true)
            if let prompt = state.segmentRating {
                SegmentRatingStrip { rating in
                    onRateSegment(prompt, rating)
                }
                .transition(.opacity)
            }
        }
        .padding(ChromeMetrics.itemSpacing + ChromeMetrics.itemSpacing / 2)
        .floatingGlassControl(in: .rect(cornerRadius: ChromeMetrics.cornerRadius))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Focus.panel)
    }

    /// 读段倒计时（剩下的读书时间），走动与运动正计时（这一段已经过去的时间）。
    private var progressLabel: LocalizedStringKey {
        state.progress.countsDown ? "focus.progress.remaining" : "focus.progress.elapsed"
    }

    private var symbol: String {
        switch state.progress.stage {
        case .reading: "book"
        case .walking: "figure.walk"
        case .exercising: "figure.run"
        }
    }
}
