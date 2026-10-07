import SwiftUI

/// 脚注（阶段 6 第 3.4 节各处的说明：换设备后的影响、负荷提醒交给 WHOOP、实验开关……）：小字、次要色、不限行数；
/// 需要时下面带一个「Learn More」（链到方法页的对应一节）。字是目录里的语义键（`UIStringCatalogTests` 把 `FootnoteText(` 当成本地化
/// 初始化器检查）。
struct FootnoteText: View {
    let key: LocalizedStringKey
    let learnMore: (() -> Void)?

    init(_ key: LocalizedStringKey, learnMore: (() -> Void)? = nil) {
        self.key = key
        self.learnMore = learnMore
    }

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
            Text(key)
                .font(.footnote)
                .foregroundStyle(ChromeColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if let learnMore {
                Button("common.learnMore", action: learnMore)
                    .font(.footnote)
            }
        }
    }
}
