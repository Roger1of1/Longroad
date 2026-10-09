import SwiftUI

/// 方法页各节的标题（阶段 6 Task 13 无障碍审计）：系统列表的段头是浅灰小字，在这一页的底色上对比度不够；这里用同一种字号、换成
/// `ChromeColors.secondaryText`，并标成标题（读屏可按标题跳节）。
struct MethodsSectionHeader: View {
    let text: Text

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .foregroundStyle(ChromeColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
