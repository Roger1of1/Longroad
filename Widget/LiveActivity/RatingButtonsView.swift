import SceneRendering
import SwiftUI
import WidgetCore

/// 收尾状态的五个自评小人（规格 10.5「自评」：一次点击，从拖着腿到精神抖擞）。每个是一个 `RateFocusIntent`（app 进程执行）。
/// 一次性控件：`end` 之后 Live Activity 不能再变（Task 12 裁定），点过之后按钮仍在，以首击为准。没有数字。
struct RatingButtonsView: View {
    var body: some View {
        HStack(spacing: 6) {
            ForEach(FocusActivityPresentation.ratingValues, id: \.self) { value in
                Button(intent: RateFocusIntent(rating: value)) {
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
