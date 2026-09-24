import AppCore
import SwiftUI

/// 专注中的面板（规格 10.5）：段名、这一段的计时条、「结束」。计时只用形状——`ProgressView(timerInterval:)` 由系统按时钟推进，
/// 两个标签都给空视图，不显示任何数字（规格 10.6「进度一律用形状」）。
struct SessionPanel: View {
    let progress: SessionProgress
    let onEnd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(progress.title(AppLanguage.current), systemImage: symbol)
                    .font(.subheadline.bold())
                Spacer()
                Button("结束", action: onEnd)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
            }
            ProgressView(timerInterval: progress.interval, countsDown: progress.countsDown) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .accessibilityLabel(Text(progress.countsDown ? "这一段剩下的时间" : "这一段走过的时间"))
        }
        .padding(14)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
    }

    private var symbol: String {
        switch progress.stage {
        case .reading: "book"
        case .walking: "figure.walk"
        case .exercising: "figure.run"
        }
    }
}
