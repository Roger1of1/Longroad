import SwiftUI

/// 付费墙上的「包含哪些功能」（阶段 6 第 3.5 节）：与试用条款「到期后停什么」同一组功能，来源中立（WHOOP 或 Apple Watch，R-P6-36）；
/// 末尾一句数据留在本机、随时可导出或删除（R-P6-9）。锁定叠层的「What's Included」打开的就是含这一块的付费墙。
struct IncludedFeatureList: View {

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text("paywall.included.title")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Label("paywall.included.sync", systemImage: "moon.stars")
            Label("paywall.included.analysis", systemImage: "sunrise")
            Label("paywall.included.scene", systemImage: "mountain.2")
            Label("paywall.included.alerts", systemImage: "bell")
            Label("paywall.included.focus", systemImage: "book")
            FootnoteText("paywall.included.data")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Paywall.includedList)
    }
}
