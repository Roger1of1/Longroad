import AppCore
import SwiftUI

/// 方法页的个人实验一节（规格 9.3，阶段 6 裁定 R-P6-13）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 12 只改 body 与私有成员。
struct ExperimentStatusSection: View {
    let display: ExperimentDisplay

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Experiment")
            } icon: {
                Image(systemName: "flask")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Methods.experimentStatus)
    }
}
