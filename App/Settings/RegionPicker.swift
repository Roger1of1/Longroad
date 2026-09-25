import SwiftUI

/// 地区选择器（阶段 6 裁定 R-P6-16）：一个选择器写 `lifeTableRegion`（寿命表与公共假日）；nil = 跟随设备地区。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 6 只改 body 与私有成员。
struct RegionPicker: View {
    @Binding var selection: String?

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Region")
            } icon: {
                Image(systemName: "globe")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.regionPicker)
    }
}
