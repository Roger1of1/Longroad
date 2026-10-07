import FocusSession
import SceneRendering
import SwiftUI

/// 一到五自评的五个小人（规格 10.5「五个小人表情从拖着腿到精神抖擞，点一个」）：结束弹层与走动段的分段自评条共用，一次点击即记。
///
/// 词与符号取 `SceneVocabulary.selfRatingWord` / `SceneSymbols.selfRating`（后端词，按 app 语言；与 Live Activity 的按钮、走动提醒的
/// 五个通知动作同一套），不在这里写死。只有形状与一个词，没有数字（规格 10.6）：1–5 只在记录里，旁白读那个词。
/// 占位用 SF Symbols，真美术到位后换 `SceneSymbols` 一处。
struct RatingFaces: View {
    let onRate: (SelfRating) -> Void

    /// 从拖着腿到精神抖擞（`FocusConstants.ratingRange`）。
    private static let ratings: [SelfRating] = FocusConstants.ratingRange.compactMap(SelfRating.init(rawValue:))

    var body: some View {
        HStack(spacing: ChromeMetrics.itemSpacing / 2) {
            ForEach(Self.ratings, id: \.rawValue) { rating in
                face(rating)
            }
        }
    }

    private func face(_ rating: SelfRating) -> some View {
        let word = SceneVocabulary.selfRatingWord(rating.rawValue, language: AppLanguage.current)
        return Button {
            onRate(rating)
        } label: {
            VStack(spacing: ChromeMetrics.itemSpacing / 2) {
                Image(systemName: SceneSymbols.selfRating(rating.rawValue))
                    .font(.title2)
                Text(verbatim: word)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            .padding(.vertical, ChromeMetrics.itemSpacing / 2)
            .background(.quaternary, in: .rect(cornerRadius: ChromeMetrics.cornerRadius / 2))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: word))
        .accessibilityIdentifier(AccessibilityID.Focus.ratingFace(rating.rawValue))
    }
}

#if DEBUG
#Preview("五个自评小人") {
    RatingFaces { _ in }
        .padding()
}
#endif
