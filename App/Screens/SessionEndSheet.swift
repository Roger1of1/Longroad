import AppCore
import FocusSession
import SwiftUI

/// 会话结束的弹层（规格 10.5「结束时的一句话」与「自评」）：成本句一次性出现、不留在画面上；自评一次点击即收起。
/// 自评在设置里关掉时只有成本句与「好」。
struct SessionEndSheet: View {
    let summary: SessionEndSummary
    let onRate: (SelfRating) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Text(summary.sentence.isEmpty ? "这一段结束了" : summary.sentence)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .privacySensitive()
            if summary.asksForRating {
                Text("这一段过得怎么样？")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                RatingFaces(onRate: onRate)
                Button("跳过") { dismiss() }
                    .font(.footnote)
            } else {
                Button("common.ok") { dismiss() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .presentationDetents([.height(summary.asksForRating ? 300 : 180)])
    }
}

#if DEBUG
#Preview("结束弹层：成本句 + 自评") {
    Color.clear.sheet(isPresented: .constant(true)) {
        SessionEndSheet(summary: SessionEndSummary(sessionID: UUID(), sentence: "坐了 95 分钟，心率略高，起身后落得快", asksForRating: true)) { _ in }
    }
}

#Preview("结束弹层：自评关闭") {
    Color.clear.sheet(isPresented: .constant(true)) {
        SessionEndSheet(summary: SessionEndSummary(sessionID: UUID(), sentence: "坐了 30 分钟", asksForRating: false)) { _ in }
    }
}
#endif
