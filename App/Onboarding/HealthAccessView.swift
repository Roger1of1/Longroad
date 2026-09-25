import AppPresentation
import SwiftUI

/// Apple 健康授权视图（阶段 6 第 3.2 节第三步）：读取理由 + 请求状态；引导与设置嵌同一个。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 5 只改 body 与私有成员。
struct HealthAccessView: View {
    let model: HealthAccessModel

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Apple Health")
            } icon: {
                Image(systemName: "heart")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Onboarding.healthAccess)
    }
}
