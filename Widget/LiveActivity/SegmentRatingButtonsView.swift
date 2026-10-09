import SceneRendering
import SwiftUI
import WidgetCore

/// 走动段的五个分段自评小人（阶段 6 裁定 R-P6-11，Task 10）：对象是刚结束的读段，每个是一个 `RateSegmentIntent`（app 进程执行，
/// 由会话号与读段终点经 `SegmentRatingTarget` 解析读段序号）。锁屏不解锁也能点（实机清单第 19 项）。
/// 一次性控件：Live Activity 内容不因点过而变，按钮仍在，以首击为准（实验单元服务的 `segmentRated`）。没有数字；旁白读自评词。
struct SegmentRatingButtonsView: View {
    let sessionID: UUID
    /// 刚结束读段的终点（`FocusActivityPresentation.segmentRatingTarget`）。
    let readingEnd: Date

    var body: some View {
        HStack(spacing: 6) {
            ForEach(FocusActivityPresentation.ratingValues, id: \.self) { value in
                Button(intent: RateSegmentIntent(sessionID: sessionID, readingEnd: readingEnd, rating: value)) {
                    Image(systemName: SceneSymbols.selfRating(value))
                        .font(.title3)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(.quaternary, in: .rect(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(SceneVocabulary.selfRatingWord(value, language: WidgetLanguage.current))
            }
        }
    }
}
