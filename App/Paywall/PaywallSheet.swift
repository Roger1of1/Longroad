import AppPresentation
import SwiftUI

/// 付费墙（阶段 6 第 3.5 节、裁定 R-P6-8；指南 3.1.1；Field Notebook 样稿 `p-pay`）：锁定卡、锁定时点画面、设置的「Longroad Unlock」一节
/// 弹出它（DEBUG `-DVScreen paywall` 直达）。
///
/// 模型要在构造时带着组合根（`EntitlementPort`），故本体在 `PaywallContent`（与 `SceneScreen` / `SceneScreenContent` 同一写法）。
/// 弹层的纸由框自己垫（`DetailSheetFrame` 的 `presentationBackground`）；DEBUG 直达时付费墙是根视图、不是弹层，这时另垫一张弹层色的纸
///（`isPresented` 为假），免得落在系统底色上。
struct PaywallSheet: View {
    let entryPoint: PaywallEntryPoint
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.isPresented) private var isPresented

    var body: some View {
        PaywallContent(port: environment, entryPoint: entryPoint)
            .background {
                if !isPresented {
                    NotebookPaper(.sheet)
                        .ignoresSafeArea()
                }
            }
    }
}
