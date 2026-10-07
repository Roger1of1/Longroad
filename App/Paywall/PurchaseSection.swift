import SwiftUI

/// 设置的购买节（阶段 6 第 3.4 节）：试用中到期日 / 已解锁 / 锁定原因 + Unlock + Restore Purchases。车道 B 把它嵌进设置根页的 `Form`。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 4 只改 body 与私有成员。恢复购买的模型要在构造时带着组合根，故本体在
/// `PurchaseSectionContent`（与 `SceneScreen` / `SceneScreenContent` 同一写法）。
struct PurchaseSection: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        PurchaseSectionContent(port: environment)
    }
}
