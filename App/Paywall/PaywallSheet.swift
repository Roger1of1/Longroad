import AppPresentation
import SwiftUI

/// 付费墙（阶段 6 第 3.5 节、裁定 R-P6-8；指南 3.1.1）：锁定叠层、锁定时单击场景、设置购买节弹出它（DEBUG `-DVScreen paywall` 直达）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 4 只改 body 与私有成员。模型要在构造时带着组合根（`EntitlementPort`），
/// 故本体在 `PaywallContent`（与 `SceneScreen` / `SceneScreenContent` 同一写法）。
struct PaywallSheet: View {
    let entryPoint: PaywallEntryPoint
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        PaywallContent(port: environment, entryPoint: entryPoint)
    }
}
