import AppCore
import SwiftUI

/// 读自健康 app 的档案事实（性别、出生年份、经期建模说明；只读）。nil = 还没读过。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 6 只改 body 与私有成员。
struct ProfileFactsView: View {
    let facts: HealthProfileFacts?

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Profile")
            } icon: {
                Image(systemName: "person")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.profileFacts)
    }
}
