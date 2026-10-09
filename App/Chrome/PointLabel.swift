import SwiftUI

/// 说明里的一条：符号只作点缀（读屏只读字），字可折行。引导的健康读取理由、夜间数据的 Apple Watch 说明与通知三类共用。
struct PointLabel: View {
    let key: LocalizedStringKey
    let systemImage: String

    init(_ key: LocalizedStringKey, systemImage: String) {
        self.key = key
        self.systemImage = systemImage
    }

    var body: some View {
        Label {
            Text(key)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(ChromeColors.secondaryText)
                .accessibilityHidden(true)
        }
    }
}
