import SwiftUI

/// 场景左上的设置按钮（阶段 6 第 3.3 节；右上角是天气的固定位置）：场景上两处自定义玻璃之一（`floatingGlassControl`，裁定 R-P6-5），
/// 点击区不小于 44 pt。锁定时照常可点（R-P6-9：设置全部照常可用）。
struct SettingsButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape")
                .font(.title3)
                .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
        .floatingGlassControl(in: .circle)
        .accessibilityLabel("common.settings")
        .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
    }
}
