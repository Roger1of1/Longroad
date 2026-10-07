import FocusSession
import SceneRendering
import SwiftUI
import UIKit

/// 一到五自评的五个小人（规格 10.5「五个小人表情从拖着腿到精神抖擞，点一个」）：结束弹层与走动段的分段自评条共用，一次点击即记。
///
/// 词与符号取 `SceneVocabulary.selfRatingWord` / `SceneSymbols.selfRating`（后端词，按 app 语言；与 Live Activity 的按钮、走动提醒的
/// 五个通知动作同一套），不在这里写死。只有形状与一个词，没有数字（规格 10.6）：1–5 只在记录里，旁白读那个词。
/// 占位用 SF Symbols，真美术到位后换 `SceneSymbols` 一处。底色不透明（`secondarySystemBackground`）：弹层与玻璃面板在 iOS 26 是半透明的，
/// 透出的画面会让词的对比度随位置变（无障碍审计）。
struct RatingFaces: View {
    let onRate: (SelfRating) -> Void

    /// 从拖着腿到精神抖擞（`FocusConstants.ratingRange`）。
    private static let ratings: [SelfRating] = FocusConstants.ratingRange.compactMap(SelfRating.init(rawValue:))

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // 无障碍字号下一行五个放不下词：改成竖排，每行一个小人 + 词（不缩字、不截断，无障碍审计）。
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: ChromeMetrics.itemSpacing / 2) {
                ForEach(Self.ratings, id: \.rawValue) { rating in
                    face(rating, stacked: true)
                }
            }
        } else {
            HStack(alignment: .top, spacing: ChromeMetrics.itemSpacing / 2) {
                ForEach(Self.ratings, id: \.rawValue) { rating in
                    face(rating, stacked: false)
                }
            }
        }
    }

    private func face(_ rating: SelfRating, stacked: Bool) -> some View {
        let word = SceneVocabulary.selfRatingWord(rating.rawValue, language: AppLanguage.current)
        return Button {
            onRate(rating)
        } label: {
            Group {
                if stacked {
                    HStack(spacing: ChromeMetrics.itemSpacing) {
                        symbol(rating)
                        wordText(word, alignment: .leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, ChromeMetrics.itemSpacing)
                } else {
                    VStack(spacing: ChromeMetrics.itemSpacing / 2) {
                        symbol(rating)
                        wordText(word, alignment: .center)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            .padding(.vertical, ChromeMetrics.itemSpacing / 2)
            .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: ChromeMetrics.cornerRadius / 2))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: word))
        .accessibilityIdentifier(AccessibilityID.Focus.ratingFace(rating.rawValue))
    }

    private func symbol(_ rating: SelfRating) -> some View {
        Image(systemName: SceneSymbols.selfRating(rating.rawValue))
            .font(.title2)
            .accessibilityHidden(true)
    }

    /// 词：可折行、不缩字（`.caption` 随字号变）。
    private func wordText(_ word: String, alignment: TextAlignment) -> some View {
        Text(verbatim: word)
            .font(.caption)
            .foregroundStyle(.primary)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
    }
}

#if DEBUG
#Preview("五个自评小人") {
    RatingFaces { _ in }
        .padding()
}
#endif
