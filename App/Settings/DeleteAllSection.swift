import AppPresentation
import SwiftUI

/// 数据页的「Delete All Data」一节（阶段 6 Task 8；裁定 R-P5-B11）：按钮只请求确认（`DeleteAllModel.requestDelete`，不删任何东西），
/// 确认页由 `DataPage` 按模型的阶段弹出。没删干净时如实说：下次打开 app 会接着删，也可以现在再试一次。
/// 删除 WHOOP 数据的入口在 WHOOP 页的 Disconnect…（T6），这里不重复。
struct DeleteAllSection: View {
    let model: DeleteAllModel

    var body: some View {
        Section {
            Button("settings.data.deleteAll.button", role: .destructive) {
                model.requestDelete()
            }
            .disabled(model.phase == .deleting)
            .accessibilityIdentifier(AccessibilityID.Settings.deleteAllButton)
            if model.phase == .incomplete {
                Label("settings.data.deleteAll.incomplete", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
            }
        } footer: {
            Text("settings.data.deleteAll.footer").sectionCaption()
        }
    }
}
