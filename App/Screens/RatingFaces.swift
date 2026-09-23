import FocusSession
import SwiftUI

/// 一到五自评的五个小人（规格 10.5「五个小人表情从拖着腿到精神抖擞，点一个」）：一次点击即记。
/// 只有形状与一个词，没有数字；1–5 只在旁白与记录里。占位用 SF Symbols，真美术到位后换成五个神态资产。
struct RatingFaces: View {
    let onRate: (SelfRating) -> Void

    /// 从拖着腿到精神抖擞。
    private static let faces: [(value: Int, symbol: String, word: String)] = [
        (1, "figure.cooldown", "拖着腿"),
        (2, "figure.stand", "有点累"),
        (3, "figure.walk", "一般"),
        (4, "figure.walk.motion", "挺好"),
        (5, "figure.run", "精神抖擞"),
    ]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Self.faces, id: \.value) { face in
                if let rating = SelfRating(rawValue: face.value) {
                    Button {
                        onRate(rating)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: face.symbol)
                                .font(.title2)
                                .frame(height: 32)
                            Text(face.word)
                                .font(.caption2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(.quaternary, in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("自评：\(face.word)"))
                }
            }
        }
    }
}

#if DEBUG
#Preview("五个自评小人") {
    RatingFaces { _ in }
        .padding()
}
#endif
