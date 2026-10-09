import SwiftUI

/// WHOOP 往 Apple 健康写步数的提示（规格 4.4、10.7）：Longroad 只认 Apple Watch 与 iPhone 的步数，但健康 app 的总数会重复计数；
/// 可以在 WHOOP 的健康权限里关掉步数与锻炼的写入。引导的「关掉重复的步数」一步嵌它（只在检测到时出现）；设置的 Apple 健康一节有同一句
///（`settings.health.whoopStepWrites`，同一个键），以后也可以改嵌这个视图。
struct WhoopStepWriteNotice: View {

    var body: some View {
        Label {
            Text("settings.health.whoopStepWrites")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
        }
    }
}
