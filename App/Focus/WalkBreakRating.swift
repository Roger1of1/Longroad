import AppPresentation
import FocusSession
import SceneRendering
import SwiftUI
import VitalsCore

/// 走动段的分段自评（阶段 6 裁定 R-P6-11；A3；样稿 focus-and-feeling 的 `.ask` + `.rate`）：一句小型大写的问话 + 五张脸
///（`SegmentRatingStrip`），on the session entry. The scene Home asks the same in its foot card (`SceneSessionRow`).
/// 一次点击即收起：模型记下点过的那一条（`SceneScreenModel.rateSegment`），会话条目改画「Noted …」那一行（`NotedSegmentRow`）。
struct WalkBreakRating: View {
    let prompt: SegmentRatingPrompt
    let onRate: (SegmentRatingPrompt, SelfRating) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("focus.segmentRating.prompt")
                .notebookText(.sectionCaption)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            SegmentRatingStrip(prompt: prompt, style: .labeled, onRate: onRate)
                .padding(.horizontal, -4)
        }
    }
}

/// The five faces that answer how a stretch felt (`RatingFigureStrip`，与结束弹层、打卡、Live Activity 同一条），对象是刚结束的那个读段
///（`prompt`，画出来时就定了，点按时不重算）。首击为准由实验单元服务的 `segmentRated` 保证（通知动作、Live Activity 按钮先点了，这里的
/// 点击静默丢弃）。标识沿用旧的自评条：容器 `focus.segmentRatingStrip`，五张脸 `focus.ratingFace.1`…`5`（UI 测试按它点）。
struct SegmentRatingStrip: View {
    let prompt: SegmentRatingPrompt
    let style: RatingFigureStripStyle
    let onRate: (SegmentRatingPrompt, SelfRating) -> Void

    var body: some View {
        RatingFigureStrip(style: style) { rating, figure in
            Button {
                onRate(prompt, rating)
            } label: {
                figure
            }
            .buttonStyle(RatingFigureButtonStyle())
            .accessibilityIdentifier(AccessibilityID.Focus.ratingFace(rating.rawValue))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Focus.segmentRatingStrip)
    }
}

/// 点过之后的那一行（样稿 `.noted`）：钢笔蓝的勾 +「Noted for that stretch: Good」（词是钢笔蓝、中等字重）。
struct NotedSegmentRow: View {
    let rating: SelfRating

    @Environment(\.copyLanguage) private var language
    @ScaledMetric(relativeTo: .body) private var checkSize: CGFloat = 20

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            MarkImage(.check)
                .frame(width: checkSize, height: checkSize)
                .foregroundStyle(NotebookColor.pen.color)
            Text("focus.segmentRating.noted \(word)")
                .notebookText(.body, color: NotebookColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: NotebookMetrics.minimumHitTarget, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// 自评的词（后端词，与小人下面的词同一个），钢笔蓝、中等字重。
    private var word: Text {
        Text(verbatim: SceneVocabulary.selfRatingWord(rating.rawValue, language: language))
            .font(NotebookFont.emphasis)
            .foregroundStyle(NotebookColor.pen.color)
    }
}

#if DEBUG
/// 预览：要自评与点过以后；浅色与深色各一份。
private struct WalkBreakRatingPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            WalkBreakRating(prompt: SegmentRatingPrompt(sessionID: UUID(), readingIndex: 0)) { _, _ in }
            if let rating = SelfRating(rawValue: 4) {
                NotedSegmentRow(rating: rating)
            }
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 24)
        .notebookPage()
    }
}

#Preview("Walk break rating, light") {
    WalkBreakRatingPreview()
}

#Preview("Walk break rating, dark") {
    WalkBreakRatingPreview()
        .preferredColorScheme(.dark)
}
#endif
