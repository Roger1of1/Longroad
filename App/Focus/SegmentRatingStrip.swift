import FocusSession
import SwiftUI

/// 走动段的分段自评条（阶段 6 裁定 R-P6-11）：一句问话 + 五个小人（`RatingFaces`，词与符号取 `SceneVocabulary` / `SceneSymbols`），
/// 对象是刚结束的那个读段。一次点击即收起——收起由场景屏模型做（点过的那一条不再画，`SceneScreenModel.panel(at:)`），这里不留状态；
/// 首击为准由实验单元服务的 `segmentRated` 保证（通知动作、Live Activity 按钮先点了，这里的点击静默丢弃）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 10 只改 body 与私有成员。
struct SegmentRatingStrip: View {
    let onRate: (SelfRating) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
            Text("focus.segmentRating.prompt")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            RatingFaces(onRate: onRate)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Focus.segmentRatingStrip)
    }
}

#if DEBUG
#Preview("走动段的分段自评条") {
    SegmentRatingStrip { _ in }
        .padding()
}
#endif
