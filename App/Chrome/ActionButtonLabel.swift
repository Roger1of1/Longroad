import SwiftUI

/// 操作按钮的字（可两行）；进行中的那一个前面转圈；点击区不小于 44 pt。引导、试用步与付费墙的按钮共用。
struct ActionButtonLabel: View {
    let title: Text
    let working: Bool

    var body: some View {
        HStack(spacing: ChromeMetrics.itemSpacing / 2) {
            if working {
                ProgressView()
            }
            title
        }
        .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
    }
}
